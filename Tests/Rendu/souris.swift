// Simule la souris et le clavier. Capsule rangée en bas à droite : « clic » ouvre le plateau, « glisser » la déplace
// en haut à gauche, « bouton » lance la visée. « raccourci » et « echap » envoient des touches.
// « zone » trace le cadre x, y, largeur, hauteur (depuis le haut à gauche) ; « ecran » clique au centre.
import AppKit

let ecran = NSScreen.main!
let zone = ecran.visibleFrame
func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: ecran.frame.height - y) }
let capsule = point(zone.maxX - 91, zone.minY + 48)
// Dans la pastille au repos comme dans la capsule entière.
let pastille = point(zone.maxX - 40, zone.minY + 36)
let arrivee = point(zone.minX + 200, zone.maxY - 150)

func envoyer(_ type: CGEventType, _ lieu: CGPoint) {
    CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: lieu, mouseButton: .left)?.post(tap: .cghidEventTap)
    usleep(20_000)
}

func taper(_ touche: CGKeyCode, _ drapeaux: CGEventFlags = []) {
    for appui in [true, false] {
        let evenement = CGEvent(keyboardEventSource: nil, virtualKey: touche, keyDown: appui)
        evenement?.flags = drapeaux
        evenement?.post(tap: .cghidEventTap)
        usleep(30_000)
    }
}
func tracer(de depart: CGPoint, a arrivee: CGPoint) {
    envoyer(.mouseMoved, depart)
    envoyer(.leftMouseDown, depart)
    for pas in 1...20 {
        let t = CGFloat(pas) / 20
        envoyer(.leftMouseDragged, CGPoint(x: depart.x + (arrivee.x - depart.x) * t, y: depart.y + (arrivee.y - depart.y) * t))
    }
}
func cliquer(_ lieu: CGPoint) {
    envoyer(.mouseMoved, lieu); envoyer(.leftMouseDown, lieu); envoyer(.leftMouseUp, lieu)
}

let options = CommandLine.arguments
switch options[1] {
case "bouton": // Sans capture, le bouton est plus près du bord.
    envoyer(.mouseMoved, pastille); usleep(900_000)
    cliquer(point(zone.maxX - (options.last == "vide" ? 114 : 200), zone.minY + 48)); exit(0)
case "approcher": envoyer(.mouseMoved, pastille); exit(0)
case "eloigner": envoyer(.mouseMoved, CGPoint(x: ecran.frame.midX, y: ecran.frame.midY)); exit(0)
case "taille": // Taille du verre de l'app dont on donne le numéro, sans la marge de l'ombre.
    let fenetres = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []
    for fenetre in fenetres where fenetre[kCGWindowOwnerPID as String] as? Int == Int(options[2]) {
        guard let cadre = fenetre[kCGWindowBounds as String] as? [String: Double] else { continue }
        print("\(Int(cadre["Width"]!) - 48)x\(Int(cadre["Height"]!) - 48)")
    }
    exit(0)
case "raccourci": taper(19, [.maskCommand, .maskShift]); exit(0)
case "echap": taper(53); exit(0)
case "ecran": cliquer(CGPoint(x: ecran.frame.midX, y: ecran.frame.midY)); exit(0)
case "zone":
    let n = options[2...5].map { CGFloat(Double($0)!) }
    let fin = CGPoint(x: n[0] + n[2], y: n[1] + n[3])
    tracer(de: CGPoint(x: n[0], y: n[1]), a: fin)
    if options.count > 6 { usleep(1_500_000) } // Le temps d'une photo.
    envoyer(.leftMouseUp, fin); exit(0)
default: break
}

envoyer(.mouseMoved, pastille)
usleep(900_000) // Le temps du réveil.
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
