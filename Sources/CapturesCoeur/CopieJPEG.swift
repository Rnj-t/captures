import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Copie JPEG d'une photo HEIC, pour les apps qui n'acceptent pas ce format. L'original n'est pas touché.
public enum CopieJPEG {
    /// Fichiers préparés pour le presse-papiers, remplacés à la copie suivante.
    public static let dossier = FileManager.default.temporaryDirectory
        .appending(path: "Captures-copie", directoryHint: .isDirectory)

    public static func concerne(_ url: URL) -> Bool { ["heic", "heif"].contains(url.pathExtension.lowercased()) }

    public static func donnees(_ url: URL) throws -> Data {
        let sortie = NSMutableData()
        guard let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
              let image = CGImageDestinationCreateWithData(sortie, UTType.jpeg.identifier as CFString, 1, nil)
        else { throw CocoaError(.fileReadCorruptFile) }
        CGImageDestinationAddImageFromSource(
            image, source, CGImageSourceGetPrimaryImageIndex(source),
            [kCGImageDestinationLossyCompressionQuality: 0.92] as CFDictionary
        )
        guard CGImageDestinationFinalize(image) else { throw CocoaError(.fileReadCorruptFile) }
        return sortie as Data
    }

    /// Remplace chaque photo HEIC par un fichier JPEG du même nom ; les autres fichiers restent tels quels.
    public static func fichiers(_ urls: [URL], dans dossier: URL = CopieJPEG.dossier) throws -> [URL] {
        try? FileManager.default.removeItem(at: dossier)
        guard urls.contains(where: concerne) else { return urls }
        try FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true)
        return try urls.map { url in
            guard concerne(url) else { return url }
            let nom = url.deletingPathExtension().lastPathComponent + ".jpg"
            let copie = Emplacement.libre(nom, dans: dossier)
            try donnees(url).write(to: copie)
            return copie
        }
    }
}
