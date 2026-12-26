import CapturesCoeur
import CoreGraphics
import Testing

struct DeploiementTests {
    let zone = CGRect(x: 100, y: 50, width: 1000, height: 800)

    @Test(arguments: Coin.allCases, Deploiement.allCases)
    func sOuvreVersLInterieur(coin: Coin, deploiement: Deploiement) {
        let capsule = coin.cadre(taille: CGSize(width: 208, height: 56), dans: zone, marge: 20)
        let bouton = coin.cadreBouton(largeur: 56, capsule: capsule)
        let taille = deploiement.taille ?? CGSize(width: 120, height: 104)
        let cadre = deploiement.cadre(taille: taille, bouton: bouton, coin: coin, ecart: 10)
        #expect(capsule.contains(bouton))
        #expect(zone.contains(cadre))
        #expect(cadre.size == taille)
        // Le reste de la capsule reste libre : on peut toujours ouvrir le plateau.
        let reste = CGRect(x: coin.estAGauche ? capsule.minX : bouton.maxX + 10, y: capsule.minY, width: 142, height: 56)
        #expect(!cadre.intersects(reste))
        // Le + développé ne bouge pas ; les pastilles s'en détachent.
        #expect(deploiement.agranditLeBouton ? cadre.contains(bouton) : !cadre.intersects(bouton))
    }

    @Test func pastillesAuDepart() {
        #expect(Deploiement.allCases.first == .pastilles)
        #expect(Deploiement(rawValue: "inconnue") == nil)
    }
}
