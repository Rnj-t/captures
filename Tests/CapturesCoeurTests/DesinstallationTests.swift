import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import CapturesCoeur

struct DesinstallationTests {
    @Test func reconnaitLesNomsDeLApp() {
        let nom = NomCapture.libre(dans: URL(filePath: "/tmp"), existe: { _ in false }).lastPathComponent
        #expect(NomCapture.reconnait(nom))
        #expect(NomCapture.reconnait(nom.decomposedStringWithCanonicalMapping))
        #expect(NomCapture.reconnait("Capture 2026-12-25 à 20.15.03 (2).png"))
        #expect(NomCapture.reconnait("Capture 2026-12-25 à 20.15.03 2.png"))
        #expect(!NomCapture.reconnait("Capture d'écran 2026-12-25 à 20.15.03.png"))
        #expect(!NomCapture.reconnait("Capture 2026-12-25 à 20.15.03.jpg"))
        #expect(!NomCapture.reconnait("Vacances.png"))
    }

    @Test func neTrouveQueLesCapturesDeLApp() throws {
        let dossier = try temporaire()
        defer { try? FileManager.default.removeItem(at: dossier) }
        let capture = "Capture 2026-12-25 à 20.15.03.png"
        try ecrirePNG(dossier.appending(path: capture))
        try ecrirePNG(dossier.appending(path: "Vacances.png"))
        let trouvees = Desinstallation.captures(dans: dossier).map { $0.lastPathComponent.precomposedStringWithCanonicalMapping }
        #expect(trouvees == [capture])
    }

    @Test func nEffaceQueLesTraces() throws {
        let bibliotheque = try temporaire()
        defer { try? FileManager.default.removeItem(at: bibliotheque) }
        let traces = Desinstallation.Traces(
            bibliotheque: bibliotheque, identifiant: "essai", copies: bibliotheque.appending(path: "Captures-copie")
        )
        let certificat = bibliotheque.appending(path: "Application Support/Captures-signature", directoryHint: .isDirectory)
        for dossier in traces.toutes + [certificat] {
            try FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
        }
        #expect(Desinstallation.supprimer(traces.toutes))
        #expect(FileManager.default.fileExists(atPath: certificat.path(percentEncoded: false)))
        // Rien à supprimer : c'est aussi un succès.
        #expect(Desinstallation.supprimer(traces.toutes))
    }

    @Test func neRetireQuUnDossierVide() throws {
        let dossier = try temporaire()
        defer { try? FileManager.default.removeItem(at: dossier) }
        let chemin = dossier.path(percentEncoded: false)
        let note = dossier.appending(path: "notes.txt")
        try Data("texte".utf8).write(to: note)
        try Data().write(to: dossier.appending(path: ".DS_Store"))
        Desinstallation.retirerSiVide(dossier)
        #expect(FileManager.default.fileExists(atPath: note.path(percentEncoded: false)))
        try FileManager.default.removeItem(at: note)
        Desinstallation.retirerSiVide(dossier)
        #expect(!FileManager.default.fileExists(atPath: chemin))
    }

    private func temporaire() throws -> URL {
        let dossier = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
        return dossier
    }

    private func ecrirePNG(_ url: URL) throws {
        let contexte = try #require(CGContext(
            data: nil, width: 4, height: 4, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        let image = try #require(contexte.makeImage())
        let sortie = try #require(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(sortie, image, nil)
        #expect(CGImageDestinationFinalize(sortie))
    }
}
