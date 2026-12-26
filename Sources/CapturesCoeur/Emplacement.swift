import Foundation

/// Dossier des captures : où il se trouve, et comment changer sans rien perdre.
public enum Emplacement {
    public static let nom = "Captures"

    /// L'app range toujours ses images dans un dossier « Captures », pour ne pas les mélanger aux autres fichiers.
    public static func dossier(choisi: URL) -> URL {
        choisi.lastPathComponent == nom ? choisi : choisi.appending(path: nom, directoryHint: .isDirectory)
    }

    /// Disque externe ou réseau qui porte ce dossier. Nul pour le disque du Mac.
    public static func volume(de dossier: URL) -> URL? {
        let parties = dossier.standardizedFileURL.pathComponents
        guard parties.count > 2, parties[1] == "Volumes" else { return nil }
        return URL(filePath: "/Volumes/\(parties[2])", directoryHint: .isDirectory)
    }

    /// Faux quand le disque du dossier est débranché. Un simple dossier resté dans /Volumes ne compte pas.
    public static func estBranche(_ dossier: URL) -> Bool {
        guard let volume = volume(de: dossier) else { return true }
        return (try? volume.resolvingSymlinksInPath().resourceValues(forKeys: [.isVolumeKey]))?.isVolume == true
    }

    /// Vrai si iCloud synchronise l'endroit. Le dossier des captures peut ne pas encore exister.
    public static func dansICloud(_ dossier: URL) -> Bool {
        [dossier, dossier.deletingLastPathComponent()].contains { FileManager.default.isUbiquitousItem(at: $0) }
    }

    /// Les captures y attendent un disque débranché. À part de « Captures » : celles qu'on y a laissées
    /// exprès ne doivent pas partir sur le disque.
    public static func attente(dans images: URL) -> URL {
        images.appending(path: "Captures en attente", directoryHint: .isDirectory)
    }

    /// Envoie les captures en attente dans leur dossier, puis retire le dossier d'attente s'il est vide.
    public static func rejoindre(_ dossier: URL, depuis attente: URL) -> Int {
        guard !Inventaire.images(attente).isEmpty else { return 0 }
        do {
            try FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
        } catch { return Inventaire.images(attente).count }
        let restees = deplacer(de: attente, vers: dossier)
        // rmdir refuse de supprimer un dossier qui contient encore quelque chose.
        if restees == 0 {
            unlink(attente.appending(path: ".DS_Store").path(percentEncoded: false))
            rmdir(attente.path(percentEncoded: false))
        }
        return restees
    }

    /// Déplace les images, sans jamais en remplacer une. Renvoie le nombre d'images restées sur place.
    public static func deplacer(de ancien: URL, vers nouveau: URL) -> Int {
        retirerCopiesInterrompues(nouveau)
        var restees = 0
        for image in Inventaire.images(ancien) {
            do { try transferer(image.url, vers: nouveau, reprise: true) } catch { restees += 1 }
        }
        return restees
    }

    /// Enregistre dans le dossier choisi, ou dans celui d'attente si son disque vient de partir.
    public static func enregistrer(dans dossier: URL, attente: URL, _ ecrire: (URL) throws -> URL) throws -> URL {
        do { return try ecrire(dossier) } catch {
            guard !estBranche(dossier) else { throw error }
            return try ecrire(attente)
        }
    }

    // MARK: D'un disque à l'autre

    /// Copies en cours : cachées, donc jamais comptées ni affichées.
    static let prefixe = ".captures-copie-"

    /// Déplace une image, sans jamais en remplacer une. `reprise` : une copie identique déjà arrivée,
    /// laissée par un déplacement interrompu, n'est pas refaite.
    @discardableResult
    static func transferer(_ image: URL, vers dossier: URL, nom: String? = nil, reprise: Bool = false) throws -> URL {
        let nom = nom ?? image.lastPathComponent
        guard disque(image) != disque(dossier) else {
            let arrivee = libre(nom, dans: dossier)
            try FileManager.default.moveItem(at: image, to: arrivee)
            return arrivee
        }
        return try copierPuisRetirer(image, vers: dossier, nom: nom, reprise: reprise)
    }

    /// L'original n'est supprimé qu'une fois sa copie complète, à sa place et écrite sur le disque.
    @discardableResult
    static func copierPuisRetirer(_ image: URL, vers dossier: URL, nom: String, reprise: Bool) throws -> URL {
        let fichiers = FileManager.default
        if reprise, let deja = identique(a: image, nom: nom, dans: dossier) {
            try ecrireSurLeDisque(deja)
            try fichiers.removeItem(at: image)
            return deja
        }
        let provisoire = dossier.appending(path: prefixe + nom)
        try? fichiers.removeItem(at: provisoire)
        var copie = provisoire
        do {
            try fichiers.copyItem(at: image, to: provisoire)
            // Une image verrouillée donne une copie verrouillée, impossible à renommer.
            chflags(provisoire.path(percentEncoded: false), 0)
            let arrivee = libre(nom, dans: dossier)
            try fichiers.moveItem(at: provisoire, to: arrivee)
            copie = arrivee
            try ecrireSurLeDisque(arrivee)
            try fichiers.removeItem(at: image)
        } catch {
            // L'original est toujours là : sa copie ferait un doublon.
            if fichiers.fileExists(atPath: image.path(percentEncoded: false)) { try? fichiers.removeItem(at: copie) }
            throw error
        }
        return copie
    }

    /// Sans cet ordre, un disque débranché juste après la copie pourrait la perdre.
    private static func ecrireSurLeDisque(_ url: URL) throws {
        let descripteur = open(url.path(percentEncoded: false), O_RDONLY)
        guard descripteur >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        defer { close(descripteur) }
        // Les disques réseau ne connaissent pas toujours le premier.
        guard fcntl(descripteur, F_FULLFSYNC) != 0, fsync(descripteur) != 0 else { return }
        throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
    }

    private static func disque(_ url: URL) -> dev_t? {
        var infos = stat()
        return stat(url.path(percentEncoded: false), &infos) == 0 ? infos.st_dev : nil
    }

    private static func identique(a image: URL, nom: String, dans dossier: URL) -> URL? {
        let fichiers = FileManager.default, chemin = image.path(percentEncoded: false)
        var rang = 1
        while true {
            let url = place(nom, rang, dans: dossier), autre = url.path(percentEncoded: false)
            guard fichiers.fileExists(atPath: autre) else { return nil }
            if fichiers.contentsEqual(atPath: chemin, andPath: autre) { return url }
            rang += 1
        }
    }

    private static func retirerCopiesInterrompues(_ dossier: URL) {
        let presents = (try? FileManager.default.contentsOfDirectory(at: dossier, includingPropertiesForKeys: nil)) ?? []
        for url in presents where url.lastPathComponent.hasPrefix(prefixe) { try? FileManager.default.removeItem(at: url) }
    }

    /// Adresse encore libre pour ce fichier : « Photo 2.png » si « Photo.png » existe.
    static func libre(_ fichier: String, dans dossier: URL) -> URL {
        var rang = 1
        while FileManager.default.fileExists(atPath: place(fichier, rang, dans: dossier).path(percentEncoded: false)) { rang += 1 }
        return place(fichier, rang, dans: dossier)
    }

    private static func place(_ fichier: String, _ rang: Int, dans dossier: URL) -> URL {
        let souhaite = dossier.appending(path: fichier)
        guard rang > 1 else { return souhaite }
        return dossier.appending(path: "\(souhaite.deletingPathExtension().lastPathComponent) \(rang)")
            .appendingPathExtension(souhaite.pathExtension)
    }
}
