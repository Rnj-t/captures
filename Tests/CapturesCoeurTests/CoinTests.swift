import CapturesCoeur
import CoreGraphics
import Testing

struct CoinTests {
    let zone = CGRect(x: 100, y: 50, width: 1000, height: 800)
    let taille = CGSize(width: 208, height: 56)

    @Test(arguments: [
        (CGPoint(x: 110, y: 840), Coin.hautGauche),
        (CGPoint(x: 1090, y: 840), .hautDroite),
        (CGPoint(x: 110, y: 60), .basGauche),
        (CGPoint(x: 1090, y: 60), .basDroite),
    ])
    func rangeAuPlusProche(point: CGPoint, attendu: Coin) {
        #expect(Coin.plusProche(de: point, dans: zone) == attendu)
    }

    @Test(arguments: Coin.allCases)
    func toutResteALEcran(coin: Coin) {
        let capsule = coin.cadre(taille: taille, dans: zone, marge: 20)
        let plateau = coin.cadrePlateau(
            taille: CGSize(width: 384, height: 572), capsule: capsule, dans: zone, ecart: 10, marge: 20
        )
        #expect(zone.contains(capsule))
        #expect(zone.contains(plateau))
        #expect(!plateau.intersects(capsule))
        #expect(Coin.plusProche(de: CGPoint(x: capsule.midX, y: capsule.midY), dans: zone) == coin)
    }

    @Test func plateauRaccourciSurPetitEcran() {
        let petit = CGRect(x: 0, y: 0, width: 800, height: 400)
        let capsule = Coin.basDroite.cadre(taille: taille, dans: petit, marge: 20)
        let plateau = Coin.basDroite.cadrePlateau(
            taille: CGSize(width: 384, height: 572), capsule: capsule, dans: petit, ecart: 10, marge: 20
        )
        #expect(plateau.height == 294)
        #expect(petit.contains(plateau))
    }

    @Test func leMessageVaVersLInterieur() {
        let capsule = CGRect(x: 100, y: 20, width: 208, height: 56), taille = CGSize(width: 150, height: 56)
        #expect(Coin.basDroite.cadreMessage(taille: taille, capsule: capsule, ecart: 10).maxX == 90)
        #expect(Coin.hautGauche.cadreMessage(taille: taille, capsule: capsule, ecart: 10).minX == 318)
        #expect(Coin.basGauche.cadreMessage(taille: taille, capsule: capsule, ecart: 10).minY == 20)
    }
}
