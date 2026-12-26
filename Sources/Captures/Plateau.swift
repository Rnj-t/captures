import AppKit
import CapturesCoeur
import Observation
import SwiftUI

/// Contenu du plateau, tant qu'il est ouvert. Les images n'y sont que des vignettes.
@MainActor
@Observable
final class Plateau {
    let passage = Passage()
    var taille: CGSize
    private(set) var disposition = Disposition([])
    /// Faux tant que le dossier n'a pas été lu.
    private(set) var lu = false
    var filtre = Filtre.tout { didSet { disposer() } }
    /// Texte tapé dans le champ de recherche.
    var saisie = "" {
        didSet {
            recherche = Recherche(saisie)
            disposer()
        }
    }
    private(set) var recherche = Recherche("")
    let textes: Textes
    private(set) var selection: Set<URL> = [] {
        didSet { if selection.isEmpty != oldValue.isEmpty { selectionChangee(!selection.isEmpty) } }
    }

    @ObservationIgnored var selectionChangee: (Bool) -> Void = { _ in }
    @ObservationIgnored let miniatures = Miniatures()
    @ObservationIgnored private let dossier: URL
    @ObservationIgnored private var fiches: [Fiche] = []

    init(dossier: URL, taille: CGSize, textes: Textes) {
        self.dossier = dossier
        self.textes = textes
        self.taille = taille
    }

    /// `oublier` : le dossier est bien celui de l'utilisateur, l'index peut suivre ses suppressions.
    func relire(oublier: Bool) async {
        let connues = Dictionary(fiches.map { ($0.url, $0) }, uniquingKeysWith: { premiere, _ in premiere })
        let nouvelles = await Self.lire(dossier, connues: connues)
        guard !Task.isCancelled, nouvelles != fiches || !lu else { return }
        fiches = nouvelles
        animer(lu) { disposer() }
        lu = true
        let lisible = FileManager.default.isReadableFile(atPath: dossier.path(percentEncoded: false))
        textes.lire(fiches, oublier: oublier && lisible) { [weak self] in
            guard let self, !recherche.estVide else { return }
            animer(true) { disposer() }
        }
    }

    @concurrent
    private nonisolated static func lire(_ dossier: URL, connues: [URL: Fiche]) async -> [Fiche] {
        Fiche.lire(dossier, connues: connues)
    }

    private func disposer() {
        var gardees = filtre.garder(fiches)
        if !recherche.estVide { gardees = gardees.filter { recherche.trouve($0, dans: textes.index) } }
        disposition = Disposition(gardees)
        // Une capture masquée par le filtre ou la recherche ne doit pas rester cochée : elle serait supprimée sans être vue.
        if !selection.isEmpty { selection.formIntersection(disposition.tuiles.map(\.id)) }
    }

    private func animer(_ oui: Bool, _ changement: () -> Void) {
        withAnimation(oui && !Passage.sansMouvement ? .snappy(duration: 0.28) : nil, changement)
    }

    // MARK: Sélection

    func cocher(_ url: URL) {
        if selection.contains(url) { selection.remove(url) } else { selection.insert(url) }
    }

    func toutDecocher() { selection = [] }

    /// Captures cochées, dans l'ordre du plateau.
    var cochees: [Fiche] { disposition.tuiles.map(\.fiche).filter { selection.contains($0.url) } }

    // MARK: Changements

    func epingler(_ urls: Set<URL>, _ epinglee: Bool) {
        for rang in fiches.indices where urls.contains(fiches[rang].url) { fiches[rang].epinglee = epinglee }
        animer(true) { disposer() }
    }

    func retirer(_ urls: Set<URL>) {
        fiches.removeAll { urls.contains($0.url) }
        animer(true) { disposer() }
    }
}

/// Vignettes du plateau, décodées hors du fil principal et gardées dans une mémoire limitée.
@MainActor
final class Miniatures {
    private let memoire = NSCache<NSURL, CGImage>()

    init() { memoire.totalCostLimit = 40_000_000 }

