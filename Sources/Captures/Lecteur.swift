import CapturesCoeur
import Foundation
import ImageIO
import os
import Vision

/// Lit le texte des images, ou les réduit pour l'aperçu, dans un processus à part, lancé au besoin et arrêté peu après.
/// Les outils de macOS gardent beaucoup de mémoire une fois utilisés ; elle est rendue quand le processus s'arrête.
///
/// Une demande par ligne, une réponse par ligne, en JSON : un nom de fichier peut contenir un retour à la ligne.
/// Les pixels d'une image suivent sa ligne de réponse. Tout l'état n'est touché que depuis `file`.
final class Lecteur: @unchecked Sendable {
    static let option = "--lecteur"

    private struct Demande: Codable {
        var chemin: String
        /// Plus grand côté de l'image voulue ; absent pour lire son texte.
        var cote: Int?
    }

    private struct Reponse: Codable {
        /// Les deux sont absents si l'image n'a pas pu être lue.
        var texte: String?
        var image: Dimensions?
    }

    private struct Dimensions: Codable {
        var largeur: Int
        var hauteur: Int
        var octets: Int { 4 * largeur * hauteur }
    }

    private static let repos = DispatchTimeInterval.seconds(5)
    private static var couleurs: CGColorSpace { CGColorSpace(name: CGColorSpace.displayP3)! }
    private static let format = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue

    private let presse: Bool
    private let file: DispatchQueue
    private var ouvert: (processus: Process, demandes: FileHandle, reponses: FileHandle)?
    private var tampon = Data()
    private var demandes = 0

    /// `presse` : quelqu'un attend le résultat. Sinon, la lecture ne doit pas gêner le reste du Mac.
    init(presse: Bool) {
        self.presse = presse
        file = DispatchQueue(label: "io.github.rnj-t.captures.lecture", qos: presse ? .userInitiated : .utility)
    }

    private static func enLigne(_ valeur: some Encodable) throws -> Data {
        var donnees = try JSONEncoder().encode(valeur)
        donnees.append(10)
        return donnees
    }

    // MARK: Côté app

    func texte(_ url: URL) async throws -> String {
        try await executer {
            guard let texte = try self.demander(url, cote: nil).texte else { throw CocoaError(.fileReadCorruptFile) }
            return texte
        }
    }

    func image(_ url: URL, cote: Int) async throws -> Vignette {
        try await executer {
            guard let taille = try self.demander(url, cote: cote).image else { throw CocoaError(.fileReadCorruptFile) }
            let pixels = try self.recevoir(taille.octets)
            guard let source = CGDataProvider(data: pixels as CFData), let image = CGImage(
                width: taille.largeur, height: taille.hauteur, bitsPerComponent: 8, bitsPerPixel: 32,
                bytesPerRow: 4 * taille.largeur, space: Self.couleurs, bitmapInfo: CGBitmapInfo(rawValue: Self.format),
                provider: source, decode: nil, shouldInterpolate: true, intent: .defaultIntent
            ) else { throw CocoaError(.fileReadCorruptFile) }
            return Vignette(id: url, image: image)
        }
    }

    /// Une demande annulée avant son tour n'est pas envoyée.
    private func executer<Resultat: Sendable>(_ travail: @escaping @Sendable () throws -> Resultat) async throws -> Resultat {
        let annulee = OSAllocatedUnfairLock(initialState: false)
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { suite in
                file.async {
                    suite.resume(with: Result {
                        if annulee.withLock({ $0 }) { throw CancellationError() }
                        return try travail()
                    })
                }
            }
        } onCancel: {
            annulee.withLock { $0 = true }
        }
    }

    private func demander(_ url: URL, cote: Int?) throws -> Reponse {
        demandes += 1
        let numero = demandes
        defer {
            file.asyncAfter(deadline: .now() + Self.repos) { if self.demandes == numero { self.arreter() } }
        }
        do {
            let lecteur = try ouvert ?? lancer()
            try lecteur.demandes.write(contentsOf: Self.enLigne(Demande(chemin: url.path(percentEncoded: false), cote: cote)))
            return try JSONDecoder().decode(Reponse.self, from: ligne())
        } catch {
            arreter() // Le prochain essai repart d'un processus neuf.
            throw error
        }
    }

    private func lancer() throws -> (processus: Process, demandes: FileHandle, reponses: FileHandle) {
        let entree = Pipe(), sortie = Pipe(), processus = Process()
        processus.executableURL = Bundle.main.executableURL
        processus.arguments = [Self.option]
        processus.qualityOfService = presse ? .userInitiated : .utility
        processus.standardInput = entree
        processus.standardOutput = sortie
        processus.standardError = FileHandle.nullDevice
        try processus.run()
        let nouveau = (processus, entree.fileHandleForWriting, sortie.fileHandleForReading)
        ouvert = nouveau
        tampon = Data()
        return nouveau
    }

    private func ligne() throws -> Data {
        while true {
            if let fin = tampon.firstIndex(of: 10) {
                defer { tampon = Data(tampon[(fin + 1)...]) }
                return Data(tampon[..<fin])
            }
            try remplir()
        }
    }

    private func recevoir(_ octets: Int) throws -> Data {
        tampon.reserveCapacity(octets)
        while tampon.count < octets { try remplir() }
        defer { tampon = Data(tampon.dropFirst(octets)) }
        return Data(tampon.prefix(octets))
    }

    private func remplir() throws {
        let recu = ouvert?.reponses.availableData ?? Data()
        // Le lecteur s'est arrêté sans répondre.
        guard !recu.isEmpty else {
            arreter()
            throw CocoaError(.fileReadUnknown)
        }
        tampon.append(recu)
    }

    /// Sans demande à lire, le processus se termine de lui-même. C'est aussi le cas si l'app se ferme.
    private func arreter() {
        guard let (_, demandes, _) = ouvert else { return }
        try? demandes.close()
        ouvert = nil
        tampon = Data()
    }

    // MARK: Côté lecteur

    static func servir() async {
        while let ligne = readLine() {
            var reponse = Reponse(), pixels = Data()
            if let demande = try? JSONDecoder().decode(Demande.self, from: Data(ligne.utf8)) {
                let url = URL(filePath: demande.chemin)
                if let cote = demande.cote {
                    if let (taille, contenu) = reduire(url, cote: cote) {
                        reponse.image = taille
                        pixels = contenu
                    }
                } else {
                    reponse.texte = try? await reconnaitre(url)
                }
            }
            guard var donnees = try? enLigne(reponse) else { return }
            donnees.append(pixels)
            do { try FileHandle.standardOutput.write(contentsOf: donnees) } catch { return }
        }
    }

    private static func reduire(_ url: URL, cote: Int) -> (Dimensions, Data)? {
        guard let image = Vignette(url, cote: cote)?.image else { return nil }
        let taille = Dimensions(largeur: image.width, hauteur: image.height)
        guard let contexte = CGContext(
            data: nil, width: taille.largeur, height: taille.hauteur, bitsPerComponent: 8,
            bytesPerRow: 4 * taille.largeur, space: couleurs, bitmapInfo: format
        ) else { return nil }
        contexte.draw(image, in: CGRect(x: 0, y: 0, width: taille.largeur, height: taille.hauteur))
        guard let pixels = contexte.data else { return nil }
        return (taille, Data(bytes: pixels, count: taille.octets))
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
