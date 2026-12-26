import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import CapturesCoeur

struct AirDropTests {
    @Test func litLaMarqueDeMacOS() {
        // Marque relevée sur un vrai Mac, sans son identifiant.
        #expect(AirDrop.reception(marque: "0081;6b2f83cb;sharingd;X") == Date(timeIntervalSince1970: 0x6b2f83cb))
        #expect(AirDrop.reception(marque: "0083;6b2f07f6;Safari;X") == nil)
        #expect(AirDrop.reception(marque: "0081;;sharingd;X") == nil)
        #expect(AirDrop.reception(marque: "") == nil)
    }

    @Test func rangePuisRend() throws {
        let racine = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: racine) }
        let arrivees = racine.appending(path: "arrivees"), captures = racine.appending(path: "Captures")
        for dossier in [arrivees, captures] { try FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true) }
        let heure = 1_798_276_043
        try ecrirePNG(captures.appending(path: "photo.png"))
        try recevoir("photo.png", heure, dans: arrivees)
        try recevoir("ancienne.png", heure - 100, dans: arrivees)
        try ecrirePNG(arrivees.appending(path: "web.png"))

        let depuis = Date(timeIntervalSince1970: Double(heure))
        let trouvees = try AirDrop.candidates(dans: arrivees, depuis: depuis)
        #expect(trouvees.map(\.url.lastPathComponent) == ["photo.png"])
        let rangees = AirDrop.ranger(trouvees, dans: captures)
        #expect(rangees.map(\.url.lastPathComponent) == ["photo 2.png"])
        // Rangée à sa date d'arrivée.
        #expect(Inventaire.images(captures).first { $0.url.lastPathComponent == "photo 2.png" }?.date == depuis)
        // Reconnaissable dans le plateau, contrairement à la capture du même nom.
        #expect(Fiche.lire(captures).filter(\.recue).map(\.nom) == ["photo 2"])

        try #require(rangees.first).rendre()
        #expect(FileManager.default.fileExists(atPath: arrivees.appending(path: "photo.png").path(percentEncoded: false)))
        #expect(try AirDrop.candidates(dans: arrivees, depuis: depuis).isEmpty)
    }

    @Test func dossierRefuse() {
        #expect(throws: (any Error).self) { try AirDrop.candidates(dans: URL(filePath: "/dossier/absent"), depuis: .now) }
    }

    private func recevoir(_ nom: String, _ heure: Int, dans dossier: URL) throws {
        let url = dossier.appending(path: nom)
        try ecrirePNG(url)
        Marque.ecrire("com.apple.quarantine", "0081;\(String(heure, radix: 16));sharingd;", sur: url)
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
