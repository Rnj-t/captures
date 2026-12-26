import AppKit
import CapturesCoeur
import CryptoKit
import Observation

/// Cherche les versions publiées sur GitHub. Rien ne se télécharge ni ne se relance sans un clic.
/// Méthode de remplacement reprise de Presse-papiers (Rnj-t/presse-papiers-macos).
@MainActor
@Observable
final class MiseAJour {
    enum Etat: Equatable {
        case attente, recherche, aJour, sansReponse(String)
        case disponible, telechargement(Int), verification, prete
        case echec(String)
        /// La nouvelle version n'a pas démarré : l'ancienne est revenue.
        case retablie
    }

    /// Ce que montre la feuille, au-dessus des réglages.
    enum Feuille: String, Identifiable {
        case parcours, nouveautes
        var id: String { rawValue }
    }

    /// Message à montrer près de la capsule, une fois.
    struct Annonce { let texte: String, bouton: String, feuille: Feuille }

    private struct Echec: Error { let message: String }

    private(set) var etat = Etat.attente
    /// Version proposée, puis téléchargée.
    private(set) var version: VersionPubliee?
    private(set) var nouveautesInstallees: [String] = []
    /// Dit pourquoi l'app ne peut pas se relancer tout de suite.
    private(set) var empechement: String?
    var feuille: Feuille?

    /// Faux tant qu'un message gênerait.
    @ObservationIgnored var peutAnnoncer: () -> Bool = { true }
    /// Faux tant qu'une relance couperait un travail en cours.
    @ObservationIgnored var peutRelancer: () -> Bool = { true }
    @ObservationIgnored var annoncer: (Annonce) -> Void = { _ in }
    @ObservationIgnored var avantRelance: () -> Void = {}

    @ObservationIgnored private var arretee = false
    @ObservationIgnored private var annonce: Annonce?
    @ObservationIgnored private var prete: URL?
    @ObservationIgnored private var travail: Task<Void, Never>?
    @ObservationIgnored private var planification: NSBackgroundActivityScheduler?
    @ObservationIgnored private let dossier = URL.applicationSupportDirectory
        .appending(path: "Captures/mises-a-jour", directoryHint: .isDirectory)

    /// Retenus d'un lancement à l'autre.
    private enum Cle { static let annoncee = "majAnnoncee", attendue = "majAttendue", nouveautes = "majNouveautes" }

    static let numero = info("CFBundleVersion").flatMap(Int.init) ?? 0
    static let nom = "\(info("CFBundleShortVersionString") ?? "?") (\(numero))"
    private static func info(_ cle: String) -> String? { Bundle.main.object(forInfoDictionaryKey: cle) as? String }

    /// Une app construite à la main, sans le certificat des versions publiées, ne se met pas à jour.
    let possible = Signature.parCertificat

    /// Description d'une version sur ce Mac, à la place de celle de GitHub. Seulement en argument au lancement :
    /// la signature et le numéro de la nouvelle app sont vérifiés de la même façon.
    private static let essai: URL? = {
        let arguments = CommandLine.arguments
        guard let rang = arguments.firstIndex(of: "-essaiPublication"), rang + 1 < arguments.count else { return nil }
        return URL(filePath: arguments[rang + 1])
    }()

    // MARK: Textes des réglages

    var situation: String {
        let neuve = version?.nom ?? ""
        return switch etat {
        case .attente, .recherche: "Version \(Self.nom)"
        case .aJour: "Version \(Self.nom), à jour"
        case .sansReponse(let message): message
        case .disponible: "Version \(neuve) disponible"
        case .telechargement(let avancement): "Téléchargement, \(avancement) %"
        case .verification: "Vérification en cours"
        case .prete: "Version \(neuve) prête"
        case .echec: "Mise à jour interrompue"
        case .retablie: "Version \(Self.nom) remise en place"
        }
    }

