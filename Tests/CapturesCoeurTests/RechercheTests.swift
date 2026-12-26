@testable import CapturesCoeur
import Foundation
import Testing

struct RechercheTests {
    private func fiche(_ nom: String, _ modifiee: Date = .init(timeIntervalSince1970: 1_000)) -> Fiche {
        Fiche(
            url: URL(filePath: "/essai/\(nom).png"), date: .distantPast, modifiee: modifiee,
            pixels: CGSize(width: 40, height: 30), epinglee: false
        )
    }

    @Test(arguments: [
        ("ete", true), ("ÉTÉ", true), ("coeur", true), ("l'eau", true),
        ("paris été", true), // Les mots peuvent être sur des lignes différentes, dans un autre ordre.
        ("facture paris", true), // L'un dans le nom, l'autre dans le texte.
        ("été londres", false), ("hiver", false),
    ])
    func chercheSansAccentsNiMajuscules(saisie: String, attendu: Bool) {
        let facture = fiche("Facture")
        var index = IndexTextes()
        index.noter("Été au cœur\nde Paris, près de l’eau", pour: facture)
        #expect(Recherche(saisie).trouve(facture, dans: index) == attendu)
    }

    @Test func uneSaisieVideNeChercheRien() {
        #expect(Recherche("  ").estVide)
        #expect(!Recherche(" a ").estVide)
        #expect(Recherche("fact").trouve(fiche("Facture"), dans: IndexTextes())) // Le nom suffit.
    }

    @Test func oublieCeQuiAChangeOuDisparu() {
        var index = IndexTextes()
        index.noter("un", pour: fiche("a"))
        index.noter("", pour: fiche("b"))
        #expect(index.texte(fiche("a")) == "un")
        #expect(index.texte(fiche("b")) == "") // Lue, mais sans texte : à ne pas relire.
        #expect(index.texte(fiche("a", .init(timeIntervalSince1970: 2_000))) == nil)
        let oubli = index.garder([fiche("b")])
        #expect(oubli)
        #expect(index.texte(fiche("a")) == nil)
        let second = index.garder([fiche("b")])
        #expect(!second)
    }

    @Test func seRetrouveSurLeDisque() throws {
        let dossier = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: dossier) }
        let url = dossier.appending(path: "Captures/textes.json")
        var index = IndexTextes()
        index.noter("Été", pour: fiche("a"))
        try index.enregistrer(url)
        #expect(Recherche("ete").trouve(fiche("a"), dans: .ouvrir(url)))
        let droits = try FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false))[.posixPermissions]
        #expect(droits as? Int == 0o600)
        try Data("abîmé".utf8).write(to: url)
        #expect(IndexTextes.ouvrir(url).texte(fiche("a")) == nil)
    }
}
