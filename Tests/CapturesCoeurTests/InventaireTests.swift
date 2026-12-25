import CapturesCoeur
import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers

struct InventaireTests {
    @Test func dossierAbsent() {
        #expect(Inventaire.lire(URL(filePath: "/dossier/absent")) == Inventaire())
    }

    @Test func compteLesImagesEtTrieParDate() throws {
        let dossier = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dossier) }

        for rang in 1...4 {
            let url = dossier.appending(path: "\(rang).png")
            try ecrirePNG(url)
            try FileManager.default.setAttributes(
                [.creationDate: Date(timeIntervalSince1970: Double(rang) * 1000)],
                ofItemAtPath: url.path(percentEncoded: false)
            )
        }
        try Data("texte".utf8).write(to: dossier.appending(path: "notes.txt"))

        let inventaire = Inventaire.lire(dossier)
        #expect(inventaire.nombre == 4)
        #expect(inventaire.recentes.map(\.lastPathComponent) == ["4.png", "3.png", "2.png"])

        let vignette = try #require(Vignette(inventaire.recentes[0], cote: 96))
        #expect(max(vignette.image.width, vignette.image.height) == 96)
        #expect(Vignette(dossier.appending(path: "notes.txt"), cote: 96) == nil)
    }

    private func ecrirePNG(_ url: URL) throws {
        let contexte = try #require(CGContext(
            data: nil, width: 400, height: 300, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        let image = try #require(contexte.makeImage())
        let sortie = try #require(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(sortie, image, nil)
        #expect(CGImageDestinationFinalize(sortie))
    }
}
