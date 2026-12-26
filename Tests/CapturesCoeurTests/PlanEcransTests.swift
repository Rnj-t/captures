import CapturesCoeur
import CoreGraphics
import Testing

struct PlanEcransTests {
    static let portable = CGRect(x: 0, y: 0, width: 1512, height: 982)
    static let dispositions: [[CGRect]] = [
        [portable, CGRect(x: 1512, y: 0, width: 2560, height: 1440)],
        [portable, CGRect(x: -2560, y: -300, width: 2560, height: 1440)],
        [portable, CGRect(x: -500, y: 982, width: 2560, height: 1440)],
        [portable, CGRect(x: 1512, y: -400, width: 1080, height: 1920), CGRect(x: -1920, y: 100, width: 1920, height: 1080)],
        [portable, CGRect(x: 0, y: 982, width: 1080, height: 1920), CGRect(x: 1512, y: 0, width: 5120, height: 1440),
         CGRect(x: 1080, y: 1440, width: 3840, height: 2160)],
        // Rangée de trois, dont le portable à droite, et un moniteur en dessous.
        [CGRect(x: 0, y: 0, width: 1710, height: 1107), CGRect(x: -6000, y: 0, width: 3440, height: 1440),
         CGRect(x: -2560, y: 0, width: 2560, height: 1440), CGRect(x: -3774, y: -1692, width: 3008, height: 1692)],
        (0..<4).map { CGRect(x: 2560 * $0, y: 0, width: 2560, height: 1440) },
        (0..<4).map { CGRect(x: 0, y: 1440 * $0, width: 2560, height: 1440) },
        (0..<4).map { CGRect(x: 2560 * ($0 % 2), y: 1440 * ($0 / 2), width: 2560, height: 1440) },
    ]

    @Test(arguments: dispositions)
    func respecteLaPlaceDesMoniteurs(ecrans: [CGRect]) {
        let plan = PlanEcrans(ecrans)
        #expect(plan.cases.map(\.rang).sorted() == Array(ecrans.indices))
        for a in plan.cases {
            #expect(CGRect(origin: .zero, size: plan.taille).contains(a.cadre))
            #expect(a.cadre.width >= a.miniature.width + 2 * PlanEcrans.marge)
            for b in plan.cases where a.rang != b.rang {
                #expect(!a.cadre.intersects(b.cadre))
                if ecrans[a.rang].maxX <= ecrans[b.rang].minX { #expect(a.cadre.maxX < b.cadre.minX) }
                // Plus haut sur le bureau : plus haut dans le plan, dont l'origine est en haut.
                if ecrans[a.rang].minY >= ecrans[b.rang].maxY { #expect(a.cadre.maxY < b.cadre.minY) }
            }
        }
        #expect(plan.taille.width < 620 && plan.taille.height < 480)
        #expect(plan.cases.allSatisfy { max($0.miniature.width, $0.miniature.height) >= 48 })
    }

    @Test func sansMoniteur() { #expect(PlanEcrans([]).taille == .zero) }

    @Test func distingueLesNomsIdentiques() {
        #expect(PlanEcrans.distinguer(["Dell", "Écran intégré", "Dell"]) == ["Dell (1)", "Écran intégré", "Dell (2)"])
        #expect(PlanEcrans.distinguer(["A", "B"]) == ["A", "B"])
    }
}
