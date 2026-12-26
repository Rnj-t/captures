import CapturesCoeur
import Foundation
import Testing

struct CadrageTests {
    private let ecran = CGSize(width: 1360, height: 860)

    @Test(arguments: [
        // Écran entier Retina : réduit à la largeur de la maquette.
        (CGSize(width: 2720, height: 1720), CGFloat(2), CGSize(width: 762, height: 482), CGFloat(786)),
        // Petite zone : taille réelle, sans agrandissement.
        (CGSize(width: 400, height: 200), CGFloat(2), CGSize(width: 200, height: 100), CGFloat(540)),
        // Très haute : limitée par la hauteur de l'écran.
        (CGSize(width: 1000, height: 6500), CGFloat(1), CGSize(width: 100, height: 650), CGFloat(540)),
        // Illisible : la place d'un message.
        (CGSize.zero, CGFloat(2), CGSize(width: 420, height: 240), CGFloat(540)),
    ])
    func tientDansLEcran(pixels: CGSize, echelle: CGFloat, image: CGSize, largeur: CGFloat) {
        let cadrage = Cadrage(pixels: pixels, echelle: echelle, ecran: ecran)
        #expect(cadrage.image == image)
        #expect(cadrage.largeur == largeur)
    }

    @Test func ditLeJourEtLHeure() throws {
        var calendrier = Calendar(identifier: .gregorian)
        calendrier.timeZone = try #require(TimeZone(identifier: "Europe/Paris"))
        let date = try #require(calendrier.date(from: DateComponents(year: 2026, month: 12, day: 25, hour: 9, minute: 5)))
        let lendemain = date.addingTimeInterval(86_400)
        #expect(jourEtHeure(date, maintenant: lendemain, calendrier: calendrier) == "Hier à 09:05")
    }
}
