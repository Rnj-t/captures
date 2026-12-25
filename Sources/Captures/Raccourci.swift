import CapturesCoeur
import Carbon.HIToolbox

/// Raccourci global. L'API Carbon est la seule qui ne demande aucune autorisation.
@MainActor
final class Raccourci {
    enum Touche: UInt32 {
        case capture = 1
        /// Échap, réservé le temps d'une carte ou d'une sélection : l'app n'a jamais le focus, donc pas le clavier.
        case echap = 2
    }

    private let choix: Touche
    private var combinaison: Combinaison
    private let action: () -> Void
    private var touche: EventHotKeyRef?
    private var ecoute: EventHandlerRef?

    /// L'écoute garde une référence sans la retenir : un raccourci vit aussi longtemps que l'app.
    init(
        _ choix: Touche, combinaison: Combinaison = Combinaison(code: kVK_Escape, modificateurs: 0, nom: "Échap"),
        action: @escaping () -> Void
    ) {
        self.choix = choix
        self.combinaison = combinaison
        self.action = action
        var evenement = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, evenement, donnees in
            guard let evenement, let donnees else { return OSStatus(eventNotHandledErr) }
            var recu = EventHotKeyID()
            GetEventParameter(
                evenement, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                nil, MemoryLayout<EventHotKeyID>.size, nil, &recu
            )
            let numero = recu.id
            let raccourci = Unmanaged<Raccourci>.fromOpaque(donnees).takeUnretainedValue()
            // Un autre raccourci de l'app, ou le même tenu par un autre élément : macOS passe à l'écoute suivante.
            let concerne = MainActor.assumeIsolated {
                guard raccourci.touche != nil, raccourci.choix.rawValue == numero else { return false }
                raccourci.action()
                return true
            }
            return concerne ? noErr : OSStatus(eventNotHandledErr)
        }, 1, &evenement, Unmanaged.passUnretained(self).toOpaque(), &ecoute)
    }

    @discardableResult
    func activer() -> Bool {
        guard touche == nil else { return true }
        let code = RegisterEventHotKey(
            UInt32(combinaison.code), UInt32(combinaison.modificateurs),
            EventHotKeyID(signature: OSType(0x4341_5054), id: choix.rawValue), GetApplicationEventTarget(), 0, &touche
        )
        if code != noErr { Journal.ecrire("raccourci \(choix.rawValue) refusé par macOS : \(code)") }
        return code == noErr
    }

    /// Essaie une autre combinaison. Refusée par macOS, l'ancienne reste en place.
    func changer(_ nouvelle: Combinaison) -> Bool {
        let ancienne = combinaison
        desactiver()
        combinaison = nouvelle
        if activer() { return true }
        combinaison = ancienne
        activer()
        return false
    }

    /// Vrai si macOS se sert déjà de cette combinaison. Il ne dit rien des raccourcis des autres apps.
    static func reserve(_ combinaison: Combinaison) -> Bool {
        var liste: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&liste) == noErr,
              let raccourcis = liste?.takeRetainedValue() as? [[String: Any]] else { return false }
        return raccourcis.contains {
            $0["kHISymbolicHotKeyEnabled"] as? Bool == true
                && $0["kHISymbolicHotKeyCode"] as? Int == combinaison.code
                && $0["kHISymbolicHotKeyModifiers"] as? Int == combinaison.modificateurs
        }
    }

    func desactiver() {
        guard let touche else { return }
        UnregisterEventHotKey(touche)
        self.touche = nil
    }
}
