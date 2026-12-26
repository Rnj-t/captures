import AppKit
import CapturesCoeur
import Observation
import SwiftUI

/// Capture montrée en grand. Une seule image est gardée à la fois, à la taille de l'écran.
@MainActor
@Observable
final class Apercu {
    struct Vue {
        var fiche: Fiche
        /// Nulle si l'image est illisible.
        let image: CGImage?
        let cadrage: Cadrage
    }

    let passage = Passage()
    fileprivate(set) var vue: Vue
    /// Vide tant que l'image n'a pas été lue, ou si elle ne contient pas de texte.
    fileprivate(set) var texte = ""
    let plusieurs: Bool

    init(vue: Vue, plusieurs: Bool) {
        self.vue = vue
        self.plusieurs = plusieurs
    }
}

/// Ouvre l'aperçu au-dessus d'un voile. Il reçoit le clavier, pour les flèches et Échap, sans activer l'app.
@MainActor
final class ApercuControleur {
    private let ecran: () -> NSScreen?
    private let dire: (String) -> Void
    private let epinglee: (URL, Bool) -> Void
    private let termine: () -> Void
    private let textes: Textes
    /// À part de celui du texte : l'aperçu ne doit pas attendre la lecture des autres images.
    private let lecteur = Lecteur(presse: true)
    private var ouvert: (apercu: Apercu, panneau: PanneauVerre)?
    private var fiches: [Fiche] = []
    private var rang = 0
    private var chargement: Task<Void, Never>?
    var estOuvert: Bool { ouvert != nil }

    init(
        textes: Textes, ecran: @escaping () -> NSScreen?, dire: @escaping (String) -> Void,
        epinglee: @escaping (URL, Bool) -> Void, termine: @escaping () -> Void
    ) {
        self.textes = textes
        self.ecran = ecran
        self.dire = dire
        self.epinglee = epinglee
        self.termine = termine
    }

    // MARK: Ouvrir et fermer

    /// `fiches` : les captures que les flèches parcourent.
    func ouvrir(_ url: URL, parmi fiches: [Fiche]) {
        guard ouvert == nil, let rang = fiches.firstIndex(where: { $0.url == url }) else { return }
        self.fiches = fiches
        self.rang = rang
        charger()
    }

    /// Depuis la carte d'arrivée : les flèches parcourent tout le dossier.
    func ouvrir(_ url: URL, dans dossier: URL) {
        guard ouvert == nil else { return }
        chargement?.cancel()
        chargement = Task { [weak self] in
            let fiches = await Self.lire(dossier)
            guard !Task.isCancelled, let self else { return }
            // Le même fichier peut être désigné par deux adresses différentes.
            guard let fiche = fiches.first(where: { $0.url == url })
                ?? fiches.first(where: { $0.url.lastPathComponent == url.lastPathComponent })
            else { return dire("Impossible d'ouvrir la capture") }
            ouvrir(fiche.url, parmi: fiches)
        }
    }

    @concurrent
    private nonisolated static func lire(_ dossier: URL) async -> [Fiche] { Fiche.lire(dossier) }

    func fermer() {
        chargement?.cancel()
        guard let (apercu, panneau) = ouvert else { return }
        ouvert = nil // L'image quitte la mémoire avec le panneau.
        fiches = []
        apercu.passage.quitter(.effacee, panneau: panneau, termine: termine)
    }

    /// Le second clic d'un double-clic sur une vignette tombe sur le voile : il ne doit pas refermer l'aperçu.
    fileprivate func toucherVoile() {
        if (NSApp.currentEvent?.clickCount ?? 1) < 2 { fermer() }
    }

    // MARK: Parcourir

    /// Après la dernière capture vient la première.
    fileprivate func avancer(_ pas: Int) {
        guard ouvert != nil, fiches.count > 1 else { return }
        rang = (rang + pas + fiches.count) % fiches.count
        charger()
    }

