import CapturesCoeur
import Foundation
import Observation

/// État affiché par la capsule. Le dossier est suivi par événements, sans minuteur.
@MainActor
@Observable
final class Modele {
    private(set) var nombre = 0
    private(set) var vignettes: [Vignette] = []
    var plateauOuvert = false
    var coin: Coin {
        didSet { UserDefaults.standard.set(coin.rawValue, forKey: "coin") }
    }

    @ObservationIgnored private let dossier: URL
    @ObservationIgnored private var source: (any DispatchSourceFileSystemObject)?
    @ObservationIgnored private var lecture: Task<Void, Never>?

    init() {
        let reglages = UserDefaults.standard
        coin = reglages.string(forKey: "coin").flatMap(Coin.init) ?? .basDroite
        // Le choix du dossier arrive avec OTOP-171. D'ici là : Images/Captures.
        dossier = reglages.string(forKey: "dossier").map { URL(filePath: $0, directoryHint: .isDirectory) }
            ?? .picturesDirectory.appending(path: "Captures", directoryHint: .isDirectory)
    }

    func surveiller() {
        source?.cancel()
        source = nil
        // Tant que le dossier n'existe pas, on attend sa création dans le dossier parent.
        var descripteur = open(dossier.path(percentEncoded: false), O_EVTONLY)
        if descripteur < 0 {
            descripteur = open(dossier.deletingLastPathComponent().path(percentEncoded: false), O_EVTONLY)
        }
        if descripteur >= 0 {
            let fichier = descripteur
            let nouvelle = DispatchSource.makeFileSystemObjectSource(
                fileDescriptor: fichier, eventMask: [.write, .delete, .rename], queue: .main
            )
            nouvelle.setEventHandler { [weak self] in
                MainActor.assumeIsolated { self?.surveiller() }
            }
            nouvelle.setCancelHandler { close(fichier) }
            nouvelle.resume()
            source = nouvelle
        }
        relire()
    }

    private func relire() {
        lecture?.cancel()
        lecture = Task { [dossier] in
            let (inventaire, vignettes) = await Self.charger(dossier)
            guard !Task.isCancelled else { return }
            nombre = inventaire.nombre
            self.vignettes = vignettes
        }
    }

    @concurrent
    private nonisolated static func charger(_ dossier: URL) async -> (Inventaire, [Vignette]) {
        let inventaire = Inventaire.lire(dossier)
        return (inventaire, inventaire.recentes.compactMap { Vignette($0, cote: 96) })
    }
}
