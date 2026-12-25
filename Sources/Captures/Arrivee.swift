import AppKit
import CapturesCoeur
import Observation
import SwiftUI

/// Capture présentée par la carte. Seule une vignette est gardée en mémoire.
@MainActor
@Observable
final class Arrivee {
    let vignette: Vignette
    let carte: Carte
    let passage = Passage()
    /// Vrai si la copie automatique l'a déjà placée dans le presse-papiers.
    let copiee: Bool
    fileprivate(set) var epinglee: Bool

    init(vignette: Vignette, carte: Carte, copiee: Bool) {
        self.copiee = copiee
        self.vignette = vignette
        self.carte = carte
        epinglee = Epingle.lire(vignette.id)
    }
}

/// Carte qui sort de la capsule après chaque capture. Elle ne prend jamais le focus, et la fermer garde l'image.
@MainActor
final class ArriveeControleur {
    private static let delai = Duration.seconds(6)
    private static let delaiApresPointeur = Duration.seconds(3)

    private let coin: () -> Coin
    private let cadres: (CGSize) -> (carte: NSRect, etendu: NSRect)
    private let dire: (String, (() -> Void)?) -> Void
    private let termine: () -> Void
    private var ouverte: (arrivee: Arrivee, panneau: PanneauVerre)?
    private var lecture: Task<Void, Never>?
    private var attente: Task<Void, Never>?
    private var finition: Task<Void, Never>?
    /// Faux tant que l'animation d'arrivée a besoin de toute la place.
    private var deployee = false
    /// Vrai pendant que l'image est glissée vers une autre app.
    private var glissee = false
    private lazy var echap = Raccourci(.echap) { [weak self] in self?.fermer() }
    var estOuverte: Bool { ouverte != nil }

    init(
        coin: @escaping () -> Coin, cadres: @escaping (CGSize) -> (carte: NSRect, etendu: NSRect),
        dire: @escaping (String, (() -> Void)?) -> Void, termine: @escaping () -> Void
    ) {
        self.coin = coin
        self.cadres = cadres
        self.dire = dire
        self.termine = termine
    }

    // MARK: Ouvrir et fermer

    /// `preparer` est appelé juste avant l'affichage ; ce qu'il renvoie, juste après.
    func montrer(_ url: URL, copiee: Bool, preparer: @escaping () -> () -> Void) {
        fermer()
        lecture = Task { [weak self] in
            guard let (vignette, carte) = await Self.lire(url), !Task.isCancelled, let self else { return }
            let apres = preparer()
            ouvrir(Arrivee(vignette: vignette, carte: carte, copiee: copiee))
            apres()
        }
    }

    @concurrent
    private nonisolated static func lire(_ url: URL) async -> (Vignette, Carte)? {
        guard let pixels = Vignette.pixels(url) else { return nil }
        let carte = Carte(pixels: pixels)
        return Vignette(url, cote: carte.cote(pixels: pixels)).map { ($0, carte) }
    }

    private func ouvrir(_ arrivee: Arrivee) {
        let panneau = PanneauVerre(contenu: ArriveeVue(
            arrivee: arrivee, coin: coin(),
            fermer: { [weak self] in self?.fermer() },
            ouvrir: { [weak self] in self?.ouvrirImage() },
            epingler: { [weak self] in self?.epingler() },
            supprimer: { [weak self] in self?.supprimer() },
            copier: { [weak self] in self?.copier() },
            glisser: { [weak self] debut in self?.glisser(debut) }
        ), survol: Survol { [weak self] dessus in self?.survoler(dessus) })
        ouverte = (arrivee, panneau)
        deployee = false
        // La fenêtre va jusqu'à la capsule le temps de l'animation, puis libère les clics autour de la carte.
        replacer()
        panneau.orderFrontRegardless()
        finition = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Passage.Etape.visible.duree + 0.1))
            guard !Task.isCancelled, let self else { return }
            deployee = true
            replacer()
        }
        echap.activer()
        annoncerVoiceOver(arrivee.copiee ? "Capture enregistrée et copiée" : "Capture enregistrée", depuis: panneau)
        programmer(Self.delai)
    }

    func fermer(_ sortie: Passage.Etape = .rangee) {
        lecture?.cancel()
        guard let (arrivee, panneau) = ouverte else { return }
        ouverte = nil
        glissee = false
        attente?.cancel()
        finition?.cancel()
        echap.desactiver()
        if sortie == .rangee { panneau.placer(cadres(arrivee.carte.taille).etendu) }
        arrivee.passage.quitter(sortie, panneau: panneau, termine: termine)
    }

    func replacer() {
        guard let ouverte else { return }
        let cadres = cadres(ouverte.arrivee.carte.taille)
        ouverte.panneau.placer(deployee ? cadres.carte : cadres.etendu)
    }

    // MARK: Attente

    private var sourisDessus: Bool {
        guard let ouverte else { return false }
        return cadres(ouverte.arrivee.carte.taille).carte.contains(NSEvent.mouseLocation)
    }

    private func programmer(_ delai: Duration) {
        attente?.cancel()
        attente = Task { [weak self] in
            try? await Task.sleep(for: delai)
            guard !Task.isCancelled, let self, !glissee else { return }
            // La carte a pu apparaître sous un pointeur immobile : macOS n'annonce alors pas son arrivée.
            if sourisDessus { programmer(Self.delaiApresPointeur) } else { fermer() }
        }
    }

    private func survoler(_ dessus: Bool) {
        guard estOuverte, !glissee else { return }
        if !dessus { programmer(Self.delaiApresPointeur) } else if sourisDessus { attente?.cancel() }
    }

    private func glisser(_ debut: Bool) {
        guard estOuverte else { return }
        glissee = debut
        if debut { attente?.cancel() } else { programmer(Self.delaiApresPointeur) }
    }

    // MARK: Actions

    /// L'aperçu de l'app arrive avec CAP-10. D'ici là, l'image s'ouvre dans l'app choisie par macOS.
    private func ouvrirImage() {
        guard let url = ouverte?.arrivee.vignette.id else { return }
        guard NSWorkspace.shared.open(url) else { return dire("Impossible d'ouvrir la capture", nil) }
        fermer(.effacee)
    }

    private func epingler() {
        guard let arrivee = ouverte?.arrivee else { return }
        do {
            try Epingle.ecrire(!arrivee.epinglee, sur: arrivee.vignette.id)
            arrivee.epinglee.toggle()
            dire(arrivee.epinglee ? "Épinglée" : "Épingle retirée", nil)
        } catch {
            echouer("épingle", "Impossible d'épingler la capture", error)
        }
    }

    private func supprimer() {
        guard let url = ouverte?.arrivee.vignette.id else { return }
        do {
            let jetee = try Jetee(url)
            fermer(.effacee)
            dire("Mise à la corbeille") { [weak self] in
                do { try jetee.remettre() } catch {
                    self?.echouer("annulation", "La capture est restée dans la corbeille", error)
                }
            }
        } catch {
            echouer("corbeille", "Impossible de supprimer la capture", error)
        }
    }

    private func copier() {
        guard let url = ouverte?.arrivee.vignette.id else { return }
        Task {
            do {
                try await PressePapiers.copier([url])
                dire("Capture copiée", nil)
            } catch {
                echouer("copie", "Impossible de copier la capture", error)
            }
        }
    }

    private func echouer(_ action: String, _ texte: String, _ erreur: any Error) {
        journaliser(action, erreur)
        dire(texte, nil)
    }
}

