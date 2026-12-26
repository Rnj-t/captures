import CapturesCoeur
import Foundation
import Testing

struct VersionPublieeTests {
    private func reponse(
        etiquette: String = "v0.1.0-57", nom: String = "Captures.zip",
        adresse: String = "https://github.com/a.zip", empreinte: String? = "sha256:" + String(repeating: "AB", count: 32)
    ) -> Data {
        let digest = empreinte.map { "\"\($0)\"" } ?? "null"
        return Data("""
        {"tag_name":"\(etiquette)","assets":[{"name":"\(nom)","browser_download_url":"\(adresse)","digest":\(digest)}]}
        """.utf8)
    }

    @Test func lisible() throws {
        let version = try #require(VersionPubliee(reponse: reponse()))
        #expect(version.version == "0.1.0")
        #expect(version.numero == 57)
        #expect(version.empreinte == String(repeating: "ab", count: 32))
        #expect(version.estUtile(actuelle: 56, refusee: nil))
        #expect(!version.estUtile(actuelle: 57, refusee: nil))
        #expect(!version.estUtile(actuelle: 58, refusee: nil))
        #expect(!version.estUtile(actuelle: 56, refusee: 57))
    }

    @Test func nouveautesEtTaille() throws {
        let note = "- Ouverture plus douce\\r\\n-  Repère AirDrop \\n\\nPour installer : voir - la page\\n- "
        let donnees = Data("""
        {"tag_name":"v0.1.0-57","body":"\(note)","assets":[{"name":"Captures.zip","size":3355547,
        "browser_download_url":"https://github.com/a.zip","digest":"sha256:\(String(repeating: "ab", count: 32))"}]}
        """.utf8)
        let version = try #require(VersionPubliee(reponse: donnees))
        #expect(version.nouveautes == ["Ouverture plus douce", "Repère AirDrop"])
        #expect(version.taille == 3_355_547)
        #expect(version.nom == "0.1.0 (57)")
        #expect(try #require(VersionPubliee(reponse: reponse())).nouveautes.isEmpty)
    }

    @Test func fichierLocalPourLesEssaisSeulement() {
        let donnees = reponse(adresse: "file:///tmp/Captures.zip")
        #expect(VersionPubliee(reponse: donnees) == nil)
        #expect(VersionPubliee(reponse: donnees, locale: true) != nil)
    }

    @Test func reponsesDeGitHub() throws {
        let version = try #require(VersionPubliee(reponse: reponse()))
        #expect(ReponseGitHub(code: 200, donnees: reponse()) == .version(version))
        #expect(ReponseGitHub(code: 200, donnees: Data()) == .echec("Version publiée illisible"))
        #expect(ReponseGitHub(code: 404, donnees: Data()) == .aucuneVersion)
        for code in [403, 429, 500] {
            guard case .echec(let message) = ReponseGitHub(code: code, donnees: Data()) else {
                Issue.record("Le code \(code) doit être un échec")
                continue
            }
            #expect(!message.contains("illisible"))
        }
    }

    @Test func inutilisable() {
        #expect(VersionPubliee(reponse: reponse(etiquette: "v0.1.0")) == nil)
        #expect(VersionPubliee(reponse: reponse(nom: "autre.zip")) == nil)
        #expect(VersionPubliee(reponse: reponse(empreinte: nil)) == nil)
        #expect(VersionPubliee(reponse: reponse(empreinte: "sha256:abc")) == nil)
        #expect(VersionPubliee(reponse: reponse(adresse: "http://github.com/a")) == nil)
        #expect(VersionPubliee(reponse: Data("{\"message\":\"Not Found\"}".utf8)) == nil)
    }
}
