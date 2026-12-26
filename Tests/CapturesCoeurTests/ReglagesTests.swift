import Foundation
import Testing
@testable import CapturesCoeur

struct ReglagesTests {
    private let commande = Combinaison.commande, majuscule = Combinaison.majuscule
    private let option = Combinaison.option, controle = Combinaison.controle

    @Test func ecritLeRaccourci() {
        #expect(Combinaison.depart.texte == "⇧⌘2")
        #expect(Combinaison(code: 40, modificateurs: commande | majuscule | option | controle, nom: "K").texte == "⌃⌥⇧⌘K")
    }

    @Test func reconnaitLaTouche() {
        #expect(Combinaison.nom(code: 19, caractere: "é") == "2") // Clavier français.
        #expect(Combinaison.nom(code: 0, caractere: "q") == "Q")
        #expect(Combinaison.nom(code: 49, caractere: " ") == nil)
        #expect(Combinaison.nom(code: 122, caractere: nil) == nil)
    }

    @Test func refuseLesRaccourcisGenants() {
        func refus(_ modificateurs: Int, _ nom: String = "K") -> String? {
            Combinaison(code: 0, modificateurs: modificateurs, nom: nom).refus
        }
        #expect(refus(0) != nil)
        #expect(refus(majuscule | option) != nil)
        #expect(refus(commande, "C") != nil)
        #expect(refus(commande | majuscule, "4") == "Déjà utilisé par macOS.")
        #expect(refus(commande | majuscule | controle, "3") == "Déjà utilisé par macOS.")
        #expect(refus(commande | majuscule, "2") == nil)
        #expect(refus(controle | option) == nil)
    }

    @Test func rangeToujoursDansCaptures() {
        #expect(Emplacement.dossier(choisi: URL(filePath: "/a/Images")).path == "/a/Images/Captures")
        #expect(Emplacement.dossier(choisi: URL(filePath: "/a/Captures")).path == "/a/Captures")
    }

    @Test func reconnaitUnDisqueExterne() {
        #expect(Emplacement.volume(de: URL(filePath: "/Volumes/Photos/Captures"))?.path == "/Volumes/Photos")
        #expect(Emplacement.volume(de: URL(filePath: "/Users/a/Pictures/Captures")) == nil)
        #expect(Emplacement.estBranche(URL(filePath: "/Users/a/Pictures/Captures")))
        #expect(!Emplacement.estBranche(URL(filePath: "/Volumes/\(UUID().uuidString)/Captures")))
    }

