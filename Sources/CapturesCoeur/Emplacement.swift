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
        var restees = 0
        for image in Inventaire.images(ancien) {
            do {
                try FileManager.default.moveItem(at: image.url, to: libre(image.url.lastPathComponent, dans: nouveau))
            } catch { restees += 1 }
        }
        return restees
    }

    /// Adresse encore libre pour ce fichier : « Photo 2.png » si « Photo.png » existe.
    static func libre(_ fichier: String, dans dossier: URL) -> URL {
        let souhaite = dossier.appending(path: fichier)
        var url = souhaite, rang = 2
        while FileManager.default.fileExists(atPath: url.path(percentEncoded: false)) {
            url = dossier.appending(path: "\(souhaite.deletingPathExtension().lastPathComponent) \(rang)")
                .appendingPathExtension(souhaite.pathExtension)
            rang += 1
        }
        return url
    }
}