    func image(_ tuile: Disposition.Tuile) async -> CGImage? {
        let url = tuile.fiche.url
        if let image = memoire.object(forKey: url as NSURL) { return image }
        let cote = Vignette.cote(pixels: tuile.fiche.pixels, remplir: tuile.cadre.size)
        guard let image = await Self.decoder(url, cote: cote)?.image else { return nil }
        memoire.setObject(image, forKey: url as NSURL, cost: image.bytesPerRow * image.height)
        return image
    }

    /// Vignette déjà décodée, sans attendre.
    func enMemoire(_ url: URL) -> CGImage? { memoire.object(forKey: url as NSURL) }

    /// Une vignette déjà sortie de l'écran n'est pas décodée.
    @concurrent
    private nonisolated static func decoder(_ url: URL, cote: Int) async -> Vignette? {
        Task.isCancelled ? nil : Vignette(url, cote: cote)
    }
}

/// Ouvre le plateau et applique ses actions. Il ne prend le clavier que pour la recherche, sans activer l'app.
@MainActor
final class PlateauControleur {
    private let modele: Modele
    private let textes: Textes
    let miseAJour: MiseAJour
    private let cadres: () -> (plateau: NSRect, etendu: NSRect)
    private let dire: (String, (() -> Void)?) -> Void
    private let reglages: () -> Void
    private let apercevoir: (URL, [Fiche]) -> Void
    private let termine: () -> Void
    private var ouvert: (plateau: Plateau, panneau: PanneauVerre)?
    private var finition: Task<Void, Never>?
    private var deploye = false
    /// Échap n'est réservé que pendant une sélection : le reste du temps, il va à l'app active.
    private lazy var echap: Raccourci = Raccourci(.echap) { [weak self] in self?.ouvert?.plateau.toutDecocher() }
    var estOuvert: Bool { ouvert != nil }

    init(
        modele: Modele, textes: Textes, miseAJour: MiseAJour, cadres: @escaping () -> (plateau: NSRect, etendu: NSRect),
        dire: @escaping (String, (() -> Void)?) -> Void, reglages: @escaping () -> Void,
        apercevoir: @escaping (URL, [Fiche]) -> Void, termine: @escaping () -> Void
    ) {
        self.modele = modele
        self.textes = textes
        self.miseAJour = miseAJour
        self.cadres = cadres
        self.dire = dire
        self.reglages = reglages
        self.apercevoir = apercevoir
        self.termine = termine
    }

    // MARK: Ouvrir et fermer

    func ouvrir() {
        guard ouvert == nil else { return }
        let plateau = Plateau(dossier: modele.dossier, taille: cadres().plateau.size, textes: textes)
        plateau.selectionChangee = { [weak self] active in
            if active { self?.echap.activer() } else { self?.echap.desactiver() }
        }
        let panneau = PanneauVerre(contenu: PlateauVue(modele: modele, plateau: plateau, controleur: self))
        // Pendant une sélection, Échap est réservé et n'arrive pas ici.
        panneau.touche = { [weak self, weak plateau] code in
            guard code == 53, let plateau else { return false }
            if plateau.saisie.isEmpty { self?.fermer() } else { plateau.saisie = "" }
            return true
        }
        ouvert = (plateau, panneau)
        modele.plateauOuvert = true
        deploye = false
        // La fenêtre va jusqu'à la capsule le temps de l'animation, puis libère les clics autour du plateau.
        replacer()
        panneau.orderFrontRegardless()
        finition = Task { [weak self] in
            try? await Task.sleep(for: .seconds(Passage.Etape.visible.duree + 0.1))
            guard !Task.isCancelled, let self else { return }
            deploye = true
            replacer()
        }
    }

    func fermer() {
        guard let (plateau, panneau) = ouvert else { return }
        ouvert = nil // Fermé, le plateau n'occupe plus de mémoire.
        modele.plateauOuvert = false
        finition?.cancel()
        echap.desactiver()
        textes.arreter()
        panneau.placer(cadres().etendu)
        plateau.passage.quitter(.rangee, panneau: panneau, termine: termine)
    }

    func replacer() {
        guard let (plateau, panneau) = ouvert else { return }
        let cadres = cadres()
        plateau.taille = cadres.plateau.size
        panneau.placer(deploye ? cadres.plateau : cadres.etendu)
    }

    func ouvrirReglages() { reglages() }

    // MARK: Actions