    /// Ce que fera un clic : `lu` complète le texte pour VoiceOver.
    var commande: (texte: String, lu: String) {
        switch etat {
        case .attente, .aJour: ("Rechercher", "Rechercher une mise à jour")
        case .recherche: ("Recherche…", "Recherche… en cours")
        case .sansReponse: ("Réessayer", "Réessayer de chercher une mise à jour")
        case .disponible: ("Mettre à jour…", "Mettre à jour… vers la version \(version?.nom ?? "")")
        case .telechargement, .verification: ("Suivre…", "Suivre… la mise à jour")
        case .prete: ("Relancer…", "Relancer… pour mettre à jour")
        case .echec: ("Réessayer…", "Réessayer… la mise à jour")
        case .retablie: ("Détails…", "Détails… de la mise à jour")
        }
    }

    /// Bouton en couleur : un clic fait avancer la mise à jour.
    var enAvant: Bool {
        switch etat {
        case .disponible, .prete, .echec: true
        default: false
        }
    }

    /// Point sur le bouton des réglages.
    var aSignaler: Bool { enAvant || etat == .retablie }

    // MARK: Recherche

    /// macOS choisit le bon moment, environ toutes les six heures : aucun minuteur dans l'app.
    func demarrer() {
        guard possible else { return }
        constater()
        let activite = NSBackgroundActivityScheduler(identifier: "io.github.rnj-t.captures.mise-a-jour")
        activite.repeats = true
        activite.interval = 6 * 3600
        activite.tolerance = 3600
        activite.schedule { [weak self] fin in
            Task { @MainActor in self?.chercher() }
            fin(.finished)
        }
        planification = activite
        chercher()
    }

    /// Avant la désinstallation : plus aucune recherche ni installation.
    func arreter() {
        arretee = true
        planification?.invalidate()
        planification = nil
        travail?.cancel()
        annonce = nil
        prete = nil
    }

    /// Au retour d'une relance : la nouvelle version est-elle bien là ?
    private func constater() {
        let reglages = UserDefaults.standard
        let attendue = reglages.integer(forKey: Cle.attendue)
        guard attendue > 0 else { return }
        nouveautesInstallees = reglages.stringArray(forKey: Cle.nouveautes) ?? []
        reglages.removeObject(forKey: Cle.attendue)
        reglages.removeObject(forKey: Cle.nouveautes)
        if Self.numero >= attendue {
            etat = .aJour
            annonce = Annonce(texte: "Captures est à jour", bouton: "Nouveautés", feuille: .nouveautes)
        } else if refusee == attendue {
            etat = .retablie
            annonce = Annonce(texte: "La mise à jour n'a pas démarré", bouton: "Détails", feuille: .parcours)
        } else {
            etat = .echec("La nouvelle version n'a pas pu être copiée. Vérifiez l'espace libre sur le disque.")
            annonce = Annonce(texte: "Mise à jour interrompue", bouton: "Détails", feuille: .parcours)
        }
        annoncerSiPossible()
    }

