import Foundation

/// Images reçues par AirDrop, reconnues à la marque que macOS pose sur chaque fichier reçu.
public enum AirDrop {
    /// Image reçue, encore dans Téléchargements.
    public struct Candidate: Equatable, Sendable {
        public let url: URL
        /// Heure de réception. Les images d'un même envoi portent la même, à la seconde près.
        public let heure: Date
        let taille: Int
        let modifiee: Date
        /// Faux tant que l'image ne peut pas être lue.
        public let lisible: Bool
    }

    /// Image rangée, qu'on peut remettre là où elle était.
    public struct Recue: Equatable, Sendable {
        public let origine: URL
        public let url: URL
        public let heure: Date

        public func rendre() throws {
            let dossier = origine.deletingLastPathComponent()
            try FileManager.default.moveItem(at: url, to: Emplacement.libre(origine.lastPathComponent, dans: dossier))
        }
    }

    /// Images reçues depuis cette date et jamais rangées. Lève une erreur si macOS refuse l'accès au dossier.
    public static func candidates(dans dossier: URL, depuis: Date) throws -> [Candidate] {
        let cles: Set<URLResourceKey> = [.fileSizeKey, .contentModificationDateKey, .isRegularFileKey, .contentTypeKey]
        let fichiers = try FileManager.default.contentsOfDirectory(
            at: dossier, includingPropertiesForKeys: Array(cles), options: .skipsHiddenFiles
        )
        return fichiers.compactMap { fichier in
            // Une adresse neuve : l'ancienne garde en mémoire la taille déjà lue.
            let url = URL(filePath: fichier.path(percentEncoded: false))
            guard let heure = reception(url), heure >= depuis, Marque.lire(marque, sur: url) == nil,
                  let infos = try? url.resourceValues(forKeys: cles), infos.isRegularFile == true,
                  infos.contentType?.conforms(to: .image) == true
            else { return nil }
            return Candidate(
                url: url, heure: heure, taille: infos.fileSize ?? 0, modifiee: infos.contentModificationDate ?? .distantPast,
                lisible: Vignette.pixels(url) != nil
            )
        }.sorted { ($0.heure, $0.url.lastPathComponent) < ($1.heure, $1.url.lastPathComponent) }
    }

    /// Déplace les images dans le dossier des captures, sans jamais en remplacer une.
    public static func ranger(_ images: [Candidate], dans dossier: URL) -> [Recue] {
        do {
            try FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
        } catch { return [] }
        return images.compactMap { image in
            // Posée avant le déplacement : le plateau lit la date dès l'arrivée de l'image.
            Marque.ecrire(marque, String(Int(image.heure.timeIntervalSince1970)), sur: image.url)
            let arrivee = Emplacement.libre(image.url.lastPathComponent, dans: dossier)
            do {
                try FileManager.default.moveItem(at: image.url, to: arrivee)
                return Recue(origine: image.url, url: arrivee, heure: image.heure)
            } catch {
                Marque.retirer(marque, de: image.url)
                return nil
            }
        }
    }

    // MARK: Marques

    /// Posée sur chaque image rangée, avec l'heure de réception. Une image remise dans Téléchargements n'est pas reprise.
    static let marque = "io.github.rnj-t.captures.recue"

    /// Heure de réception d'une image rangée : une photo garde sinon la date de sa prise de vue.
    static func rangee(_ url: URL) -> Date? {
        Marque.lire(marque, sur: url).flatMap(Double.init).map(Date.init(timeIntervalSince1970:))
    }

    static func reception(_ url: URL) -> Date? {
        Marque.lire("com.apple.quarantine", sur: url).flatMap(reception(marque:))
    }

    /// La marque de macOS a la forme « 0081;6b2f83cb;sharingd;… » : drapeaux, heure en hexadécimal, puis app d'origine.
    static func reception(marque: String) -> Date? {
        let parties = marque.split(separator: ";", omittingEmptySubsequences: false)
        guard parties.count >= 3, parties[2] == "sharingd", let heure = UInt32(parties[1], radix: 16) else { return nil }
        return Date(timeIntervalSince1970: Double(heure))
    }
}

/// Attribut étendu contenant un court texte.
enum Marque {
    static func lire(_ nom: String, sur url: URL) -> String? {
        var octets = [UInt8](repeating: 0, count: 512)
        let taille = getxattr(url.path(percentEncoded: false), nom, &octets, octets.count, 0, 0)
        return taille >= 0 ? String(decoding: octets.prefix(taille), as: UTF8.self) : nil
    }

    static func ecrire(_ nom: String, _ texte: String, sur url: URL) {
        let octets = Array(texte.utf8)
        setxattr(url.path(percentEncoded: false), nom, octets, octets.count, 0, 0)
    }

    static func retirer(_ nom: String, de url: URL) { removexattr(url.path(percentEncoded: false), nom, 0) }
}
