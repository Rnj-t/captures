import CapturesCoeur
import CoreGraphics
import Foundation
import Testing

struct ZoneTests {
    private let ecran = CGRect(x: 0, y: 0, width: 1440, height: 900)

    @Test func traceeDansTousLesSens() {
        let attendu = CGRect(x: 100, y: 200, width: 300, height: 150)
        #expect(Zone.tracee(de: CGPoint(x: 100, y: 200), a: CGPoint(x: 400, y: 350), dans: ecran) == attendu)
        #expect(Zone.tracee(de: CGPoint(x: 400, y: 350), a: CGPoint(x: 100, y: 200), dans: ecran) == attendu)
    }

    @Test func limiteeALEcran() {
        let zone = Zone.tracee(de: CGPoint(x: 1400, y: 850), a: CGPoint(x: 1600, y: 1000), dans: ecran)
        #expect(zone == CGRect(x: 1400, y: 850, width: 40, height: 50))
    }

    @Test func clicOuCadreMinuscule() {
        let point = CGPoint(x: 100, y: 100)
        #expect(Zone.tracee(de: point, a: point, dans: ecran) == nil)
        #expect(Zone.tracee(de: point, a: CGPoint(x: 103, y: 102), dans: ecran) == nil)
        #expect(Zone.tracee(de: point, a: CGPoint(x: 300, y: 100), dans: ecran) == nil)
    }

    /// Second écran placé à gauche et plus haut que le principal.
    @Test func repereDuSecondEcran() {
        let second = CGRect(x: -1920, y: 300, width: 1920, height: 1080)
        let zone = CGRect(x: -1900, y: 1280, width: 200, height: 80)
        #expect(Zone.locale(zone, dans: second, echelle: 1) == CGRect(x: 20, y: 20, width: 200, height: 80))
    }

    @Test func caleeSurLesPixels() {
        let zone = CGRect(x: 10.3, y: 100.2, width: 50.1, height: 40.4)
        #expect(Zone.locale(zone, dans: ecran, echelle: 2) == CGRect(x: 10.5, y: 759.5, width: 50, height: 40.5))
        #expect(Zone.locale(zone, dans: ecran, echelle: 1) == CGRect(x: 10, y: 759, width: 50, height: 41))
    }

    @Test func nomSansDoublon() throws {
        let dossier = URL(filePath: "/essai", directoryHint: .isDirectory)
        let date = Date(timeIntervalSince1970: 0)
        let fuseau = try #require(TimeZone(secondsFromGMT: 0))
        #expect(NomCapture.libre(dans: dossier, date: date, fuseau: fuseau, existe: { _ in false })
            .lastPathComponent == "Capture 1970-01-01 à 00.00.00.png")
        #expect(NomCapture.libre(dans: dossier, date: date, fuseau: fuseau) { !$0.lastPathComponent.contains("(3)") }
            .lastPathComponent == "Capture 1970-01-01 à 00.00.00 (3).png")
    }
}
