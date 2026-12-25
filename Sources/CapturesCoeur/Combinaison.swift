/// Raccourci clavier : une lettre ou un chiffre, avec ses touches de modification.
public struct Combinaison: Equatable, Sendable {
    /// Mêmes valeurs que celles de Carbon, qui enregistre le raccourci.
    public static let commande = 0x0100, majuscule = 0x0200, option = 0x0800, controle = 0x1000

    /// Numéro de la touche sur le clavier.
    public let code: Int
    public let modificateurs: Int
    /// Ce qui est imprimé sur la touche.
    public let nom: String

    /// ⇧⌘2.
    public static let depart = Combinaison(code: 19, modificateurs: commande | majuscule, nom: "2")

    public init(code: Int, modificateurs: Int, nom: String) {
        self.code = code
        self.modificateurs = modificateurs
        self.nom = nom
    }

    public var texte: String {
        [(Self.controle, "⌃"), (Self.option, "⌥"), (Self.majuscule, "⇧"), (Self.commande, "⌘")]
            .filter { modificateurs & $0.0 != 0 }.map(\.1).joined() + nom
    }

    private static let chiffres = [
        18: "1", 19: "2", 20: "3", 21: "4", 23: "5", 22: "6", 26: "7", 28: "8", 25: "9", 29: "0",
        83: "1", 84: "2", 85: "3", 86: "4", 87: "5", 88: "6", 89: "7", 91: "8", 92: "9", 82: "0",
    ]

    /// Nul si la touche n'est ni une lettre ni un chiffre. Un chiffre se reconnaît à sa place :
    /// sur un clavier français, la touche 2 écrit « é ».
    public static func nom(code: Int, caractere: String?) -> String? {
        if let chiffre = chiffres[code] { return chiffre }
        guard let lettre = caractere?.uppercased(), lettre.count == 1, ("A"..."Z").contains(lettre) else { return nil }
        return lettre
    }

    /// Pourquoi cette combinaison ne convient pas, ou rien si elle convient.
    public var refus: String? {
        if modificateurs & (Self.commande | Self.controle) == 0 { return "Ajoutez ⌘ ou ⌃." }
        // ⌘C ou ⌘V ne marcheraient plus dans aucune app.
        if modificateurs == Self.commande { return "Ajoutez aussi ⇧, ⌥ ou ⌃." }
        // Les captures d'écran de macOS.
        if modificateurs & ~Self.controle == Self.commande | Self.majuscule, ["3", "4", "5", "6"].contains(nom) {
            return "Déjà utilisé par macOS."
        }
        return nil
    }
}
