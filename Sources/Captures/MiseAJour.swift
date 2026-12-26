import AppKit
import CapturesCoeur
import CryptoKit
import Observation

/// Cherche les versions publiées sur GitHub, les vérifie, puis remplace l'app quand elle ne sert pas.
/// Méthode reprise de Presse-papiers (Rnj-t/presse-papiers-macos).
@MainActor
@Observable
final class MiseAJour {
    enum Etat: Equatable {
        case attente, recherche, aJour, prete(String), echec(String)
    }

    private struct Echec: Error { let message: String }

    private(set) var etat = Etat.attente
    /// Faux tant qu'un redémarrage gênerait.
    @ObservationIgnored var peutRedemarrer: () -> Bool = { true }

    @ObservationIgnored private var arretee = false
    @ObservationIgnored private var prete: (app: URL, numero: Int)?
    @ObservationIgnored private var planification: NSBackgroundActivityScheduler?
    @ObservationIgnored private let dossier = URL.applicationSupportDirectory
        .appending(path: "Captures/mises-a-jour", directoryHint: .isDirectory)

    static let version = info("CFBundleShortVersionString") ?? "?"
    static let numero = info("CFBundleVersion").flatMap(Int.init) ?? 0
    private static func info(_ cle: String) -> String? { Bundle.main.object(forInfoDictionaryKey: cle) as? String }

    /// Une app construite à la main, sans le certificat des versions publiées, ne se met pas à jour.
    let possible = Signature.parCertificat

    /// La version en cours, et ce qu'on sait d'elle.
    var situation: String {
        let version = "\(Self.version) (\(Self.numero))"
        return etat == .aJour ? "\(version), à jour" : version
    }

    var echec: String? {
        if case .echec(let message) = etat { message } else { nil }
    }

    /// Bouton des réglages : toujours ce qu'un clic va faire, pour ne pas confondre avec un état.
    var commande: String {
        switch etat {
        case .attente, .aJour, .echec: "Rechercher une mise à jour"
        case .recherche: "Recherche en cours…"
        case .prete(let version): "Installer la version \(version)"
        }
    }

    /// macOS choisit le bon moment, environ toutes les six heures : aucun minuteur dans l'app.
    func demarrer() {
        guard possible else { return }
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
        prete = nil
    }

    func chercher() {
        guard possible, !arretee, etat != .recherche else { return }
        if prete != nil { return installerSiPossible() }
        etat = .recherche
        Task {
            do {
                guard let trouvee = try await telecharger() else {
                    etat = .aJour
                    return
                }
                prete = (trouvee.app, trouvee.version.numero)
                etat = .prete("\(trouvee.version.version) (\(trouvee.version.numero))")
                Journal.ecrire("mise à jour prête : \(trouvee.version.numero)")
                installerSiPossible()
            } catch {
                let message = (error as? Echec)?.message ?? "GitHub ne répond pas"
                etat = .echec(message)
                Journal.ecrire("mise à jour : \(message)")
            }
        }
    }

    // MARK: Téléchargement

    private func telecharger() async throws -> (app: URL, version: VersionPubliee)? {
        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        var requete = URLRequest(url: URL(string: "https://api.github.com/repos/Rnj-t/captures/releases/latest")!)
        requete.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let (donnees, reponse) = try await session.data(for: requete)
        let code = (reponse as? HTTPURLResponse)?.statusCode ?? 0
        let version: VersionPubliee
        switch ReponseGitHub(code: code, donnees: donnees) {
        case .aucuneVersion: return nil
        case .version(let publiee): version = publiee
        case .echec(let message):
            Journal.ecrire("mise à jour : GitHub a répondu \(code)")
            throw Echec(message: message)
        }
        // Le script de remplacement écrit ici le numéro d'une version qui n'a pas démarré.
        let refusee = (try? String(contentsOf: dossier.appending(path: "refusee"), encoding: .utf8))
            .flatMap { Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
        guard version.estUtile(actuelle: Self.numero, refusee: refusee) else { return nil }

        // Une app ouverte depuis Téléchargements tourne parfois dans une copie en lecture seule.
        let actuelle = Bundle.main.bundleURL
        guard [actuelle, actuelle.deletingLastPathComponent()].allSatisfy({
            FileManager.default.isWritableFile(atPath: $0.path(percentEncoded: false))
        }) else { throw Echec(message: "Placez Captures dans Applications pour la mettre à jour") }

        let (zip, reponseFichier) = try await session.download(from: version.fichier)
        defer { try? FileManager.default.removeItem(at: zip) }
        guard (reponseFichier as? HTTPURLResponse)?.statusCode == 200 else {
            throw Echec(message: "Le téléchargement a échoué")
        }
        let app = try await Self.preparer(zip, version: version, dans: dossier.appending(path: "nouvelle"))
        return (app, version)
    }

    @concurrent
    private nonisolated static func preparer(_ zip: URL, version: VersionPubliee, dans travail: URL) async throws -> URL {
        let empreinte = SHA256.hash(data: try Data(contentsOf: zip)).map { String(format: "%02x", $0) }.joined()
        guard empreinte == version.empreinte else { throw Echec(message: "Le fichier téléchargé est abîmé") }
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
            throw Echec(message: "Mise à jour refusée : signature différente")
        }
        return app
    }

    // MARK: Remplacement

    /// Un script prend le relais : il attend la fermeture, remplace l'app, la relance,
    /// et remet l'ancienne si la nouvelle ne démarre pas.
    func installerSiPossible() {
        guard !arretee, let nouvelle = prete, peutRedemarrer() else { return }
        prete = nil
        // Vérifiée de nouveau : le fichier a pu attendre longtemps sur le disque.
        guard Signature.accepte(nouvelle.app, numero: nouvelle.numero) else {
            etat = .echec("Mise à jour refusée : signature différente")
            return
        }
        do {
            try remplacer(par: nouvelle.app, numero: nouvelle.numero)
            NSApplication.shared.terminate(nil)
        } catch {
            etat = .echec("L'installation a échoué")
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
