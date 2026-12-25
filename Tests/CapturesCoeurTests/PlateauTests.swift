import CapturesCoeur
import Foundation
import Testing

struct PlateauTests {
    private let calendrier: Calendar = {
        var calendrier = Calendar(identifier: .gregorian)
        calendrier.timeZone = TimeZone(identifier: "Europe/Paris")!
        return calendrier
    }()

    private func date(_ annee: Int, _ mois: Int, _ jour: Int, _ heure: Int = 12) -> Date {
        calendrier.date(from: DateComponents(year: annee, month: mois, day: jour, hour: heure))!
    }

    private func fiche(_ nom: String, _ date: Date, _ largeur: CGFloat = 400, _ hauteur: CGFloat = 300, epinglee: Bool = false) -> Fiche {
        Fiche(url: URL(filePath: "/essai/\(nom).png"), date: date, pixels: CGSize(width: largeur, height: hauteur), epinglee: epinglee)
    }

    @Test func nommeLesJours() {
        let maintenant = date(2026, 1, 2, 0)
        func nom(_ jour: Date) -> String { nomDuJour(jour, maintenant: maintenant, calendrier: calendrier) }
        #expect(nom(date(2026, 1, 2, 23)) == "Aujourd'hui")
        #expect(nom(date(2026, 1, 1, 1)) == "Hier")
        #expect(nom(date(2025, 12, 23)) == "Mardi 23 décembre 2025")
        #expect(nomDuJour(date(2026, 1, 13), maintenant: date(2026, 3, 1), calendrier: calendrier) == "Mardi 13 janvier")
    }

    @Test func filtre() {
        let maintenant = date(2026, 1, 2)
        let fiches = [fiche("a", maintenant), fiche("b", date(2026, 1, 1), epinglee: true)]
        func noms(_ filtre: Filtre) -> [String] {
            filtre.garder(fiches, maintenant: maintenant, calendrier: calendrier).map(\.nom)
        }
        #expect(noms(.tout) == ["a", "b"])
        #expect(noms(.aujourdhui) == ["a"])
        #expect(noms(.epinglees) == ["b"])
    }

    @Test func rangeParJourSansChevauchement() {
        let jour = date(2026, 1, 2)
        let fiches = [
            fiche("a", jour), fiche("b", jour, 400, 4000), fiche("c", jour, 4000, 100),
            fiche("d", date(2026, 1, 1)), fiche("illisible", date(2026, 1, 1), 0, 0),
        ]
        let disposition = Disposition(fiches, maintenant: jour, calendrier: calendrier)
        #expect(disposition.titres.map(\.nom) == ["Aujourd'hui", "Hier"])
        #expect(disposition.tuiles.map(\.fiche.nom) == ["a", "b", "c", "d", "illisible"])

        let cadres = disposition.tuiles.map(\.cadre)
        #expect(cadres[0] == CGRect(x: 0, y: 35, width: 173, height: 130))
        #expect(cadres[1].height == 242) // Très haute : recadrée à 1,4.
        #expect(cadres[2].minX == 0 && cadres[2].height == 80) // Très large : recadrée à 0,46.
        #expect(disposition.titres[1].y > cadres[1].maxY)
        #expect(disposition.hauteur == cadres.map(\.maxY).max())
        for (rang, cadre) in cadres.enumerated() {
            #expect(cadres.dropFirst(rang + 1).allSatisfy { !$0.intersects(cadre) })
        }
    }

    @Test func neRendQueLesVignettesVisibles() {
        let jour = date(2026, 1, 2)
        let disposition = Disposition((0..<500).map { fiche("\($0)", jour) }, maintenant: jour, calendrier: calendrier)
        let visibles = disposition.tuiles(de: 10_000, a: 10_600)
        #expect(!visibles.isEmpty && visibles.count <= 14)
        #expect(Disposition([]).hauteur == 0)
    }

    @Test func litUneImageIllisibleEtSonEpingle() throws {
        let dossier = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dossier) }
        let url = dossier.appending(path: "essai.png")
        try Data("illisible".utf8).write(to: url)
        try Epingle.ecrire(true, sur: url)
        let fiches = Fiche.lire(dossier)
        #expect(fiches.count == 1)
        #expect(fiches.first?.epinglee == true)
        #expect(fiches.first?.pixels == .zero)
    }
}
