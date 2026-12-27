// Simule la souris et le clavier. Capsule rangée en bas à droite : « clic » ouvre le plateau, « glisser » la déplace
// en haut à gauche, « bouton » lance la visée. « raccourci » et « echap » envoient des touches.
// « zone » trace le cadre x, y, largeur, hauteur (depuis le haut à gauche) ; « ecran » clique au centre.
// « plateau <numéro de l'app> <endroit> » vise le plateau ouvert.
// « carte <numéro de l'app> <endroit> » vise la carte d'arrivée, « annuler <numéro de l'app> » le message à côté de la capsule.
import AppKit
import Vision

let ecran = NSScreen.main!
let zone = ecran.visibleFrame
func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: ecran.frame.height - y) }
let capsule = point(zone.maxX - 91, zone.minY + 48)
// Dans la pastille au repos comme dans la capsule entière.
let pastille = point(zone.maxX - 40, zone.minY + 36)
let arrivee = point(zone.minX + 200, zone.maxY - 150)

func envoyer(_ type: CGEventType, _ lieu: CGPoint) {
    let evenement = CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: lieu, mouseButton: .left)
    evenement?.flags = [] // Sinon ⌃, simulée juste avant pour un raccourci, peut en faire un clic secondaire.
    evenement?.post(tap: .cghidEventTap)
    usleep(20_000)
}
/// Photo d'une étape, si un dossier est donné après « glisser », pour comprendre un échec.
func etape(_ nom: String) {
    let arguments = CommandLine.arguments
    guard arguments.count > 2 else { return }
    let photo = Process()
    photo.executableURL = URL(filePath: "/usr/sbin/screencapture")
    photo.arguments = ["-x", "\(arguments[2])/reglages-glisser-\(nom).png"]
    try? photo.run(); photo.waitUntilExit()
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

/// Cadres des fenêtres de l'app, depuis le haut à gauche, sans la marge de l'ombre.
func fenetres(_ app: String) -> [CGRect] {
    let toutes = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []
    return toutes.filter { $0[kCGWindowOwnerPID as String] as? Int == Int(app) }.compactMap {
        guard let c = $0[kCGWindowBounds as String] as? [String: Double] else { return nil }
        return CGRect(x: c["X"]!, y: c["Y"]!, width: c["Width"]!, height: c["Height"]!).insetBy(dx: 24, dy: 24)
    }
}

/// Couleurs d'une petite partie de l'écran, depuis le haut à gauche.
func photo(_ cadre: CGRect) -> [UInt8] {
    let fichier = NSTemporaryDirectory() + "survol.png", capture = Process()
    capture.executableURL = URL(filePath: "/usr/sbin/screencapture")
    capture.arguments = ["-x", "-R\(Int(cadre.minX)),\(Int(cadre.minY)),\(Int(cadre.width)),\(Int(cadre.height))", fichier]
    try? capture.run(); capture.waitUntilExit()
    guard let source = CGImageSourceCreateWithURL(URL(filePath: fichier) as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { print("Écran illisible"); exit(1) }
    var octets = [UInt8](repeating: 0, count: 30 * 30 * 4)
    CGContext(
        data: &octets, width: 30, height: 30, bitsPerComponent: 8, bytesPerRow: 120,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!.draw(image, in: CGRect(x: 0, y: 0, width: 30, height: 30))
    return octets
}
/// Différence moyenne entre deux photos, de 0 à 255.
func ecart(_ a: [UInt8], _ b: [UInt8]) -> Int { zip(a, b).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) } / a.count }

let options = CommandLine.arguments
switch options[1] {
case "bouton": // Sans capture, le bouton est plus près du bord.
    envoyer(.mouseMoved, pastille); usleep(900_000)
    cliquer(point(zone.maxX - (options.last == "vide" ? 114 : 200), zone.minY + 48)); exit(0)
case "quitter": // Demande à l'app de se fermer, comme « Quitter Captures ». Un simple « kill » la couperait net.
    exit(NSRunningApplication(processIdentifier: pid_t(options[2])!)?.terminate() == true ? 0 : 1)
case "survoler-plus": // S'arrête sur le bouton +, le temps que ses options s'ouvrent. « hautGauche » : capsule dans ce coin.
    let oppose = options.last == "hautGauche"
    let plus = oppose ? point(zone.minX + 200, zone.maxY - 48) : point(zone.maxX - 200, zone.minY + 48)
    envoyer(.mouseMoved, oppose ? point(zone.minX + 40, zone.maxY - 36) : pastille); usleep(900_000)
    envoyer(.mouseMoved, plus); usleep(100_000)
    envoyer(.mouseMoved, CGPoint(x: plus.x + 1, y: plus.y)); usleep(900_000); exit(0)
case "nom-ecran": print(ecran.localizedName); exit(0)
case "approcher": envoyer(.mouseMoved, pastille); exit(0)
case "eloigner": envoyer(.mouseMoved, CGPoint(x: ecran.frame.midX, y: ecran.frame.midY)); exit(0)
case "taille": // Taille du verre de l'app dont on donne le numéro, sans la marge de l'ombre.
    for cadre in fenetres(options[2]) { print("\(Int(cadre.width))x\(Int(cadre.height))") }
    exit(0)
case "carte":
    guard let carte = fenetres(options[2]).first(where: { $0.width == 276 }) else { print("Pas de carte"); exit(1) }
    let bas = carte.maxY - 30, milieu = CGPoint(x: carte.midX, y: carte.minY + 110)
    switch options[3] {
    case "croix": cliquer(CGPoint(x: carte.minX + 30, y: carte.minY + 30))
    case "epingler": cliquer(CGPoint(x: carte.maxX - 118, y: bas))
    case "supprimer": cliquer(CGPoint(x: carte.maxX - 74, y: bas))
    case "copier": cliquer(CGPoint(x: carte.maxX - 30, y: bas))
    case "survoler": envoyer(.mouseMoved, milieu)
    case "ouvrir": cliquer(milieu)
    case "glisser":
        let fin = CGPoint(x: ecran.frame.midX - 100, y: ecran.frame.midY)
        tracer(de: milieu, a: fin)
        usleep(500_000)
        envoyer(.leftMouseUp, fin)
    default: print("Endroit inconnu"); exit(1)
    }
    exit(0)
case "plateau":
    // Première vignette, au format 4:3 : 173 × 130, à 14 points du bord et 143 du haut.
    guard let plateau = fenetres(options[2]).first(where: { $0.width == 384 }) else { print("Pas de plateau"); exit(1) }
    let vignette = CGRect(x: plateau.minX + 14, y: plateau.minY + 143, width: 173, height: 130)
    let barre = plateau.maxY - 42
    func survoler() { envoyer(.mouseMoved, CGPoint(x: vignette.midX, y: vignette.midY)); usleep(400_000) }
    switch options[3] {
    case "survoler": survoler()
    case "survol-stable": // Le bouton « Copier » reste affiché tant que le pointeur est sur la vignette, et part avec lui.
        let coin = CGRect(x: vignette.maxX - 37, y: vignette.minY + 7, width: 30, height: 30)
        let dehors = CGPoint(x: vignette.midX, y: vignette.minY - 18)
        func sortir() { envoyer(.mouseMoved, dehors); usleep(500_000) }
        sortir(); let sans = photo(coin)
        survoler(); usleep(400_000); let avec = photo(coin)
        guard ecart(sans, avec) > 8 else { print("Bouton absent au survol (écart \(ecart(sans, avec)))"); exit(1) }
        var absences = 0, restes = 0, mesures = 0
        for passage in 0..<8 {
            sortir()
            if ecart(photo(coin), avec) < ecart(photo(coin), sans) { restes += 1 }
            // Entre par un endroit différent à chaque fois, avance un peu, puis s'arrête.
            let x = vignette.minX + 30 + CGFloat(passage) * 12
            for pas in 0..<6 { envoyer(.mouseMoved, CGPoint(x: x + CGFloat(pas), y: vignette.minY + 3 + CGFloat(pas) * 8)) }
            usleep(350_000)
            for _ in 0..<6 {
                let vue = photo(coin)
                mesures += 1
                if ecart(vue, avec) > ecart(vue, sans) { absences += 1 }
            }
        }
        print("Survol : bouton absent \(absences) fois sur \(mesures), resté affiché \(restes) fois sur 8")
        exit(absences + restes == 0 ? 0 : 1)
    case "champ": cliquer(CGPoint(x: plateau.minX + 150, y: plateau.minY + 36))
    case "ouvrir": survoler(); cliquer(CGPoint(x: vignette.midX, y: vignette.midY))
    case "double":
        survoler()
        for clics in 1...2 {
            for type in [CGEventType.leftMouseDown, .leftMouseUp] {
                let evenement = CGEvent(
                    mouseEventSource: nil, mouseType: type,
                    mouseCursorPosition: CGPoint(x: vignette.midX, y: vignette.midY), mouseButton: .left
                )
                evenement?.setIntegerValueField(.mouseEventClickState, value: Int64(clics))
                evenement?.post(tap: .cghidEventTap)
                usleep(20_000)
            }
            usleep(200_000)
        }
    case "copier": survoler(); cliquer(CGPoint(x: vignette.maxX - 22, y: vignette.minY + 22))
    case "cocher": survoler(); cliquer(CGPoint(x: vignette.minX + 22, y: vignette.maxY - 22))
    case "voisine": // Pendant une sélection, un clic sur l'image la coche.
        cliquer(CGPoint(x: vignette.maxX + 96, y: vignette.midY))
    case "epingler": cliquer(CGPoint(x: plateau.maxX - 174, y: barre))
    case "supprimer": cliquer(CGPoint(x: plateau.maxX - 128, y: barre))
    case "copier-selection": cliquer(CGPoint(x: plateau.maxX - 60, y: barre))
    case "glisser", "glisser-echap": // Vers le point x, y, depuis le haut à gauche de l'écran.
        let fin = CGPoint(x: Double(options[4])!, y: Double(options[5])!)
        tracer(de: CGPoint(x: vignette.midX, y: vignette.midY), a: fin)
        usleep(800_000)
        if options[3] == "glisser-echap" { taper(53); usleep(500_000) }
        envoyer(.leftMouseDragged, CGPoint(x: fin.x + 2, y: fin.y)); usleep(300_000)
        envoyer(.leftMouseUp, fin)
    case "defiler":
        survoler()
        for _ in 1...Int(options[4])! {
            CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: -60, wheel2: 0, wheel3: 0)?.post(tap: .cghidEventTap)
            usleep(16_000)
        }
    default: print("Endroit inconnu"); exit(1)
    }
    exit(0)
case "tirer": // Glisse d'un point à un autre, depuis le haut à gauche, avec les pauses qu'attend le Finder.
    let n = options[2...5].map { Double($0)! }
    let depart = CGPoint(x: n[0], y: n[1]), fin = CGPoint(x: n[2], y: n[3])
    envoyer(.mouseMoved, depart); usleep(300_000)
    envoyer(.leftMouseDown, depart); usleep(300_000)
    for pas in 1...30 {
        let t = CGFloat(pas) / 30
        envoyer(.leftMouseDragged, CGPoint(x: depart.x + (fin.x - depart.x) * t, y: depart.y + (fin.y - depart.y) * t))
    }
    usleep(900_000)
    envoyer(.leftMouseUp, fin); exit(0)
case "texte": // Lit l'écran, puis clique sur le texte donné. Usage : texte <photo> <texte>
    let photo = Process()
    photo.executableURL = URL(filePath: "/usr/sbin/screencapture")
    photo.arguments = ["-x", options[2]]
    try? photo.run(); photo.waitUntilExit()
    let demande = VNRecognizeTextRequest()
    demande.recognitionLanguages = ["fr-FR"]
    try? VNImageRequestHandler(url: URL(filePath: options[2])).perform([demande])
    let textes = (demande.results ?? []).compactMap { lu in lu.topCandidates(1).first.map { ($0.string, lu.boundingBox) } }
    guard let (_, cadre) = textes.last(where: { $0.0 == options[3] }) else {
        print("« \(options[3]) » absent de l'écran : \(textes.map(\.0))"); exit(1)
    }
    cliquer(CGPoint(x: cadre.midX * ecran.frame.width, y: (1 - cadre.midY) * ecran.frame.height)); exit(0)
case "menu": // Clic droit sur la capsule, photo du menu, puis clic sur sa première ligne.
    envoyer(.mouseMoved, pastille); usleep(900_000)
    for type in [CGEventType.rightMouseDown, .rightMouseUp] {
        CGEvent(mouseEventSource: nil, mouseType: type, mouseCursorPosition: pastille, mouseButton: .right)?.post(tap: .cghidEventTap)
        usleep(50_000)
    }
    usleep(900_000)
    let toutes = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []
    guard let menu = toutes.first(where: {
        $0[kCGWindowOwnerPID as String] as? Int == Int(options[2]) && $0[kCGWindowLayer as String] as? Int == 101
    }), let c = menu[kCGWindowBounds as String] as? [String: Double] else { print("Pas de menu"); exit(1) }
    let photo = Process()
    photo.executableURL = URL(filePath: "/usr/sbin/screencapture")
    photo.arguments = ["-x", options[3]]
    try? photo.run(); photo.waitUntilExit()
    cliquer(CGPoint(x: c["X"]! + 50, y: c["Y"]! + 18)); exit(0)
case "fenetre": // Numéro de la grande fenêtre de l'app donnée, pour la photographier avec « screencapture -l ».
    let toutes = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []
    guard let numero = toutes.first(where: {
        $0[kCGWindowOwnerPID as String] as? Int == Int(options[2]) && $0[kCGWindowLayer as String] as? Int == 0
    })?[kCGWindowNumber as String] as? Int else { print("Pas de fenêtre"); exit(1) }
    print(numero); exit(0)
case "nommer": // Clique sur l'élément dont le nom commence par ce texte, comme le ferait VoiceOver. Avec « = » devant : le nom exact.
    func lire(_ element: AXUIElement, _ attribut: String) -> CFTypeRef? {
        var valeur: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, attribut as CFString, &valeur) == .success ? valeur : nil
    }
    var noms: [String] = [], zoneDefilante: AXUIElement?
    func chercher(_ element: AXUIElement, dans defilante: AXUIElement? = nil) -> AXUIElement? {
        let role = lire(element, kAXRoleAttribute) as? String ?? ""
        var textes = [kAXDescriptionAttribute, kAXTitleAttribute, "AXAttributedDescription"].compactMap { lire(element, $0) as? String }
        // Dans un formulaire, le nom peut être un texte voisin, relié à la case.
        if let titre = lire(element, kAXTitleUIElementAttribute) {
            textes += [kAXValueAttribute, kAXDescriptionAttribute].compactMap { lire(titre as! AXUIElement, $0) as? String }
        }
        if [kAXButtonRole, kAXCheckBoxRole, kAXRadioButtonRole, "AXSwitch", "AXLink"].contains(role) {
            noms.append("\(role) \(textes)")
            let exact = options[3].hasPrefix("="), voulu = String(options[3].dropFirst(exact ? 1 : 0))
            if textes.contains(where: { exact ? $0 == voulu : $0.hasPrefix(voulu) }) { zoneDefilante = defilante; return element }
        }
        for enfant in lire(element, kAXChildrenAttribute) as? [AXUIElement] ?? [] {
            if let trouve = chercher(enfant, dans: role == kAXScrollAreaRole ? element : defilante) { return trouve }
        }
        return nil
    }
    let app = AXUIElementCreateApplication(pid_t(options[2])!)
    guard let element = chercher(app), let position = lire(element, kAXPositionAttribute), let mesure = lire(element, kAXSizeAttribute) else {
        var fenetres: CFTypeRef?
        let code = AXUIElementCopyAttributeValue(app, kAXWindowsAttribute as CFString, &fenetres).rawValue
        print("« \(options[3]) » absent. Présents : \(noms). Accessibilité : code \(code), \((fenetres as? [AXUIElement])?.count ?? -1) fenêtres"); exit(1)
    }
    func cadre(_ position: CFTypeRef, _ mesure: CFTypeRef) -> CGRect {
        var origine = CGPoint.zero, taille = CGSize.zero
        AXValueGetValue(position as! AXValue, .cgPoint, &origine)
        AXValueGetValue(mesure as! AXValue, .cgSize, &taille)
        return CGRect(origin: origine, size: taille)
    }
    var cible = cadre(position, mesure)
    // Hors de la partie visible d'une zone qui défile : la molette l'amène, comme le ferait une personne.
    if let zoneDefilante, let p = lire(zoneDefilante, kAXPositionAttribute), let t = lire(zoneDefilante, kAXSizeAttribute) {
        let visible = cadre(p, t)
        for _ in 0..<20 where cible.midY < visible.minY + 8 || cible.midY > visible.maxY - 8 {
            envoyer(.mouseMoved, CGPoint(x: visible.midX, y: visible.midY)); usleep(50_000)
            let pas: Int32 = cible.midY > visible.midY ? -40 : 40
            CGEvent(scrollWheelEvent2Source: nil, units: .pixel, wheelCount: 1, wheel1: pas, wheel2: 0, wheel3: 0)?.post(tap: .cghidEventTap)
            usleep(200_000)
            if let position = lire(element, kAXPositionAttribute), let mesure = lire(element, kAXSizeAttribute) { cible = cadre(position, mesure) }
        }
    }
    cliquer(CGPoint(x: cible.midX, y: cible.midY)); exit(0)
