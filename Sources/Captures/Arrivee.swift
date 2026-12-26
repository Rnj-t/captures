import AppKit
import CapturesCoeur
import Observation
import SwiftUI

/// Capture présentée par la carte. Seule une vignette est gardée en mémoire.
@MainActor
@Observable
final class Arrivee {
    let vignettes: [Vignette]
    var vignette: Vignette { vignettes[0] }
    /// Place de l'image dans la carte, et taille de la carte.
    let image: CGSize
    let taille: CGSize
    /// Images reçues par AirDrop. Vide pour une capture.
    let recues: [AirDrop.Recue]
    let passage = Passage()
    /// Vrai si la copie automatique l'a déjà placée dans le presse-papiers.
    let copiee: Bool
    fileprivate(set) var epinglee: Bool
    /// Vrai après un clic sur « Copier », dans la carte des images reçues.
    fileprivate(set) var copieFaite = false

    init(vignette: Vignette, carte: Carte, copiee: Bool) {
        self.copiee = copiee
        vignettes = [vignette]
        image = carte.image
        taille = carte.taille
        recues = []
        epinglee = Epingle.lire(vignette.id)
    }

    init(recues: [AirDrop.Recue], vignettes: [Vignette]) {
        self.recues = recues
        self.vignettes = vignettes
        let mesures = Carte.recues(recues.count)
        taille = mesures.taille
        image = mesures.image
        copiee = false
        epinglee = false
    }

    var annonce: String {
        if recues.isEmpty { return copiee ? "Capture enregistrée et copiée" : "Capture enregistrée" }
        return titre
    }

    var titre: String { recues.count > 1 ? "\(recues.count) images reçues par AirDrop" : "Image reçue par AirDrop" }