    /// Ouvre l'aperçu ; les flèches y suivent l'ordre du plateau. Pendant une sélection, un clic coche ou décoche.
    func ouvrirImage(_ url: URL) {
        guard let plateau = ouvert?.plateau else { return }
        guard plateau.selection.isEmpty else { return plateau.cocher(url) }
        apercevoir(url, plateau.disposition.tuiles.map(\.fiche))
    }

    /// L'épingle a été changée dans l'aperçu.
    func epinglee(_ url: URL, _ oui: Bool) { ouvert?.plateau.epingler([url], oui) }

    /// Glisser une capture cochée emporte toute la sélection ; une capture non cochée part seule.
    func compagnes(_ url: URL) -> [(url: URL, image: CGImage?)] {
        guard let plateau = ouvert?.plateau, plateau.selection.contains(url) else { return [] }
        return plateau.cochees.filter { $0.url != url }.map { ($0.url, plateau.miniatures.enMemoire($0.url)) }
    }

    /// Pendant le glisser, Échap doit annuler le glisser et non la sélection.
    func glisser(_ enCours: Bool) {
        if enCours { echap.desactiver() } else if ouvert?.plateau.selection.isEmpty == false { echap.activer() }
    }

    func deposees(_ nombre: Int) {
        ouvert?.plateau.toutDecocher()
        dire(nombre > 1 ? "\(nombre) captures déposées" : "Capture déposée", nil)
    }

    func copier(_ urls: [URL]) {
        guard !urls.isEmpty else { return }
        ouvert?.plateau.toutDecocher()
        Task {
            do {
                try await PressePapiers.copier(urls)
                dire(urls.count > 1 ? "\(urls.count) captures copiées" : "Capture copiée", nil)
            } catch {
                journaliser("copie", error)
                dire("Impossible de copier", nil)
            }
        }
    }

    /// Si tout est déjà épinglé, retire l'épingle.
    func epinglerSelection() {
        guard let plateau = ouvert?.plateau else { return }
        let fiches = plateau.cochees
        guard !fiches.isEmpty else { return }
        let epinglee = !fiches.allSatisfy(\.epinglee)
        var faites: Set<URL> = []
        var erreur: (any Error)?
        for fiche in fiches {
            do {
                try Epingle.ecrire(epinglee, sur: fiche.url)
                faites.insert(fiche.url)
            } catch { erreur = error }
        }
        plateau.toutDecocher()
        plateau.epingler(faites, epinglee)
        if let erreur {
            journaliser("épingle", erreur)
            return dire("\(faites.count) sur \(fiches.count) : épingle impossible pour les autres", nil)
        }
        dire(epinglee ? (fiches.count > 1 ? "Épinglées" : "Épinglée") : "Épingle retirée", nil)
    }

    func supprimerSelection() {
        guard let plateau = ouvert?.plateau else { return }
        let urls = plateau.cochees.map(\.url)
        guard !urls.isEmpty else { return }
        plateau.toutDecocher()
        // Tout de suite, sans attendre la fin du message : quitter l'app ne laisse rien en suspens.
        var jetees: [Jetee] = []
        var erreur: (any Error)?
        for url in urls {
            do { jetees.append(try Jetee(url)) } catch { erreur = error }
        }
        if let erreur { journaliser("corbeille", erreur) }
        guard !jetees.isEmpty else { return dire("Impossible de supprimer", nil) }
        plateau.retirer(Set(jetees.map(\.origine)))
        let texte = if erreur != nil {
            "\(jetees.count) sur \(urls.count) à la corbeille"
        } else {
            jetees.count > 1 ? "\(jetees.count) mises à la corbeille" : "Mise à la corbeille"
        }
        dire(texte) { [weak self, jetees] in self?.remettre(jetees) }
    }

    /// Le dossier est surveillé : les captures réapparaissent d'elles-mêmes dans le plateau.
    private func remettre(_ jetees: [Jetee]) {
        var restees = 0
        for jetee in jetees {
            do { try jetee.remettre() } catch {
                restees += 1
                journaliser("annulation", error)
            }
        }
        if restees > 0 {
            dire(restees > 1 ? "\(restees) captures sont restées dans la corbeille" : "Une capture est restée dans la corbeille", nil)
        }
    }
}