case "k": // ⌘K, refusé, ou ⌃⌥K.
    taper(40, options.last == "seul" ? .maskCommand : [.maskControl, .maskAlternate]); exit(0)
case "fermer": taper(13, .maskCommand); exit(0)
case "annuler":
    guard let message = fenetres(options[2]).first(where: { $0.height == 56 && $0.width != 208 && $0.width != 122 }) else {
        print("Pas de message"); exit(1)
    }
    cliquer(CGPoint(x: message.maxX - 45, y: message.midY)); exit(0)
case "raccourci": taper(19, [.maskCommand, .maskShift]); exit(0)
case "etat": // Champs et boutons visibles de l'app, pour comprendre un échec.
    func lire(_ element: AXUIElement, _ attribut: String) -> CFTypeRef? {
        var valeur: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, attribut as CFString, &valeur) == .success ? valeur : nil
    }
    func decrire(_ element: AXUIElement) {
        let role = lire(element, kAXRoleAttribute) as? String ?? ""
        if [kAXTextFieldRole, kAXButtonRole, kAXStaticTextRole, kAXWindowRole, kAXImageRole, "AXHeading"].contains(role) {
            let textes = [kAXDescriptionAttribute, kAXTitleAttribute, kAXValueAttribute].compactMap { lire(element, $0) as? String }
            print("  \(role) \(textes) clavier=\(lire(element, kAXFocusedAttribute) as? Bool ?? false)")
        }
        for enfant in lire(element, kAXChildrenAttribute) as? [AXUIElement] ?? [] { decrire(enfant) }
    }
    decrire(AXUIElementCreateApplication(pid_t(options[2])!)); exit(0)
