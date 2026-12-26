import CapturesCoeur
import Foundation
import Observation
import Vision

/// Texte contenu dans les captures, lu sur le Mac et gardé dans un index.
/// Les images ne sont lues que pendant que le plateau ou l'aperçu est ouvert : au repos, l'app ne calcule rien.
@MainActor
@Observable
final class Textes {
    /// Nombre d'images que la recherche ne connaît pas encore.
    private(set) var restantes = 0

    @ObservationIgnored private(set) var index = IndexTextes()
    @ObservationIgnored private var pret = false
    @ObservationIgnored private var modifie = false
    /// Images impossibles à lire, à ne pas réessayer sans fin.
    @ObservationIgnored private var echecs: Set<URL> = []
    @ObservationIgnored private var lecture: Task<Void, Never>?
    @ObservationIgnored private var ecriture: Task<Void, Never>?
    @ObservationIgnored private lazy var ouverture: Task<IndexTextes, Never> = Task { await Self.ouvrir(Self.fichier) }

    /// Pour mesurer la mémoire de l'app sans l'outil de lecture de macOS.
    private static let sansLecture = UserDefaults.standard.bool(forKey: "essaiSansTexte")

    private static let fichier = URL.applicationSupportDirectory.appending(path: "Captures/textes.json")

    private func ouvrir() async {
        guard !pret else { return }
        let lu = await ouverture.value
        guard !pret else { return }
        index = lu
        pret = true
    }

    /// Texte d'une image, vide si elle n'en contient pas.
    func texte(_ fiche: Fiche) async -> String {
        await ouvrir()
        if let connu = index.texte(fiche) { return connu }
        if Self.sansLecture { return "" }
        do {
            let texte = try await Self.lire(fiche.url)
            index.noter(texte, pour: fiche)
            modifie = true
            return texte
        } catch {
            if !(error is CancellationError), !Task.isCancelled {
                echecs.insert(fiche.url)
                journaliser("lecture du texte", error)
            }
            return ""
        }
    }

    /// Lit les images encore inconnues, de la plus récente à la plus ancienne, sans gêner le reste du Mac.
    /// `oublier` retire de l'index les images absentes. `progres` est appelé après chaque image.
    func lire(_ fiches: [Fiche], oublier: Bool, progres: @escaping () -> Void) {
        let precedente = lecture
        precedente?.cancel()
        lecture = Task(priority: .utility) {
            await precedente?.value
            await ouvrir()
            guard !Task.isCancelled else { return }
            if oublier, index.garder(fiches) { modifie = true }
            let inconnues = fiches.filter { $0.pixels != .zero && index.texte($0) == nil && !echecs.contains($0.url) }
            restantes = inconnues.count
            progres()
            for (rang, fiche) in inconnues.enumerated() {
                _ = await texte(fiche)
                guard !Task.isCancelled else { break }
                restantes = inconnues.count - rang - 1
                progres()
                if rang % 20 == 19 { enregistrer() }
            }
            enregistrer()
        }
    }

    func arreter() {
        lecture?.cancel()
        restantes = 0
        enregistrer()
    }

    func enregistrer() {
        guard modifie else { return }
        modifie = false
        ecriture = Task { [index, ecriture] in
            await ecriture?.value
            do { try await Self.enregistrer(index, Self.fichier) } catch { journaliser("index", error) }
        }
    }

    @concurrent
    private nonisolated static func ouvrir(_ url: URL) async -> IndexTextes { IndexTextes.ouvrir(url) }

    @concurrent
    private nonisolated static func enregistrer(_ index: IndexTextes, _ url: URL) async throws { try index.enregistrer(url) }

    @concurrent
    private nonisolated static func lire(_ url: URL) async throws -> String {
        try Task.checkCancellation()
        var demande = RecognizeTextRequest()
        demande.recognitionLevel = .accurate
        demande.automaticallyDetectsLanguage = true
        demande.recognitionLanguages = [Locale.Language(identifier: "fr-FR"), Locale.Language(identifier: "en-US")]
        let lignes = try await demande.perform(on: url)
        return lignes.compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
    }
}