    /// La capture précédente reste affichée jusqu'à ce que la nouvelle soit prête.
    private func charger() {
        chargement?.cancel()
        guard let ecran = ecran() else { return }
        let fiche = fiches[rang]
        let cadrage = Cadrage(
            pixels: fiche.pixels, echelle: ecran.backingScaleFactor, ecran: ecran.visibleFrame.size
        )
        chargement = Task { [weak self] in
            let vignette = await self?.decoder(fiche.url, cote: Vignette.cote(pixels: fiche.pixels, remplir: cadrage.image))
            guard !Task.isCancelled, let self else { return }
            montrer(Apercu.Vue(fiche: fiche, image: vignette?.image, cadrage: cadrage), sur: ecran)
            guard vignette != nil else { return }
            let texte = await textes.texte(fiche)
            textes.enregistrer()
            guard !Task.isCancelled else { return }
            ouvert?.apercu.texte = texte
        }
    }

    private func decoder(_ url: URL, cote: Int) async -> Vignette? {
        do {
            return try await lecteur.image(url, cote: cote)
        } catch {
            if !(error is CancellationError) { journaliser("aperçu", error) }
            return nil
        }
    }

    private func montrer(_ vue: Apercu.Vue, sur ecran: NSScreen) {
        if let (apercu, panneau) = ouvert {
            apercu.texte = ""
            apercu.vue = vue
            return annoncerVoiceOver(vue.fiche.nom, depuis: panneau)
        }
        let apercu = Apercu(vue: vue, plusieurs: fiches.count > 1)
        let panneau = PanneauVerre(contenu: ApercuVue(apercu: apercu, controleur: self), clavier: true)
        panneau.touche = { [weak self] code in
            switch code {
            case 53: self?.fermer() // Échap
            case 123: self?.avancer(-1) // Flèche gauche
            case 124: self?.avancer(1) // Flèche droite
            default: return false
            }
            return true
        }
        ouvert = (apercu, panneau)
        panneau.setFrame(ecran.frame, display: true)
        panneau.orderFrontRegardless()
        panneau.makeKey()
    }

    // MARK: Actions

    fileprivate func copier() {
        guard let url = ouvert?.apercu.vue.fiche.url else { return }
        Task {
            do {
                try await PressePapiers.copier([url])
                dire("Capture copiée")
            } catch {
                journaliser("copie", error)
                dire("Impossible de copier la capture")
            }
        }
    }

    fileprivate func copierTexte() {
        guard let texte = ouvert?.apercu.texte, !texte.isEmpty else { return }
        dire(PressePapiers.copier(texte: texte) ? "Texte copié" : "Impossible de copier le texte")
    }

    fileprivate func epingler() {
        guard let apercu = ouvert?.apercu else { return }
        let url = apercu.vue.fiche.url, oui = !apercu.vue.fiche.epinglee
        do {
            try Epingle.ecrire(oui, sur: url)
            apercu.vue.fiche.epinglee = oui
            if let place = fiches.firstIndex(where: { $0.url == url }) { fiches[place].epinglee = oui }
            epinglee(url, oui)
            dire(oui ? "Épinglée" : "Épingle retirée")
        } catch {
            journaliser("épingle", error)
            dire("Impossible d'épingler la capture")
        }
    }
}

// MARK: Vue

private struct ApercuVue: View {
    let apercu: Apercu
    let controleur: ApercuControleur
    @Environment(\.colorScheme) private var apparence

    private var visible: Bool { apercu.passage.etape == .visible }

    private var echelle: CGFloat {
        switch apercu.passage.etape {
        case .avant: 0.9
        case .visible: 1
        case .rangee, .effacee: 0.88
        }
    }

    private var mouvement: Animation {
        visible
            ? .timingCurve(0.2, 1.05, 0.3, 1, duration: 0.34)
            : .timingCurve(0.4, 0, 0.8, 0.4, duration: Passage.Etape.effacee.duree)
    }

