import Carbon.HIToolbox

/// Raccourci global ⇧⌘2. L'API Carbon est la seule qui ne demande aucune autorisation.
/// Le choix du raccourci arrive avec CAP-17.
@MainActor
final class Raccourci {
    private let action: () -> Void
    private var touche: EventHotKeyRef?
    private var ecoute: EventHandlerRef?

    init(action: @escaping () -> Void) {
        self.action = action
        var evenement = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, donnees in
            guard let donnees else { return OSStatus(eventNotHandledErr) }
            let raccourci = Unmanaged<Raccourci>.fromOpaque(donnees).takeUnretainedValue()
            MainActor.assumeIsolated { raccourci.action() }
            return noErr
        }, 1, &evenement, Unmanaged.passUnretained(self).toOpaque(), &ecoute)
        let code = RegisterEventHotKey(
            UInt32(kVK_ANSI_2), UInt32(cmdKey | shiftKey),
            EventHotKeyID(signature: OSType(0x4341_5054), id: 1), GetApplicationEventTarget(), 0, &touche
        )
        if code != noErr { Journal.ecrire("raccourci refusé par macOS : \(code)") }
    }
}
