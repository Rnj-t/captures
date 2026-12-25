import Foundation

/// Marque « épinglée », posée sur l'image elle-même : elle la suit si on la renomme ou la déplace,
/// et l'app n'a aucun autre fichier à tenir à jour.
public enum Epingle {
    static let nom = "io.github.rnj-t.captures.epinglee"

    public static func lire(_ url: URL) -> Bool {
        getxattr(url.path(percentEncoded: false), nom, nil, 0, 0, 0) >= 0
    }

    public static func ecrire(_ epinglee: Bool, sur url: URL) throws {
        let chemin = url.path(percentEncoded: false)
        let code = epinglee ? setxattr(chemin, nom, "1", 1, 0, 0) : removexattr(chemin, nom, 0)
        let erreur = errno
        guard code != 0, epinglee || erreur != ENOATTR else { return }
        throw POSIXError(POSIXErrorCode(rawValue: erreur) ?? .EIO)
    }
}

/// Capture placée dans la corbeille du Mac, qu'on peut encore remettre à sa place.
public struct Jetee: Sendable {
    public let origine: URL
    public let corbeille: URL

    public init(_ url: URL) throws {
        var arrivee: NSURL?
        try FileManager.default.trashItem(at: url, resultingItemURL: &arrivee)
        guard let arrivee else { throw CocoaError(.fileNoSuchFile) }
        origine = url
        corbeille = arrivee as URL
    }

    public func remettre() throws {
        try FileManager.default.moveItem(at: corbeille, to: origine)
    }
}
