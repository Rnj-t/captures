import Foundation

/// Version publiée sur GitHub, telle que la décrit l'adresse `releases/latest`.
public struct VersionPubliee: Equatable, Sendable {
    /// Par exemple « 0.1.0 ».
    public let version: String
    /// Numéro de construction : c'est lui qui dit quelle version est la plus récente.
    public let numero: Int
    public let fichier: URL
    /// Empreinte SHA-256 du fichier, en hexadécimal.
    public let empreinte: String

    private struct Reponse: Decodable {
        struct Fichier: Decodable {
            let name: String
            let browser_download_url: URL
            let digest: String?
        }
        let tag_name: String
        let assets: [Fichier]
    }

    /// `nil` si la réponse ne décrit pas une version de l'app : nom inattendu, fichier ou empreinte absents.
    public init?(reponse: Data) {
        guard let reponse = try? JSONDecoder().decode(Reponse.self, from: reponse),
              let zip = reponse.assets.first(where: { $0.name == "Captures.zip" }),
              zip.browser_download_url.scheme == "https",
              let digest = zip.digest, digest.hasPrefix("sha256:"), digest.count == 71
        else { return nil }
        // « v0.1.0-57 » : version 0.1.0, construction 57.
        let morceaux = reponse.tag_name.split(separator: "-")
        guard morceaux.count == 2, morceaux[0].hasPrefix("v"), morceaux[0].count > 1,
              let numero = Int(morceaux[1])
        else { return nil }
        version = String(morceaux[0].dropFirst())
        self.numero = numero
        fichier = zip.browser_download_url
        empreinte = String(digest.dropFirst(7)).lowercased()
    }

    /// `refusee` : construction qui n'a pas démarré sur ce Mac, à ne pas réessayer.
    public func estUtile(actuelle: Int, refusee: Int?) -> Bool {
        numero > actuelle && numero != refusee
    }
}

/// Réponse de GitHub à la recherche d'une version.
public enum ReponseGitHub: Equatable, Sendable {
    case aucuneVersion
    case version(VersionPubliee)
    case echec(String)

    public init(code: Int, donnees: Data) {
        switch code {
        case 200:
            self = VersionPubliee(reponse: donnees).map(Self.version) ?? .echec("Version publiée illisible")
        case 404:
            self = .aucuneVersion
        case 403, 429:
            // GitHub limite le nombre de demandes venant d'une même adresse.
            self = .echec("Trop de demandes à GitHub : réessayez plus tard")
        default:
            self = .echec("GitHub ne répond pas correctement (erreur \(code))")
        }
    }
}
