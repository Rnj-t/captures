import CapturesCoeur
import Foundation
import Vision

/// Texte contenu dans les captures. Il est lu sur le Mac, une seule fois par image tant que l'app tourne.
@MainActor
final class LecteurTexte {
    private var lus: [URL: (date: Date, texte: String)] = [:]

    /// Vide si l'image ne contient pas de texte, ou si elle n'a pas pu être lue.
    func texte(_ fiche: Fiche) async -> String {
        if let lu = lus[fiche.url], lu.date == fiche.date { return lu.texte }
        do {
            let texte = try await Self.lire(fiche.url)
            lus[fiche.url] = (fiche.date, texte)
            return texte
        } catch {
            if !(error is CancellationError) { journaliser("lecture du texte", error) }
            return ""
        }
    }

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
