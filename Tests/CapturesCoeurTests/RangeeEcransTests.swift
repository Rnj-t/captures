import CapturesCoeur
import CoreGraphics
import Testing

struct RangeeEcransTests {
    static let portable = CGRect(x: 0, y: 0, width: 1710, height: 1107)
    static let dispositions: [[CGRect]] = [
        [portable, CGRect(x: 1710, y: 0, width: 2560, height: 1440)],
        [portable, CGRect(x: 1710, y: -400, width: 1080, height: 1920), CGRect(x: -1920, y: 100, width: 1920, height: 1080)],
        // Rangée de trois, dont le portable à droite, et un moniteur en dessous.
        [portable, CGRect(x: -6000, y: 0, width: 3440, height: 1440),
         CGRect(x: -2560, y: 0, width: 2560, height: 1440), CGRect(x: -3774, y: -1692, width: 3008, height: 1692)],
        // Quatre écrans très larges.
        (0..<4).map { CGRect(x: 5120 * $0, y: 0, width: 5120, height: 1440) },
    ]

    @Test(arguments: dispositions)
    func aligneLesMoniteurs(ecrans: [CGRect]) {
        let rangee = RangeeEcrans(ecrans)
        #expect(rangee.cases.map(\.rang) == ecrans.indices.sorted { ecrans[$0].minX < ecrans[$1].minX })
        #expect(Set(rangee.cases.map(\.miniature.height)).count == 1)
        #expect(rangee.cases.allSatisfy { $0.miniature.height >= 32 && $0.largeur >= $0.miniature.width })
        #expect(rangee.taille.width <= 600)
    }

    @Test func lePlusHautDAbord() {
        let rangee = RangeeEcrans([Self.portable, CGRect(x: 0, y: 1107, width: 2560, height: 1440)])
        #expect(rangee.cases.map(\.rang) == [1, 0])
    }

    @Test func sansMoniteur() { #expect(RangeeEcrans([]).taille == .zero) }

    @Test func distingueLesNomsIdentiques() {
        #expect(RangeeEcrans.distinguer(["Dell", "Écran intégré", "Dell"]) == ["Dell (1)", "Écran intégré", "Dell (2)"])
        #expect(RangeeEcrans.distinguer(["A", "B"]) == ["A", "B"])
    }
}
