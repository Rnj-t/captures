import Carbon.HIToolbox

/// Raccourci global. L'API Carbon est la seule qui ne demande aucune autorisation.
@MainActor
final class Raccourci {
    enum Touche: UInt32 {
        /// ⇧⌘2. Le choix du raccourci arrive avec CAP-17.
        case capture = 1
        /// Échap, réservé le temps d'une carte ou d'une sélection : l'app n'a jamais le focus, donc pas le clavier.
        case echap = 2

        var code: Int { self == .capture ? kVK_ANSI_2 : kVK_Escape }
        var modificateurs: Int { self == .capture ? cmdKey | shiftKey : 0 }
    }

    private let choix: Touche
    private let action: () -> Void
    private var touche: EventHotKeyRef?
    private var ecoute: EventHandlerRef?

    /// L'écoute garde une référence sans la retenir : un raccourci vit aussi longtemps que l'app.
    init(_ choix: Touche, action: @escaping () -> Void) {
        self.choix = choix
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

    func activer() {
        guard touche == nil else { return }
        let code = RegisterEventHotKey(
            UInt32(choix.code), UInt32(choix.modificateurs),
            EventHotKeyID(signature: OSType(0x4341_5054), id: choix.rawValue), GetApplicationEventTarget(), 0, &touche
        )
        if code != noErr { Journal.ecrire("raccourci \(choix.rawValue) refusé par macOS : \(code)") }
    }

    func desactiver() {
        guard let touche else { return }
        UnregisterEventHotKey(touche)
        self.touche = nil
    }
}