case "echap": taper(53); exit(0)
case "coller": taper(9, .maskCommand); exit(0)
case "ecrire":
    for lettre in options[2] {
        for appui in [true, false] {
            let evenement = CGEvent(keyboardEventSource: nil, virtualKey: 0, keyDown: appui)
            let unites = Array(String(lettre).utf16)
            evenement?.keyboardSetUnicodeString(stringLength: unites.count, unicodeString: unites)
            evenement?.post(tap: .cghidEventTap)
            usleep(20_000)
        }
    }
    exit(0)
case "gauche": taper(123); exit(0)
case "droite": taper(124); exit(0)
case "apercu": // Réussit si l'aperçu, qui couvre l'écran, est ouvert.
    exit(fenetres(options[2]).contains { $0.width == ecran.frame.width - 48 } ? 0 : 1)
case "voile": cliquer(CGPoint(x: 30, y: ecran.frame.midY)); exit(0)
case "ecran": cliquer(CGPoint(x: ecran.frame.midX, y: ecran.frame.midY)); exit(0)
case "cliquer": cliquer(CGPoint(x: Double(options[2])!, y: Double(options[3])!)); exit(0)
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
etape("reveillee")
envoyer(.mouseMoved, capsule)
envoyer(.leftMouseDown, capsule)
if options[1] == "glisser" {
    for pas in 1...30 {
        let t = CGFloat(pas) / 30
        envoyer(.leftMouseDragged, CGPoint(
            x: capsule.x + (arrivee.x - capsule.x) * t, y: capsule.y + (arrivee.y - capsule.y) * t
        ))
    }
    etape("tenue")
    envoyer(.leftMouseUp, arrivee)
} else {
    envoyer(.leftMouseUp, capsule)
}
