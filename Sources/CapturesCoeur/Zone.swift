import CoreGraphics
import Foundation

/// Zone tracée à l'écran, en points, dans le repère d'AppKit (origine en bas à gauche).
public enum Zone {
    /// Rectangle entre deux points, limité à l'écran.
    /// `nil` pour un simple clic ou un cadre minuscule : on capture alors l'écran entier.
    public static func tracee(de depart: CGPoint, a arrivee: CGPoint, dans ecran: CGRect) -> CGRect? {
        let cadre = CGRect(
            x: min(depart.x, arrivee.x), y: min(depart.y, arrivee.y),
            width: abs(arrivee.x - depart.x), height: abs(arrivee.y - depart.y)
        ).intersection(ecran)
        guard !cadre.isNull, cadre.width >= 1, cadre.height >= 1, cadre.width + cadre.height > 6 else { return nil }
        return cadre
    }

    /// La même zone dans le repère de l'écran capturé (origine en haut à gauche),
    /// calée sur ses pixels pour ne pas rendre une image floue.
    public static func locale(_ zone: CGRect, dans ecran: CGRect, echelle: CGFloat) -> CGRect {
        func caler(_ valeur: CGFloat) -> CGFloat { (valeur * echelle).rounded() / echelle }
        let gauche = caler(zone.minX - ecran.minX), droite = caler(zone.maxX - ecran.minX)
        let haut = caler(ecran.maxY - zone.maxY), bas = caler(ecran.maxY - zone.minY)
        return CGRect(x: gauche, y: haut, width: droite - gauche, height: bas - haut)
    }
}

/// Nom des fichiers enregistrés, comme « Capture 2026-12-25 à 20.15.03.png ».
public enum NomCapture {
    /// Vrai pour un nom donné par l'app, y compris avec le numéro ajouté quand le nom était déjà pris.
    public static func reconnait(_ fichier: String) -> Bool {
        // Certains disques décomposent le « à ».
        fichier.precomposedStringWithCanonicalMapping.range(
            of: #"^Capture \d{4}-\d{2}-\d{2} à \d{2}\.\d{2}\.\d{2}( \(\d+\))?( \d+)?\.png$"#, options: .regularExpression
        ) != nil
    }

    public static func libre(
        dans dossier: URL, date: Date = .now, fuseau: TimeZone = .current,
        existe: (URL) -> Bool = { FileManager.default.fileExists(atPath: $0.path(percentEncoded: false)) }
    ) -> URL {
        var calendrier = Calendar(identifier: .gregorian)
        calendrier.timeZone = fuseau
        let d = calendrier.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        let base = String(
            format: "Capture %04d-%02d-%02d à %02d.%02d.%02d",
            d.year ?? 0, d.month ?? 0, d.day ?? 0, d.hour ?? 0, d.minute ?? 0, d.second ?? 0
        )
        var url = dossier.appending(path: base + ".png", directoryHint: .notDirectory)
        var rang = 2
        while existe(url) {
            url = dossier.appending(path: "\(base) (\(rang)).png", directoryHint: .notDirectory)
            rang += 1
        }
        return url
    }
}