    var detail: String {
        let photos = recues.count(where: { CopieJPEG.concerne($0.url) })
        guard copieFaite, photos > 0 else { return recues.count > 1 ? "Rangées dans Captures" : "Rangée dans Captures" }
        return photos > 1 ? "Photos HEIC copiées en JPEG" : "Photo HEIC copiée en JPEG"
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
    private let apercevoir: (URL) -> Void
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
        dire: @escaping (String, (() -> Void)?) -> Void, apercevoir: @escaping (URL) -> Void,
        termine: @escaping () -> Void
    ) {
        self.coin = coin
        self.cadres = cadres
        self.dire = dire
        self.apercevoir = apercevoir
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

    /// Montre les images reçues par AirDrop. La suite d'un même envoi rejoint la carte encore ouverte.
    func montrer(_ nouvelles: [AirDrop.Recue], preparer: @escaping () -> () -> Void) {
        var recues = nouvelles
        if let ouvertes = ouverte?.arrivee.recues, let derniere = ouvertes.last, let premiere = nouvelles.first,
           premiere.heure.timeIntervalSince(derniere.heure) <= Self.memeEnvoi { recues = ouvertes + nouvelles }
        fermer()
        lecture = Task { [weak self] in
            let vignettes = await Self.lire(recues)
            guard !vignettes.isEmpty, !Task.isCancelled, let self else { return }
            let apres = preparer()
            ouvrir(Arrivee(recues: recues, vignettes: vignettes))
            apres()
        }
    }

    /// Écart, en secondes, entre deux images d'un même envoi.
    private static let memeEnvoi: TimeInterval = 10

    @concurrent
    private nonisolated static func lire(_ recues: [AirDrop.Recue]) async -> [Vignette] {
        let place = Carte.recues(recues.count).image
        return recues.prefix(3).compactMap { recue in
            Vignette.pixels(recue.url).flatMap { Vignette(recue.url, cote: Vignette.cote(pixels: $0, remplir: place)) }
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
            glisser: { [weak self] debut in self?.glisser(debut) },
            rendre: { [weak self] in self?.rendre() }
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
        annoncerVoiceOver(arrivee.annonce, depuis: panneau)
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
        if sortie == .rangee { panneau.placer(cadres(arrivee.taille).etendu) }
        arrivee.passage.quitter(sortie, panneau: panneau, termine: termine)
    }

    func replacer() {
        guard let ouverte else { return }
        let cadres = cadres(ouverte.arrivee.taille)
        ouverte.panneau.placer(deployee ? cadres.carte : cadres.etendu)
    }

    // MARK: Attente

    private var sourisDessus: Bool {
        guard let ouverte else { return false }
        return cadres(ouverte.arrivee.taille).carte.contains(NSEvent.mouseLocation)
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

    private func ouvrirImage() {
        guard let url = ouverte?.arrivee.vignette.id else { return }
        fermer(.effacee)
        apercevoir(url)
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
        guard let arrivee = ouverte?.arrivee else { return }
        let recues = arrivee.recues.map(\.url)
        Task {
            do {
                try await PressePapiers.copier(recues.isEmpty ? [arrivee.vignette.id] : recues)
                // La carte des images reçues le confirme elle-même.
                if recues.isEmpty { dire("Capture copiée", nil) } else { arrivee.copieFaite = true }
            } catch {
                echouer("copie", "Impossible de copier la capture", error)
            }
        }
    }

    /// Remet les images reçues dans Téléchargements.
    private func rendre() {
        guard let recues = ouverte?.arrivee.recues else { return }
        fermer(.effacee)
        dire(Self.rendre(recues), nil)
    }

    /// Renvoie le message à afficher.
    static func rendre(_ recues: [AirDrop.Recue]) -> String {
        var rendues = 0
        for recue in recues {
            do {
                try recue.rendre()
                rendues += 1
            } catch { journaliser("annulation AirDrop", error) }
        }
        if rendues < recues.count { return "\(rendues) sur \(recues.count) remises dans Téléchargements" }
        return rendues > 1 ? "\(rendues) images remises dans Téléchargements" : "Image remise dans Téléchargements"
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
    let rendre: () -> Void
    @Environment(\.colorScheme) private var apparence

    private var capsule: UnitPoint {
        let hauteur = arrivee.taille.height
        return UnitPoint(x: coin.estAGauche ? 0.2 : 0.8, y: coin.estEnHaut ? -40 / hauteur : 1 + 40 / hauteur)
    }

    var body: some View {
        Group { if arrivee.recues.isEmpty { capture } else { recues } }
        .frame(width: arrivee.taille.width, height: arrivee.taille.height)
        .glassEffect(.teinte(apparence), in: .rect(cornerRadius: arrivee.recues.isEmpty ? 28 : 30))
        .accessibilityElement(children: .contain)
        .accessibilityLabel(arrivee.recues.isEmpty ? "Nouvelle capture enregistrée" : arrivee.titre)
        .passage(arrivee.passage, capsule: capsule, enHaut: coin.estEnHaut)
        .padding(Mesures.ombre)
        // Pendant les animations, la fenêtre va jusqu'à la capsule : la carte reste du côté opposé.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: Alignment(
            horizontal: coin.estAGauche ? .leading : .trailing, vertical: coin.estEnHaut ? .bottom : .top
        ))
    }

    private var capture: some View {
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
    }

    // MARK: Images reçues par AirDrop

    private var recues: some View {
        VStack(spacing: 14) {
            if arrivee.recues.count == 1 { image } else { eventail }
            HStack(spacing: 12) {
                IconeAirDrop(cote: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text(arrivee.titre).font(.system(size: 16, weight: .semibold))
                    Text(arrivee.detail).font(.system(size: 14)).foregroundStyle(.secondary)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 6)
            .accessibilityElement(children: .combine)
            HStack(spacing: 8) {
                boutonLarge("Annuler", accent: false, action: rendre)
                    .accessibilityLabel("Annuler, remettre dans Téléchargements")
                boutonLarge(arrivee.copieFaite ? (arrivee.recues.count > 1 ? "Copiées" : "Copiée") : "Copier", accent: true, action: copier)
            }
            .padding(.horizontal, 4)
        }
        .padding(12)
    }

    private var eventail: some View {
        HStack(spacing: -8) {
            ForEach(Array(arrivee.vignettes.enumerated()), id: \.offset) { rang, vignette in
                Image(decorative: vignette.image, scale: 2)
                    .resizable()
                    .scaledToFill()
                    .frame(width: arrivee.image.width, height: arrivee.image.height)
                    .clipShape(.rect(cornerRadius: 12))
                    .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.white, lineWidth: 2))
                    .shadow(color: .black.opacity(0.3), radius: 7, y: 5)
                    .rotationEffect(.degrees([-6, 1, 7][rang]))
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 150)
        .overlay(alignment: .topLeading) { croix }
    }

    private func boutonLarge(_ titre: String, accent: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(titre)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(accent ? Color.white : Color.primary)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(accent ? Color.accentColor : Color.primary.opacity(0.09), in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
    }

    private var image: some View {
        Image(decorative: arrivee.vignette.image, scale: 2)
            .resizable()
            .scaledToFill()
            .frame(width: arrivee.image.width, height: arrivee.image.height)
            .clipShape(.rect(cornerRadius: 20))
            .overlay {
                PoigneeImage(
                    url: arrivee.vignette.id, apercu: arrivee.vignette.image, nom: arrivee.recues.isEmpty ? "Ouvrir la capture" : "Ouvrir l'image",
                    ouvrir: ouvrir, glisser: glisser
                )
                    .help("Ouvrir, ou glisser vers une autre app")
            }
            .overlay(alignment: .topLeading) { croix }
    }

    private var croix: some View {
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
        .accessibilityLabel(arrivee.recues.isEmpty
            ? "Fermer l'aperçu, la capture est gardée"
            : arrivee.recues.count > 1 ? "Fermer, les images sont gardées" : "Fermer, l'image est gardée")
    }

    private func bouton(_ nom: String, icone: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: icone).font(.system(size: 16, weight: .medium)) }
            .buttonStyle(BoutonRond())
            .help(nom)
            .accessibilityLabel(nom)
    }
}