    /// Le script de remplacement écrit ici le numéro d'une version qui n'a pas démarré.
    private var refusee: Int? {
        (try? String(contentsOf: dossier.appending(path: "refusee"), encoding: .utf8))
            .flatMap { Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
    }

    /// Bouton des réglages.
    func agir() {
        switch etat {
        case .attente, .aJour, .sansReponse: chercher(demandee: true)
        case .recherche: break
        default: ouvrirFeuille(.parcours)
        }
    }

    func ouvrirFeuille(_ choix: Feuille) {
        annonce = nil
        empechement = nil
        feuille = choix
    }

    /// `demandee` : par un clic. Sinon, un échec n'efface pas ce qui est déjà proposé.
    private func chercher(demandee: Bool = false) {
        guard possible, !arretee else { return }
        let avant = etat
        switch etat {
        case .recherche, .telechargement, .verification, .prete: return
        case .disponible, .echec, .retablie: break
        case .attente, .aJour, .sansReponse: etat = .recherche
        }
        travail = Task {
            let resultat: Result<VersionPubliee?, any Error>
            do { resultat = .success(try await derniere()) } catch { resultat = .failure(error) }
            // Un clic a pu lancer le téléchargement pendant la recherche.
            guard !Task.isCancelled, etat == .recherche || etat == avant else { return }
            switch resultat {
            case .success(let trouvee?):
                version = trouvee
                etat = .disponible
                Journal.ecrire("mise à jour disponible : \(trouvee.numero)")
                if demandee {
                    ouvrirFeuille(.parcours)
                } else if UserDefaults.standard.integer(forKey: Cle.annoncee) != trouvee.numero {
                    annonce = Annonce(texte: "Mise à jour disponible", bouton: "Voir", feuille: .parcours)
                }
                annoncerSiPossible()
            case .success(nil):
                if etat == .recherche { etat = .aJour }
            case .failure(let erreur):
                let message = (erreur as? Echec)?.message ?? "GitHub ne répond pas"
                // Une recherche automatique échoue en silence : l'erreur ne répond qu'à un clic.
                if etat == .recherche { etat = demandee ? .sansReponse(message) : avant }
                Journal.ecrire("mise à jour : \(message)")
            }
        }
    }

    private func derniere() async throws -> VersionPubliee? {
        let code: Int, donnees: Data
        if let essai = Self.essai {
            (code, donnees) = (200, try Data(contentsOf: essai))
        } else {
            let session = URLSession(configuration: .ephemeral)
            defer { session.finishTasksAndInvalidate() }
            var requete = URLRequest(url: URL(string: "https://api.github.com/repos/Rnj-t/captures/releases/latest")!)
            requete.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            let (recues, reponse) = try await session.data(for: requete)
            (code, donnees) = ((reponse as? HTTPURLResponse)?.statusCode ?? 0, recues)
        }
        switch ReponseGitHub(code: code, donnees: donnees, locale: Self.essai != nil) {
        case .aucuneVersion: return nil
        case .version(let publiee): return publiee.estUtile(actuelle: Self.numero, refusee: refusee) ? publiee : nil
        case .echec(let message):
            Journal.ecrire("mise à jour : GitHub a répondu \(code)")
            throw Echec(message: message)
        }
    }

    /// Montre le message en attente dès que rien ne gêne. Appelée aussi quand la capsule redevient libre.
    func annoncerSiPossible() {
        guard !arretee, let annonce, peutAnnoncer() else { return }
        self.annonce = nil
        if etat == .disponible, let version { UserDefaults.standard.set(version.numero, forKey: Cle.annoncee) }
        annoncer(annonce)
    }

    // MARK: Téléchargement

    func telecharger() {
        guard possible, !arretee else { return }
        // Après une copie ratée, l'app a redémarré : la version est à retrouver.
        guard let version else {
            etat = .attente
            feuille = nil
            return chercher(demandee: true)
        }
        switch etat {
        case .disponible, .echec: break
        default: return
        }
        travail?.cancel()
        etat = .telechargement(0)
        travail = Task {
            do {
                // Une app ouverte depuis Téléchargements tourne parfois dans une copie en lecture seule.
                let actuelle = Bundle.main.bundleURL
                guard [actuelle, actuelle.deletingLastPathComponent()].allSatisfy({
                    FileManager.default.isWritableFile(atPath: $0.path(percentEncoded: false))
                }) else { throw Echec(message: "Placez Captures dans le dossier Applications pour la mettre à jour.") }

                var recu: URL?
                for try await etape in Telechargement.lancer(version.fichier) {
                    switch etape {
                    case .avancement(let nombre): if etat != .telechargement(nombre) { etat = .telechargement(nombre) }
                    case .refuse: throw Echec(message: "GitHub n'a pas donné le fichier. Réessayez plus tard.")
                    case .fini(let zip): recu = zip
                    }
                }
                try Task.checkCancellation()
                guard let recu else { throw URLError(.unknown) }
                defer { try? FileManager.default.removeItem(at: recu) }
                etat = .verification
                prete = try await Self.preparer(recu, version: version, dans: dossier.appending(path: "nouvelle"))
                try Task.checkCancellation()
                etat = .prete
                Journal.ecrire("mise à jour prête : \(version.numero)")
                proposer(Annonce(texte: "Mise à jour prête", bouton: "Relancer…", feuille: .parcours))
            } catch {
                guard !Task.isCancelled else { return }
                interrompre((error as? Echec)?.message
                    ?? (error is URLError ? "Le téléchargement s'est interrompu. Vérifiez votre connexion à Internet."
                        : "Le fichier n'a pas pu être préparé. Vérifiez l'espace libre sur le disque."))
                Journal.ecrire("mise à jour : \((error as? Echec)?.message ?? error.localizedDescription)")
            }
        }
    }

    private func interrompre(_ message: String) {
        prete = nil
        etat = .echec(message)
        proposer(Annonce(texte: "Mise à jour interrompue", bouton: "Détails", feuille: .parcours))
    }

    /// Inutile quand la feuille montre déjà l'étape.
    private func proposer(_ nouvelle: Annonce) {
        guard feuille == nil else { return }
        annonce = nouvelle
        annoncerSiPossible()
    }

    @concurrent
    private nonisolated static func preparer(_ zip: URL, version: VersionPubliee, dans travail: URL) async throws -> URL {
        let empreinte = SHA256.hash(data: try Data(contentsOf: zip)).map { String(format: "%02x", $0) }.joined()
        guard empreinte == version.empreinte else { throw Echec(message: "Le fichier téléchargé est abîmé.") }
        try? FileManager.default.removeItem(at: travail)
        try FileManager.default.createDirectory(
            at: travail, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700]
        )
        let ditto = Process()
        ditto.executableURL = URL(filePath: "/usr/bin/ditto")
        ditto.arguments = ["-x", "-k", zip.path(percentEncoded: false), travail.path(percentEncoded: false)]
        try ditto.run()
        ditto.waitUntilExit()
        let app = travail.appending(path: "Captures.app", directoryHint: .isDirectory)
        guard ditto.terminationStatus == 0, Signature.accepte(app, numero: version.numero) else {
            throw Echec(message: "Elle ne porte pas la signature de Captures : elle a été refusée.")
        }
        return app
    }

