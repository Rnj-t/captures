import AppKit

/// Copie des captures vers les autres apps.
@MainActor
enum PressePapiers {
    /// Une capture est copiée comme image ; plusieurs, comme fichiers.
    static func copier(_ urls: [URL]) async throws {
        let general = NSPasteboard.general
        if urls.count == 1 {
            let (donnees, png) = try await lire(urls[0])
            general.clearContents()
            guard general.setData(donnees, forType: png ? .png : .tiff) else { throw CocoaError(.fileReadUnknown) }
        } else {
            general.clearContents()
            guard general.writeObjects(urls.map { $0 as NSURL }) else { throw CocoaError(.fileReadUnknown) }
        }
    }

    static func copier(texte: String) -> Bool {
        NSPasteboard.general.clearContents()
        return NSPasteboard.general.setString(texte, forType: .string)
    }

    @concurrent
    private nonisolated static func lire(_ url: URL) async throws -> (donnees: Data, png: Bool) {
        if url.pathExtension.lowercased() == "png" { return (try Data(contentsOf: url), true) }
        // Les autres formats passent en TIFF, que toutes les apps savent coller.
        guard let image = NSImage(contentsOf: url)?.tiffRepresentation else { throw CocoaError(.fileReadCorruptFile) }
        return (image, false)
    }
}

/// Le journal ne reçoit que le code de l'erreur : son texte peut contenir le nom du fichier.
func journaliser(_ action: String, _ erreur: any Error) {
    let detail = erreur as NSError
    Journal.ecrire("\(action) : \(detail.domain) \(detail.code)")
}
