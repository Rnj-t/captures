import AppKit
import CapturesCoeur
import UniformTypeIdentifiers

/// Copie des captures vers les autres apps.
@MainActor
enum PressePapiers {
    /// Une capture est copiée comme image ; plusieurs, comme fichiers. Une photo HEIC l'est toujours en JPEG.
    static func copier(_ urls: [URL]) async throws {
        let general = NSPasteboard.general
        if urls.count == 1 {
            let (donnees, type) = try await lire(urls[0])
            general.clearContents()
            guard general.setData(donnees, forType: type) else { throw CocoaError(.fileReadUnknown) }
        } else {
            let fichiers = try await preparer(urls)
            general.clearContents()
            guard general.writeObjects(fichiers.map { $0 as NSURL }) else { throw CocoaError(.fileReadUnknown) }
        }
    }

    static func copier(texte: String) -> Bool {
        NSPasteboard.general.clearContents()
        return NSPasteboard.general.setString(texte, forType: .string)
    }

    @concurrent
    private nonisolated static func lire(_ url: URL) async throws -> (donnees: Data, type: NSPasteboard.PasteboardType) {
        let jpeg = NSPasteboard.PasteboardType(UTType.jpeg.identifier)
        if CopieJPEG.concerne(url) { return (try CopieJPEG.donnees(url), jpeg) }
        switch url.pathExtension.lowercased() {
        case "png": return (try Data(contentsOf: url), .png)
        case "jpg", "jpeg": return (try Data(contentsOf: url), jpeg)
        default: break
        }
        // Les autres formats passent en TIFF, que toutes les apps savent coller.
        guard let image = NSImage(contentsOf: url)?.tiffRepresentation else { throw CocoaError(.fileReadCorruptFile) }
        return (image, .tiff)
    }

    @concurrent
    private nonisolated static func preparer(_ urls: [URL]) async throws -> [URL] { try CopieJPEG.fichiers(urls) }
}

/// Le journal ne reçoit que le code de l'erreur : son texte peut contenir le nom du fichier.
func journaliser(_ action: String, _ erreur: any Error) {
    let detail = erreur as NSError
    Journal.ecrire("\(action) : \(detail.domain) \(detail.code)")
}
