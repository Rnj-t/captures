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
        let images = images(dossier)
        return Inventaire(nombre: images.count, recentes: images.prefix(limite).map(\.url))
    }

    /// Images du dossier, de la plus récente à la plus ancienne.
    static func images(_ dossier: URL) -> [(url: URL, date: Date, modifiee: Date)] {
        let cles: Set<URLResourceKey> = [.creationDateKey, .contentModificationDateKey, .isRegularFileKey, .contentTypeKey]
        let fichiers = (try? FileManager.default.contentsOfDirectory(
            at: dossier, includingPropertiesForKeys: Array(cles), options: .skipsHiddenFiles
        )) ?? []
        return fichiers.compactMap { url -> (url: URL, date: Date, modifiee: Date)? in
            guard let infos = try? url.resourceValues(forKeys: cles),
                  infos.isRegularFile == true,
                  infos.contentType?.conforms(to: .image) == true
            else { return nil }
            // Une photo reçue par AirDrop se range à sa date d'arrivée, et non à celle de la prise de vue.
            let date = AirDrop.rangee(url) ?? infos.creationDate ?? .distantPast
            return (url, date, infos.contentModificationDate ?? date)
        }.sorted { $0.date > $1.date }
    }
}

/// Petite image prête à afficher.
/// `CGImage` ne change pas après sa création : elle peut passer d'un fil à l'autre.
public struct Vignette: Identifiable, @unchecked Sendable {
    public let id: URL
    public let image: CGImage

    public init(id: URL, image: CGImage) {
        self.id = id
        self.image = image
    }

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
        // Une photo peut être enregistrée couchée, avec l'ordre de la redresser.
        let couchee = (infos[kCGImagePropertyOrientation] as? Int ?? 1) >= 5
        return couchee ? CGSize(width: hauteur, height: largeur) : CGSize(width: largeur, height: hauteur)
    }

    /// Plus grand côté de la vignette à décoder pour remplir `cadre` sur un écran Retina,
    /// sans jamais dépasser l'image.
    public static func cote(pixels: CGSize, remplir cadre: CGSize) -> Int {
        guard pixels.width > 0, pixels.height > 0 else { return 1 }
        let echelle = 2 * max(cadre.width / pixels.width, cadre.height / pixels.height)
        return Int((max(pixels.width, pixels.height) * min(1, echelle)).rounded(.up))
    }
}
