import CapturesCoeur
import CoreGraphics
import Testing

struct GabaritTests {
    @Test(arguments: [
        (7, false, CGSize(width: 208, height: 56)),
        (0, false, CGSize(width: 122, height: 56)),
        (7, true, CGSize(width: 64, height: 32)),
        (0, true, CGSize(width: 32, height: 32)),
    ])
    func suitLaMaquette(nombre: Int, reduite: Bool, attendue: CGSize) {
        #expect(Gabarit(nombre: nombre, reduite: reduite).taille == attendue)
    }

    @Test func sansCaptureCEstUnRond() {
        for reduite in [true, false] {
            let gabarit = Gabarit(nombre: 0, reduite: reduite)
            #expect(gabarit.capsule == gabarit.hauteur)
        }
    }

    @Test func toutTientDansLePlusGrand() {
        for nombre in [0, 1, 99, 100, 1000] {
            for reduite in [true, false] {
                let taille = Gabarit(nombre: nombre, reduite: reduite).taille
                #expect(taille.width <= Gabarit.entier.taille.width && taille.height <= Gabarit.entier.taille.height)
            }
        }
    }
}
