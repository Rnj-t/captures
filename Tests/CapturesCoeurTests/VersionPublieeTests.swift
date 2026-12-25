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

    @Test func inutilisable() {
        #expect(VersionPubliee(reponse: reponse(etiquette: "v0.1.0")) == nil)
        #expect(VersionPubliee(reponse: reponse(nom: "autre.zip")) == nil)
        #expect(VersionPubliee(reponse: reponse(empreinte: nil)) == nil)
        #expect(VersionPubliee(reponse: reponse(empreinte: "sha256:abc")) == nil)
        #expect(VersionPubliee(reponse: reponse(adresse: "http://github.com/a")) == nil)
        #expect(VersionPubliee(reponse: Data("{\"message\":\"Not Found\"}".utf8)) == nil)
    }
}