// MARK: Vues

private struct ArriveeVue: View {
    let arrivee: Arrivee
    let coin: Coin
    let fermer: () -> Void
    let ouvrir: () -> Void
    let epingler: () -> Void
    let supprimer: () -> Void
    let copier: () -> Void
    let glisser: (Bool) -> Void
    @Environment(\.colorScheme) private var apparence

    private var capsule: UnitPoint {
        let hauteur = arrivee.carte.taille.height
        return UnitPoint(x: coin.estAGauche ? 0.2 : 0.8, y: coin.estEnHaut ? -40 / hauteur : 1 + 40 / hauteur)
    }

    var body: some View {
        VStack(spacing: Carte.ecart) {
            image
            HStack(spacing: 0) {
                Text(arrivee.copiee ? "Enregistrée et copiée" : "Enregistrée")
                    .font(.system(size: 14, weight: .semibold))
                    .padding(.leading, 8)
                Spacer(minLength: 0)
                bouton(
                    arrivee.epinglee ? "Retirer l'épingle" : "Épingler",
                    icone: arrivee.epinglee ? "pin.fill" : "pin", action: epingler
                )
                bouton("Supprimer", icone: "trash", action: supprimer)
                if !arrivee.copiee {
                    bouton("Copier la capture", icone: "square.on.square", action: copier)
                }
            }
        }
        .padding(Carte.bord)
        .frame(width: arrivee.carte.taille.width, height: arrivee.carte.taille.height)
        .glassEffect(.teinte(apparence), in: .rect(cornerRadius: 28))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Nouvelle capture enregistrée")
        .passage(arrivee.passage, capsule: capsule, enHaut: coin.estEnHaut)
        .padding(Mesures.ombre)
        // Pendant les animations, la fenêtre va jusqu'à la capsule : la carte reste du côté opposé.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: Alignment(
            horizontal: coin.estAGauche ? .leading : .trailing, vertical: coin.estEnHaut ? .bottom : .top
        ))
    }

    private var image: some View {
        Image(decorative: arrivee.vignette.image, scale: 2)
            .resizable()
            .scaledToFill()
            .frame(width: arrivee.carte.image.width, height: arrivee.carte.image.height)
            .clipShape(.rect(cornerRadius: 20))
            .overlay {
                PoigneeImage(
                    url: arrivee.vignette.id, apercu: arrivee.vignette.image, nom: "Ouvrir la capture",
                    ouvrir: ouvrir, glisser: glisser
                )
                    .help("Ouvrir, ou glisser vers une autre app")
            }
            .overlay(alignment: .topLeading) {
                Button(action: fermer) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 28, height: 28)
                        .background(Color(red: 0.06, green: 0.11, blue: 0.14).opacity(0.62), in: .circle)
                        .overlay(Circle().strokeBorder(.white.opacity(0.35)))
                        .frame(width: Mesures.bouton, height: Mesures.bouton)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .help("Fermer (Échap)")
                .accessibilityLabel("Fermer l'aperçu, la capture est gardée")
            }
    }

    private func bouton(_ nom: String, icone: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: icone).font(.system(size: 16, weight: .medium)) }
            .buttonStyle(BoutonRond())
            .help(nom)
            .accessibilityLabel(nom)
    }
}
