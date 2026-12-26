import CapturesCoeur
import CoreGraphics
import Foundation
import Testing

struct FenetreTests {
    private func infos(_ numero: Int, _ cadre: CGRect, niveau: Int = 0, app: Int = 7, opacite: Double = 1) -> [String: Any] {
        [
            kCGWindowNumber as String: numero, kCGWindowLayer as String: niveau, kCGWindowOwnerPID as String: app,
            kCGWindowAlpha as String: opacite, kCGWindowBounds as String: cadre.dictionaryRepresentation as NSDictionary,
        ]
    }

    @Test func passeDansLeRepereDAppKit() {
        let lues = Fenetre.lire([infos(3, CGRect(x: 100, y: 50, width: 400, height: 300))], sauf: 1, hauteur: 900)
        #expect(lues == [Fenetre(numero: 3, cadre: CGRect(x: 100, y: 550, width: 400, height: 300))])
    }

    /// Un second écran placé au-dessus du principal a des ordonnées négatives chez macOS.
    @Test func fenetreSurUnSecondEcran() {
        let lues = Fenetre.lire([infos(3, CGRect(x: -500, y: -400, width: 400, height: 300))], sauf: 1, hauteur: 900)
        #expect(lues.first?.cadre == CGRect(x: -500, y: 1000, width: 400, height: 300))
    }

    @Test func ecarteCeQuiNEstPasUneFenetreDUneAutreApp() {
        let cadre = CGRect(x: 0, y: 0, width: 400, height: 300)
        let liste = [
            infos(1, cadre, app: 1), infos(2, cadre, niveau: 24), infos(3, cadre, niveau: -20),
            infos(4, cadre, opacite: 0), infos(5, CGRect(x: 0, y: 0, width: 400, height: 10)), infos(6, cadre, niveau: 3),
        ]
        #expect(Fenetre.lire(liste, sauf: 1, hauteur: 900).map(\.numero) == [6])
    }

    @Test func choisitLaPlusEnAvant() {
        let fenetres = [
            Fenetre(numero: 1, cadre: CGRect(x: 100, y: 100, width: 100, height: 100)),
            Fenetre(numero: 2, cadre: CGRect(x: 0, y: 0, width: 400, height: 300)),
        ]
        #expect(Fenetre.sous(CGPoint(x: 150, y: 150), parmi: fenetres)?.numero == 1)
        #expect(Fenetre.sous(CGPoint(x: 20, y: 20), parmi: fenetres)?.numero == 2)
        #expect(Fenetre.sous(CGPoint(x: 500, y: 20), parmi: fenetres) == nil)
    }
}