    // MARK: Remplacement

    /// Un script prend le relais : il attend la fermeture, remplace l'app, la relance,
    /// et remet l'ancienne si la nouvelle ne démarre pas. Seulement après un clic.
    func relancer() {
        guard !arretee, etat == .prete, let prete, let version else { return }
        guard peutRelancer() else {
            empechement = "Captures termine un travail. Réessayez dans un instant."
            return
        }
        // Vérifiée de nouveau : le fichier a pu attendre longtemps sur le disque.
        guard Signature.accepte(prete, numero: version.numero) else {
            return interrompre("Elle ne porte pas la signature de Captures : elle a été refusée.")
        }
        do {
            let reglages = UserDefaults.standard
            reglages.set(version.numero, forKey: Cle.attendue)
            reglages.set(version.nouveautes, forKey: Cle.nouveautes)
            try remplacer(par: prete, numero: version.numero)
            avantRelance()
            NSApplication.shared.terminate(nil)
        } catch {
            UserDefaults.standard.removeObject(forKey: Cle.attendue)
            interrompre("L'installation a échoué.")
            Journal.ecrire("mise à jour : \(error.localizedDescription)")
        }
    }

    private func remplacer(par nouvelle: URL, numero: Int) throws {
        guard let script = Bundle.main.url(forResource: "remplacer", withExtension: "sh") else {
            throw CocoaError(.fileNoSuchFile)
        }
        // Lu dans l'app signée et transmis à bash : aucune copie modifiable sur le disque.
        let contenu = try String(contentsOf: script, encoding: .utf8)
        let bash = Process()
        bash.executableURL = URL(filePath: "/bin/bash")
        bash.arguments = [
            "-c", contenu, "remplacer.sh", String(ProcessInfo.processInfo.processIdentifier), Bundle.main.bundlePath,
            nouvelle.path(percentEncoded: false).trimmingSuffix("/"),
            dossier.path(percentEncoded: false).trimmingSuffix("/"), String(numero),
        ]
        // Des variables d'environnement peuvent changer ce que bash exécute : ne transmettre que le nécessaire.
        let gardees = ["USER", "LOGNAME", "TMPDIR", "__CF_USER_TEXT_ENCODING"]
        bash.environment = ProcessInfo.processInfo.environment.filter { gardees.contains($0.key) }
            .merging(["HOME": NSHomeDirectory(), "PATH": "/usr/bin:/bin:/usr/sbin:/sbin"]) { $1 }
        bash.standardInput = FileHandle.nullDevice
        bash.standardOutput = FileHandle.nullDevice
        bash.standardError = FileHandle.nullDevice
        try bash.run()
    }
}