    @Test func lesCapturesEnAttenteRejoignentLeurDossier() throws {
        let fichiers = FileManager.default
        let racine = fichiers.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? fichiers.removeItem(at: racine) }
        let attente = Emplacement.attente(dans: racine), dossier = racine.appending(path: "disque/Captures")
        try fichiers.createDirectory(at: attente, withIntermediateDirectories: true)
        try Data("a".utf8).write(to: attente.appending(path: "1.png"))
        #expect(Emplacement.rejoindre(dossier, depuis: attente) == 0)
        #expect(fichiers.fileExists(atPath: dossier.appending(path: "1.png").path))
        #expect(!fichiers.fileExists(atPath: attente.path))
        // Un fichier étranger reste, avec son dossier.
        try fichiers.createDirectory(at: attente, withIntermediateDirectories: true)
        try Data("b".utf8).write(to: attente.appending(path: "2.png"))
        try Data("texte".utf8).write(to: attente.appending(path: "notes.txt"))
        #expect(Emplacement.rejoindre(dossier, depuis: attente) == 0)
        #expect(try fichiers.contentsOfDirectory(atPath: attente.path) == ["notes.txt"])
    }

    @Test func deplaceSansRienRemplacer() throws {
        let fichiers = FileManager.default
        let racine = fichiers.temporaryDirectory.appending(path: UUID().uuidString)
        let ancien = racine.appending(path: "ancien"), nouveau = racine.appending(path: "nouveau")
        defer { try? fichiers.removeItem(at: racine) }
        for dossier in [ancien, nouveau] { try fichiers.createDirectory(at: dossier, withIntermediateDirectories: true) }
        try Data("a".utf8).write(to: ancien.appending(path: "1.png"))
        try Data("b".utf8).write(to: ancien.appending(path: "2.png"))
        try Data("texte".utf8).write(to: ancien.appending(path: "notes.txt"))
        try Data("deja".utf8).write(to: nouveau.appending(path: "1.png"))
        try Epingle.ecrire(true, sur: ancien.appending(path: "2.png"))

        #expect(Emplacement.deplacer(de: ancien, vers: nouveau) == 0)
        #expect(try fichiers.contentsOfDirectory(atPath: nouveau.path).sorted() == ["1 2.png", "1.png", "2.png"])
        #expect(try Data(contentsOf: nouveau.appending(path: "1.png")) == Data("deja".utf8))
        #expect(Epingle.lire(nouveau.appending(path: "2.png")))
        #expect(try fichiers.contentsOfDirectory(atPath: ancien.path) == ["notes.txt"])
    }

    // MARK: D'un disque à l'autre

    @Test func reprendUneCopieInterrompueSansDoublon() throws {
        try avecDeuxDossiers { ancien, nouveau in
            // Coupée au milieu : une copie cachée et incomplète est restée.
            let coupee = ancien.appending(path: "1.png")
            try Data("complete".utf8).write(to: coupee)
            try Epingle.ecrire(true, sur: coupee)
            try Data("comp".utf8).write(to: nouveau.appending(path: Emplacement.prefixe + "1.png"))
            #expect(Inventaire.lire(nouveau).nombre == 0)
            try Emplacement.copierPuisRetirer(coupee, vers: nouveau, nom: "1.png", reprise: true)
            // Coupée juste avant la suppression de l'original : la copie est déjà complète, sous un autre nom.
            let copiee = ancien.appending(path: "2.png")
            try Data("b".utf8).write(to: copiee)
            try Data("autre".utf8).write(to: nouveau.appending(path: "2.png"))
            try Data("b".utf8).write(to: nouveau.appending(path: "2 2.png"))
            try Emplacement.copierPuisRetirer(copiee, vers: nouveau, nom: "2.png", reprise: true)

            #expect(try contenu(nouveau) == ["1.png", "2 2.png", "2.png"])
            #expect(try Data(contentsOf: nouveau.appending(path: "1.png")) == Data("complete".utf8))
            #expect(Epingle.lire(nouveau.appending(path: "1.png")))
            #expect(try contenu(ancien).isEmpty)
        }
    }

    @Test func gardeDeuxImagesIdentiquesHorsReprise() throws {
        try avecDeuxDossiers { ancien, nouveau in
            try Data("a".utf8).write(to: ancien.appending(path: "1.png"))
            try Data("a".utf8).write(to: nouveau.appending(path: "1.png"))
            try Emplacement.copierPuisRetirer(ancien.appending(path: "1.png"), vers: nouveau, nom: "1.png", reprise: false)
            #expect(try contenu(nouveau) == ["1 2.png", "1.png"])
        }
    }

    @Test func unEchecLaisseLOriginalSeul() throws {
        try avecDeuxDossiers { ancien, nouveau in
            let image = ancien.appending(path: "1.png")
            try Data("a".utf8).write(to: image)
            // L'original ne peut pas être supprimé.
            chmod(ancien.path(percentEncoded: false), 0o555)
            defer { chmod(ancien.path(percentEncoded: false), 0o755) }
            #expect(throws: (any Error).self) {
                try Emplacement.copierPuisRetirer(image, vers: nouveau, nom: "1.png", reprise: true)
            }
            #expect(try contenu(nouveau).isEmpty)
            #expect(try contenu(ancien) == ["1.png"])
        }
    }

    @Test func uneCaptureSurvitAuDepartDuDisque() throws {
        let absent = URL(filePath: "/Volumes/\(UUID().uuidString)/Captures"), attente = URL(filePath: "/a/attente")
        let ecrire = { (dossier: URL) throws -> URL in
            guard dossier == attente else { throw CocoaError(.fileWriteUnknown) }
            return dossier
        }
        #expect(try Emplacement.enregistrer(dans: absent, attente: attente, ecrire) == attente)
        // Le disque est là : l'erreur est signalée.
        #expect(throws: CocoaError.self) {
            try Emplacement.enregistrer(dans: URL(filePath: "/a/Captures"), attente: attente, ecrire)
        }
    }

    private func contenu(_ dossier: URL) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: dossier.path(percentEncoded: false)).sorted()
    }

    private func avecDeuxDossiers(_ essai: (URL, URL) throws -> Void) throws {
        let racine = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: racine) }
        let ancien = racine.appending(path: "ancien"), nouveau = racine.appending(path: "nouveau")
        for dossier in [ancien, nouveau] { try FileManager.default.createDirectory(at: dossier, withIntermediateDirectories: true) }
        try essai(ancien, nouveau)
    }
}
