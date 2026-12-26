import Foundation
import Vision

/// Lit le texte des images dans un processus à part, lancé au besoin et arrêté peu après.
/// L'outil de macOS garde beaucoup de mémoire une fois utilisé ; elle est rendue quand le processus s'arrête.
///
/// Une demande par ligne, une réponse par ligne, en JSON : un nom de fichier peut contenir un retour à la ligne.
/// Tout l'état n'est touché que depuis `file`.
final class LecteurTexte: @unchecked Sendable {
    static let option = "--lire-texte"

    private struct Reponse: Codable {
        /// Absent si l'image n'a pas pu être lue.
        var texte: String?
    }

    private static let repos = DispatchTimeInterval.seconds(5)

    private let file = DispatchQueue(label: "io.github.rnj-t.captures.lecture", qos: .utility)
    private var ouvert: (processus: Process, demandes: FileHandle, reponses: FileHandle)?
    private var tampon = Data()
    private var demandes = 0

    private static func enLigne(_ valeur: some Encodable) throws -> Data {
        var donnees = try JSONEncoder().encode(valeur)
        donnees.append(10)
        return donnees
    }

    // MARK: Côté app

    func lire(_ url: URL) async throws -> String {
        try Task.checkCancellation()
        return try await withCheckedThrowingContinuation { suite in
            file.async { suite.resume(with: Result { try self.demander(url) }) }
        }
    }

    private func demander(_ url: URL) throws -> String {
        demandes += 1
        let numero = demandes
        defer {
            file.asyncAfter(deadline: .now() + Self.repos) { if self.demandes == numero { self.arreter() } }
        }
        do {
            let lecteur = try ouvert ?? lancer()
            try lecteur.demandes.write(contentsOf: Self.enLigne(url.path(percentEncoded: false)))
            let reponse = try JSONDecoder().decode(Reponse.self, from: ligne(lecteur.reponses))
            guard let texte = reponse.texte else { throw CocoaError(.fileReadCorruptFile) }
            return texte
        } catch {
            if ouvert?.processus.isRunning != true { arreter() }
            throw error
        }
    }

    private func lancer() throws -> (processus: Process, demandes: FileHandle, reponses: FileHandle) {
        let entree = Pipe(), sortie = Pipe(), processus = Process()
        processus.executableURL = Bundle.main.executableURL
        processus.arguments = [Self.option]
        processus.standardInput = entree
        processus.standardOutput = sortie
        processus.standardError = FileHandle.nullDevice
        try processus.run()
        let nouveau = (processus, entree.fileHandleForWriting, sortie.fileHandleForReading)
        ouvert = nouveau
        tampon = Data()
        return nouveau
    }

    private func ligne(_ reponses: FileHandle) throws -> Data {
        while true {
            if let fin = tampon.firstIndex(of: 10) {
                defer { tampon = Data(tampon[(fin + 1)...]) }
                return Data(tampon[..<fin])
            }
            let recu = reponses.availableData
            // Le lecteur s'est arrêté sans répondre.
            guard !recu.isEmpty else {
                arreter()
                throw CocoaError(.fileReadUnknown)
            }
            tampon += recu
        }
    }

    /// Sans demande à lire, le processus se termine de lui-même. C'est aussi le cas si l'app se ferme.
    private func arreter() {
        guard let (_, demandes, _) = ouvert else { return }
        try? demandes.close()
        ouvert = nil
    }

    // MARK: Côté lecteur

    static func servir() async {
        while let ligne = readLine() {
            var reponse = Reponse()
            if let chemin = try? JSONDecoder().decode(String.self, from: Data(ligne.utf8)) {
                reponse.texte = try? await reconnaitre(URL(filePath: chemin))
            }
            guard let donnees = try? enLigne(reponse) else { return }
            try? FileHandle.standardOutput.write(contentsOf: donnees)
        }
    }

    private static func reconnaitre(_ url: URL) async throws -> String {
        var demande = RecognizeTextRequest()
        demande.recognitionLevel = .accurate
        demande.automaticallyDetectsLanguage = true
        demande.recognitionLanguages = [Locale.Language(identifier: "fr-FR"), Locale.Language(identifier: "en-US")]
        let lignes = try await demande.perform(on: url)
        return lignes.compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
    }
}
