import Foundation

/// Ce que l'app laisse sur le Mac, et comment le retirer sans toucher au reste.
public enum Desinstallation {
    /// Fichiers de l'app dans la bibliothèque de l'utilisateur.
    public struct Traces: Sendable {
        /// Index, mises à jour téléchargées et caches de macOS.
        public let index: [URL]
        /// Réglages et journal.
        public let reglages: [URL]
        public var toutes: [URL] { index + reglages }

        /// `Captures-signature`, qui contient le certificat de publication, n'en fait volontairement pas partie.
        /// `copies` : images préparées pour le presse-papiers.
        public init(bibliotheque: URL, identifiant: String, copies: URL = CopieJPEG.dossier) {
            index = [
                "Application Support/Captures", "Caches/\(identifiant)", "HTTPStorages/\(identifiant)",
                "Saved Application State/\(identifiant).savedState",
            ].map { bibliotheque.appending(path: $0) } + [copies]
            reglages = ["Preferences/\(identifiant).plist", "Logs/Captures.log"].map { bibliotheque.appending(path: $0) }
        }
    }

    /// Images enregistrées par l'app, reconnues à leur nom. Une image ajoutée ou renommée à la main n'en fait pas partie.
    public static func captures(dans dossier: URL) -> [URL] {
        Inventaire.images(dossier).map(\.url).filter { NomCapture.reconnait($0.lastPathComponent) }
    }

    /// Met les images à la corbeille. Renvoie le nombre de celles restées sur place.
    public static func jeter(_ images: [URL]) -> Int {
        images.filter { (try? Jetee($0)) == nil }.count
    }

    /// Retire un dossier de l'app s'il ne contient plus rien. `rmdir` refuse de supprimer un dossier qui sert encore.
    public static func retirerSiVide(_ dossier: URL) {
        let chemin = dossier.path(percentEncoded: false)
        guard (try? FileManager.default.contentsOfDirectory(atPath: chemin))?.allSatisfy({ $0 == ".DS_Store" }) == true
        else { return }
        unlink(dossier.appending(path: ".DS_Store").path(percentEncoded: false))
        rmdir(chemin)
    }

    /// Supprime ces éléments, puis vérifie qu'il n'en reste aucun.
    public static func supprimer(_ elements: [URL]) -> Bool {
        for element in elements { try? FileManager.default.removeItem(at: element) }
        return elements.allSatisfy { !FileManager.default.fileExists(atPath: $0.path(percentEncoded: false)) }
    }
}
