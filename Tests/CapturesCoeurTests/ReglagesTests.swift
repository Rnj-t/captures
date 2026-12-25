import CapturesCoeur
import Foundation
import Testing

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
}
