import Foundation

/// Dossier des captures : où il se trouve, et comment changer sans rien perdre.
public enum Emplacement {
    public static let nom = "Captures"

    /// L'app range toujours ses images dans un dossier « Captures », pour ne pas les mélanger aux autres fichiers.
    public static func dossier(choisi: URL) -> URL {
        choisi.lastPathComponent == nom ? choisi : choisi.appending(path: nom, directoryHint: .isDirectory)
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

    private static func libre(_ fichier: String, dans dossier: URL) -> URL {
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