    var body: some View {
        ZStack {
            Color(red: 0.03, green: 0.08, blue: 0.11)
                .opacity(visible ? 0.42 : 0)
                .contentShape(.rect)
                .onTapGesture { controleur.toucherVoile() }
                .accessibilityHidden(true) // VoiceOver ferme avec Échap ou avec le geste prévu.
            carte
                .opacity(visible ? 1 : 0)
                .scaleEffect(echelle)
        }
        .animation(mouvement, value: apercu.passage.etape)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
        .onAppear { apercu.passage.montrer() }
    }

    private var carte: some View {
        let vue = apercu.vue
        return VStack(spacing: 10) {
            image(vue)
            HStack(spacing: 2) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(vue.fiche.nom).font(.system(size: 15, weight: .semibold)).lineLimit(1).truncationMode(.middle)
                    HStack(spacing: 5) {
                        if vue.fiche.recue { IconeAirDrop(cote: 14) }
                        Text(jourEtHeure(vue.fiche.date)).font(.system(size: 13)).foregroundStyle(.secondary).lineLimit(1)
                            .accessibilityLabel(jourEtHeure(vue.fiche.date) + (vue.fiche.recue ? ", reçue par AirDrop" : ""))
                    }
                }
                .padding(.leading, 6)
                .accessibilityElement(children: .combine)
                Spacer(minLength: 6)
                if apercu.plusieurs {
                    bouton("Capture précédente", aide: "Capture précédente (←)", icone: "chevron.left") { controleur.avancer(-1) }
                    bouton("Capture suivante", aide: "Capture suivante (→)", icone: "chevron.right") { controleur.avancer(1) }
                }
                let epinglee = vue.fiche.epinglee
                bouton(epinglee ? "Retirer l'épingle" : "Épingler", icone: epinglee ? "pin.fill" : "pin", action: controleur.epingler)
                if !apercu.texte.isEmpty {
                    Button(action: controleur.copierTexte) {
                        Text("Copier le texte").font(.system(size: 14, weight: .semibold)).padding(.horizontal, 14)
                    }
                    .buttonStyle(BoutonRond())
                    .fixedSize()
                    .transition(.opacity)
                }
                Button(action: controleur.copier) {
                    Text("Copier")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 20)
                        .frame(height: Mesures.bouton)
                        .background(Color.accentColor, in: .capsule)
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .fixedSize()
                .accessibilityLabel("Copier la capture")
            }
            .animation(Passage.sansMouvement ? nil : .easeOut(duration: 0.15), value: apercu.texte.isEmpty)
        }
        .padding(Cadrage.bord)
        .frame(width: vue.cadrage.largeur)
        .contentShape(.rect(cornerRadius: 34))
        .onTapGesture {} // Un clic à côté des boutons ne doit pas atteindre le voile.
        .glassEffect(.teinte(apparence), in: .rect(cornerRadius: 34))
        .animation(Passage.sansMouvement ? nil : .snappy(duration: 0.24), value: vue.fiche.url)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Aperçu de la capture")
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { controleur.fermer() }
    }

    @ViewBuilder
    private func image(_ vue: Apercu.Vue) -> some View {
        Group {
            if let image = vue.image {
                Image(image, scale: 1, label: Text(vue.fiche.nom)).resizable().interpolation(.high)
            } else {
                Text("Cette image ne peut pas être affichée.")
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.primary.opacity(0.08))
            }
        }
        .frame(width: vue.cadrage.image.width, height: vue.cadrage.image.height)
        .clipShape(.rect(cornerRadius: min(22, vue.cadrage.image.height / 4, vue.cadrage.image.width / 4)))
    }

    private func bouton(_ nom: String, aide: String? = nil, icone: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: icone).font(.system(size: 16, weight: .medium)) }
            .buttonStyle(BoutonRond())
            .help(aide ?? nom)
            .accessibilityLabel(nom)
    }
}