/// Téléchargement dont on suit l'avancement.
private final class Telechargement: NSObject, URLSessionDownloadDelegate, Sendable {
    enum Etape { case avancement(Int), refuse, fini(URL) }

    private let suite: AsyncThrowingStream<Etape, any Error>.Continuation

    private init(suite: AsyncThrowingStream<Etape, any Error>.Continuation) { self.suite = suite }

    static func lancer(_ adresse: URL) -> AsyncThrowingStream<Etape, any Error> {
        let (flux, suite) = AsyncThrowingStream.makeStream(of: Etape.self)
        let session = URLSession(configuration: .ephemeral, delegate: Telechargement(suite: suite), delegateQueue: nil)
        let tache = session.downloadTask(with: adresse)
        suite.onTermination = { fin in if case .cancelled = fin { tache.cancel() } }
        tache.resume()
        session.finishTasksAndInvalidate()
        return flux
    }

    func urlSession(
        _ session: URLSession, downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64
    ) {
        guard totalBytesExpectedToWrite > 0 else { return }
        suite.yield(.avancement(min(100, Int(100 * totalBytesWritten / totalBytesExpectedToWrite))))
    }

    /// macOS efface le fichier au retour de cette méthode : il faut le déplacer tout de suite.
    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        if let reponse = downloadTask.response as? HTTPURLResponse, reponse.statusCode != 200 {
            suite.yield(.refuse)
            return
        }
        let garde = URL.temporaryDirectory.appending(path: "Captures-\(UUID().uuidString).zip")
        do {
            try FileManager.default.moveItem(at: location, to: garde)
            suite.yield(.fini(garde))
        } catch { suite.finish(throwing: error) }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Error)?) {
        suite.finish(throwing: error)
    }
}

private extension String {
    func trimmingSuffix(_ suffixe: String) -> String { hasSuffix(suffixe) ? String(dropLast(suffixe.count)) : self }
}

/// Signature de l'app en cours et des mises à jour.
enum Signature {
    private static var exigence: SecRequirement? {
        var code: SecCode?
        var statique: SecStaticCode?
        var exigence: SecRequirement?
        guard SecCodeCopySelf([], &code) == errSecSuccess, let code,
              SecCodeCopyStaticCode(code, [], &statique) == errSecSuccess, let statique,
              SecCodeCopyDesignatedRequirement(statique, [], &exigence) == errSecSuccess
        else { return nil }
        return exigence
    }

    /// Faux pour une signature « ad hoc », qui change à chaque construction.
    static var parCertificat: Bool {
        var texte: CFString?
        guard let exigence, SecRequirementCopyString(exigence, [], &texte) == errSecSuccess else { return false }
        return (texte as String?)?.contains("certificate") == true
    }

    /// La nouvelle app doit porter la même signature que celle-ci, et le numéro annoncé :
    /// une ancienne version, bien signée, ne doit pas passer pour une nouvelle.
    static func accepte(_ app: URL, numero: Int) -> Bool {
        var nouvelle: SecStaticCode?
        let options = SecCSFlags(rawValue: kSecCSStrictValidate | kSecCSCheckAllArchitectures | kSecCSCheckNestedCode)
        guard let exigence,
              SecStaticCodeCreateWithPath(app as CFURL, [], &nouvelle) == errSecSuccess, let nouvelle,
              SecStaticCodeCheckValidity(nouvelle, options, exigence) == errSecSuccess,
              let plist = try? Data(contentsOf: app.appending(path: "Contents/Info.plist")),
              let infos = try? PropertyListSerialization.propertyList(from: plist, format: nil) as? [String: Any]
        else { return false }
        return infos["CFBundleVersion"] as? String == String(numero)
    }
}

/// Journal de diagnostic, sans nom de fichier ni contenu de capture.
enum Journal {
    private static let url = URL.libraryDirectory.appending(path: "Logs/Captures.log")

    static func ecrire(_ ligne: String) {
        let donnees = Data("\(Date().formatted(.iso8601)) \(ligne)\n".utf8)
        guard let fichier = try? FileHandle(forWritingTo: url) else {
            try? donnees.write(to: url)
            return
        }
        defer { try? fichier.close() }
        _ = try? fichier.seekToEnd()
        try? fichier.write(contentsOf: donnees)
    }
}
