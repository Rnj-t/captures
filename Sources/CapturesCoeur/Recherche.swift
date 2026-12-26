import Foundation

/// Texte sans accents, majuscules ni ligatures, pour comparer deux écritures du même mot.
public func aplatir(_ texte: String) -> String {
    texte.folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: Locale(identifier: "fr_FR"))
        .replacingOccurrences(of: "œ", with: "oe")
        .replacingOccurrences(of: "æ", with: "ae")
        .replacingOccurrences(of: "’", with: "'")
}

/// Mots cherchés. Une capture convient si elle les contient tous, dans son nom ou dans son texte.
public struct Recherche: Sendable {
    private let mots: [String]
    public var estVide: Bool { mots.isEmpty }

    public init(_ saisie: String) {
        mots = aplatir(saisie).split(whereSeparator: \.isWhitespace).map(String.init)
    }

    public func trouve(_ fiche: Fiche, dans index: IndexTextes) -> Bool {
        let nom = aplatir(fiche.nom), texte = index.entree(fiche)?.plat ?? ""
        return mots.allSatisfy { nom.contains($0) || texte.contains($0) }
    }
}

/// Texte déjà lu dans les images, pour ne lire chacune qu'une fois. Il peut toujours être reconstruit.
public struct IndexTextes: Codable, Sendable {
    struct Entree: Codable, Sendable {
        let modifiee: Date
        let texte: String
        /// Gardé en mémoire seulement : la recherche s'en sert à chaque lettre tapée.
        let plat: String

        enum CodingKeys: CodingKey { case modifiee, texte }

        init(modifiee: Date, texte: String) {
            self.modifiee = modifiee
            self.texte = texte
            plat = aplatir(texte)
        }

        init(from decodeur: any Decoder) throws {
            let valeurs = try decodeur.container(keyedBy: CodingKeys.self)
            self.init(
                modifiee: try valeurs.decode(Date.self, forKey: .modifiee),
                texte: try valeurs.decode(String.self, forKey: .texte)
            )
        }
    }

    /// Par nom de fichier : l'index reste bon quand le dossier change de place.
    private var entrees: [String: Entree] = [:]

    public init() {}

    func entree(_ fiche: Fiche) -> Entree? {
        guard let entree = entrees[fiche.url.lastPathComponent] else { return nil }
        // Certains disques externes arrondissent les dates à deux secondes.
        return abs(entree.modifiee.timeIntervalSince(fiche.modifiee)) <= 2 ? entree : nil
    }

    /// Nul si l'image n'a pas encore été lue, ou si elle a changé depuis. Vide si elle ne contient pas de texte.
    public func texte(_ fiche: Fiche) -> String? { entree(fiche)?.texte }

    public mutating func noter(_ texte: String, pour fiche: Fiche) {
        entrees[fiche.url.lastPathComponent] = Entree(modifiee: fiche.modifiee, texte: texte)
    }

    /// Oublie le texte des images qui ne sont plus là. Renvoie vrai si quelque chose a été oublié.
    public mutating func garder(_ fiches: [Fiche]) -> Bool {
        let noms = Set(fiches.map(\.url.lastPathComponent)), avant = entrees.count
        entrees = entrees.filter { noms.contains($0.key) }
        return entrees.count != avant
    }

    /// Un index absent ou abîmé repart de zéro.
    public static func ouvrir(_ url: URL) -> IndexTextes {
        (try? Data(contentsOf: url)).flatMap { try? JSONDecoder().decode(IndexTextes.self, from: $0) } ?? IndexTextes()
    }

    /// Le texte des captures peut être privé : seul l'utilisateur du Mac peut lire le fichier.
    public func enregistrer(_ url: URL) throws {
        let fichiers = FileManager.default
        try fichiers.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(self).write(to: url, options: .atomic)
        try fichiers.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path(percentEncoded: false))
        var fichier = url, valeurs = URLResourceValues()
        valeurs.isExcludedFromBackup = true
        try fichier.setResourceValues(valeurs)
    }
}
