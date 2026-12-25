// Simule la souris sur la capsule rangée en bas à droite : « clic » ou « glisser » vers le haut à gauche.
import AppKit

let ecran = NSScreen.main!
let zone = ecran.visibleFrame
func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: ecran.frame.height - y) }
let capsule = point(zone.maxX - 91, zone.minY + 48)
let arrivee = point(zone.minX + 200, zone.maxY - 150)

func envoyer(_ type: CGEventType, _ lieu: CGPoint) {
    CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: lieu, mouseButton: .left)?.post(tap: .cghidEventTap)
    usleep(20_000)
}

envoyer(.mouseMoved, capsule)
envoyer(.leftMouseDown, capsule)
if CommandLine.arguments.last == "glisser" {
    for pas in 1...30 {
        let t = CGFloat(pas) / 30
        envoyer(.leftMouseDragged, CGPoint(
            x: capsule.x + (arrivee.x - capsule.x) * t, y: capsule.y + (arrivee.y - capsule.y) * t
        ))
    }
    envoyer(.leftMouseUp, arrivee)
} else {
    envoyer(.leftMouseUp, capsule)
}
