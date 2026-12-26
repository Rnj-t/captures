import AppKit
import CapturesCoeur
import Observation

/// Range les images reçues par AirDrop. macOS ne les donne pas directement à l'app : elle surveille Téléchargements.
@MainActor
@Observable
final class Reception {
    private(set) var active: Bool
    /// macOS n'a pas donné accès à Téléchargements.
    private(set) var refusee = false
    /// Vrai pendant qu'un envoi arrive : l'app ne doit pas redémarrer.
    var enCours: Bool { rangement != nil }

    /// Faux tant que la carte gênerait, par exemple pendant une visée.
    @ObservationIgnored var peutRanger: () -> Bool = { true }
    @ObservationIgnored var destination: () -> URL = { .picturesDirectory }
    @ObservationIgnored var annoncer: ([AirDrop.Recue]) -> Void = { _ in }
    @ObservationIgnored var echouer: () -> Void = {}

    /// `-dossierAirDrop` remplace Téléchargements pendant les essais.
    @ObservationIgnored private let dossier = UserDefaults.standard.string(forKey: "dossierAirDrop")
        .map { URL(filePath: $0, directoryHint: .isDirectory) } ?? .downloadsDirectory
    @ObservationIgnored private var source: (any DispatchSourceFileSystemObject)?
    private var rangement: Task<Void, Never>?
    @ObservationIgnored private var aRevoir = false
    @ObservationIgnored private var echecSignale = false

    /// Les images reçues avant l'activation restent où elles sont.
    private static let cle = "airdropDepuis"
    private var depuis: Date { Date(timeIntervalSince1970: UserDefaults.standard.double(forKey: Self.cle)) }

    init() { active = UserDefaults.standard.double(forKey: Self.cle) > 0 }

    func activer() async {
        // La marque de macOS est à la seconde près.
        UserDefaults.standard.set(Date.now.timeIntervalSince1970.rounded(.down), forKey: Self.cle)
        active = true
        await demarrer()
    }

    func desactiver() {
        UserDefaults.standard.removeObject(forKey: Self.cle)
        active = false
        refusee = false
        arreter()
    }

    /// macOS pose sa question à la première lecture du dossier.
    func demarrer() async {
        guard active, source == nil else { return }
        do {
            _ = try await Self.lire(dossier, depuis: depuis)
        } catch {
            if !refusee { journaliser("réception AirDrop", error) }
            refusee = true
            return
        }
        guard active, source == nil else { return }
        refusee = false
        let descripteur = open(dossier.path(percentEncoded: false), O_EVTONLY)
        guard descripteur >= 0 else { return refusee = true }
        let nouvelle = DispatchSource.makeFileSystemObjectSource(fileDescriptor: descripteur, eventMask: .write, queue: .main)
        nouvelle.setEventHandler { [weak self] in
            MainActor.assumeIsolated { self?.regarder() }
        }
        nouvelle.setCancelHandler { close(descripteur) }
        nouvelle.resume()
        source = nouvelle
        regarder()
    }

    func arreter() {
        source?.cancel()
        source = nil
        rangement?.cancel()
        rangement = nil
    }

    private func regarder() {
        aRevoir = true
        guard rangement == nil else { return }
        rangement = Task { [weak self] in
            await self?.attendreEtRanger()
            guard !Task.isCancelled else { return }
            self?.rangement = nil
        }
    }

    /// Une image n'est déplacée que si rien n'a changé pendant une seconde : tout l'envoi part alors ensemble.
    private func attendreEtRanger() async {
        var avant: [AirDrop.Candidate] = []
        var immobile = 0
        var vides = 0
        while !Task.isCancelled {
            if aRevoir { vides = 0 }
            aRevoir = false
            guard let vues = try? await Self.lire(dossier, depuis: depuis), !Task.isCancelled else { return }
            if vues.isEmpty {
                // La marque peut être posée après la création du fichier, sans nouvel événement : on regarde encore 5 secondes.
                vides += 1
                if vides > 5, !aRevoir { return }
                avant = []
                try? await Task.sleep(for: .seconds(1))
                continue
            }
            vides = 0
            if vues != avant {
                immobile = 0
            } else if peutRanger() {
                let pretes = vues.filter(\.lisible)
                if !pretes.isEmpty {
                    let recues = await Self.ranger(pretes, dans: destination())
                    if !recues.isEmpty { annoncer(recues) }
                    if recues.count < pretes.count { signaler(pretes.count - recues.count) }
                }
                // Une image illisible est peut-être encore en train d'arriver : on l'attend un peu.
                immobile += 1
                if !aRevoir, pretes.count == vues.count || immobile > 30 { return }
            }
            avant = vues
            try? await Task.sleep(for: .seconds(1))
        }
    }

    private func signaler(_ restees: Int) {
        Journal.ecrire("réception AirDrop : \(restees) image(s) non rangée(s)")
        guard !echecSignale else { return }
        echecSignale = true
        echouer()
    }

    @concurrent
    private nonisolated static func lire(_ dossier: URL, depuis: Date) async throws -> [AirDrop.Candidate] {
        try AirDrop.candidates(dans: dossier, depuis: depuis)
    }

    @concurrent
    private nonisolated static func ranger(_ images: [AirDrop.Candidate], dans dossier: URL) async -> [AirDrop.Recue] {
        AirDrop.ranger(images, dans: dossier)
    }

    static func ouvrirReglagesSysteme() {
        guard let page = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_FilesAndFolders") else { return }
        NSWorkspace.shared.open(page)
    }
}
