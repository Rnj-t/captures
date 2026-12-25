import CapturesCoeur
import CoreGraphics
import Foundation
import Testing

struct CarteTests {
    @Test(arguments: [
        (CGSize(width: 640, height: 480), CGFloat(195)),
        (CGSize(width: 3000, height: 200), CGFloat(104)), // Très large : recadrée.
        (CGSize(width: 200, height: 3000), CGFloat(286)), // Très haute : recadrée.
    ])
    func suitLaMaquette(pixels: CGSize, hauteur: CGFloat) {
        let carte = Carte(pixels: pixels)
        #expect(carte.image == CGSize(width: 260, height: hauteur))
        #expect(carte.taille == CGSize(width: 276, height: hauteur + 66))
    }

    @Test func decodeJusteCeQuIlFaut() {
        let grande = CGSize(width: 5120, height: 2880)
        #expect(Carte(pixels: grande).cote(pixels: grande) == 520)
        let petite = CGSize(width: 40, height: 30)
        #expect(Carte(pixels: petite).cote(pixels: petite) == 40)
    }
}

struct FichiersTests {
    private func essayer(_ action: (URL) throws -> Void) throws {
        let dossier = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dossier) }
        let url = dossier.appending(path: "Capture à essayer.png")
        try Data("image".utf8).write(to: url)
        try action(url)
    }

    @Test func lEpingleSuitLImage() throws {
        try essayer { url in
            #expect(!Epingle.lire(url))
            try Epingle.ecrire(false, sur: url) // Rien à retirer : pas une erreur.
            try Epingle.ecrire(true, sur: url)
            let ailleurs = url.deletingLastPathComponent().appending(path: "Renommée.png")
            try FileManager.default.moveItem(at: url, to: ailleurs)
            #expect(Epingle.lire(ailleurs))
            try Epingle.ecrire(false, sur: ailleurs)
            #expect(!Epingle.lire(ailleurs))
            #expect(throws: POSIXError.self) { try Epingle.ecrire(true, sur: url) }
        }
    }

    @Test func laCorbeilleSAnnule() throws {
        try essayer { url in
            let jetee = try Jetee(url)
            #expect(!FileManager.default.fileExists(atPath: url.path(percentEncoded: false)))
            try jetee.remettre()
            #expect(try Data(contentsOf: url) == Data("image".utf8))
        }
    }
}
