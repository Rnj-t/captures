import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Images présentes dans le dossier des captures.
public struct Inventaire: Equatable, Sendable {
    public var nombre = 0
    public var recentes: [URL] = []

    public init(nombre: Int = 0, recentes: [URL] = []) {
        self.nombre = nombre
        self.recentes = recentes
    }

    /// Lit le dossier. Un dossier absent ou illisible donne un inventaire vide.
    public static func lire(_ dossier: URL, recentes limite: Int = 3) -> Inventaire {
        let cles: Set<URLResourceKey> = [.creationDateKey, .isRegularFileKey, .contentTypeKey]
        let fichiers = (try? FileManager.default.contentsOfDirectory(
            at: dossier, includingPropertiesForKeys: Array(cles), options: .skipsHiddenFiles
        )) ?? []
        let images = fichiers.compactMap { url -> (url: URL, date: Date)? in
            guard let infos = try? url.resourceValues(forKeys: cles),
                  infos.isRegularFile == true,
                  infos.contentType?.conforms(to: .image) == true
            else { return nil }
            return (url, infos.creationDate ?? .distantPast)
        }
        return Inventaire(
            nombre: images.count,
            recentes: images.sorted { $0.date > $1.date }.prefix(limite).map(\.url)
        )
    }
}

/// Petite image prête à afficher.
/// `CGImage` ne change pas après sa création : elle peut passer d'un fil à l'autre.
public struct Vignette: Identifiable, @unchecked Sendable {
    public let id: URL
    public let image: CGImage

    /// Décode une version réduite, sans charger l'original en mémoire.
    public init?(_ url: URL, cote: Int) {
        let source = CGImageSourceCreateWithURL(
            url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary
        )
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: cote,
        ]
        guard let source,
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { return nil }
        id = url
        self.image = image
    }

    /// Taille d'une image en pixels, lue sans la décoder.
    public static func pixels(_ url: URL) -> CGSize? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let infos = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let largeur = infos[kCGImagePropertyPixelWidth] as? Int,
              let hauteur = infos[kCGImagePropertyPixelHeight] as? Int
        else { return nil }
        return CGSize(width: largeur, height: hauteur)
    }
}
