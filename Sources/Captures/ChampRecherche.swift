import AppKit
import SwiftUI

/// Champ de saisie du plateau. Le plateau ne prend le clavier qu'au clic dans ce champ.
struct ChampRecherche: NSViewRepresentable {
    @Binding var texte: String
    let invite: String
    let nom: String
    /// Augmente quand un clic à côté du texte doit ouvrir la saisie.
    let demande: Int

    func makeCoordinator() -> Suivi { Suivi($texte, demande: demande) }

    func makeNSView(context: Context) -> Champ {
        let champ = Champ()
        champ.isBordered = false
        champ.drawsBackground = false
        champ.focusRingType = .none
        champ.font = .systemFont(ofSize: 14)
        champ.placeholderString = invite
        champ.cell?.usesSingleLineMode = true
        champ.cell?.isScrollable = true
        champ.setAccessibilityLabel(nom)
        champ.setAccessibilitySubrole(.searchField)
        champ.delegate = context.coordinator
        champ.setContentHuggingPriority(.defaultLow, for: .horizontal)
        champ.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return champ
    }

    func updateNSView(_ champ: Champ, context: Context) {
        context.coordinator.texte = $texte
        if champ.stringValue != texte { champ.stringValue = texte }
        guard context.coordinator.demande != demande else { return }
        context.coordinator.demande = demande
        champ.saisir()
    }

    @MainActor
    final class Suivi: NSObject, NSTextFieldDelegate {
        var texte: Binding<String>
        var demande: Int
        init(_ texte: Binding<String>, demande: Int) {
            self.texte = texte
            self.demande = demande
        }

        func controlTextDidChange(_ notification: Notification) {
            guard let champ = notification.object as? NSTextField else { return }
            texte.wrappedValue = champ.stringValue
        }
    }

    final class Champ: NSTextField {
        /// Sinon, macOS y place le curseur dès l'ouverture du plateau, sans que l'app ait le clavier.
        override var acceptsFirstResponder: Bool { window?.isKeyWindow ?? false }

        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

        override func mouseDown(with event: NSEvent) {
            (window as? PanneauVerre)?.prendreClavier()
            super.mouseDown(with: event)
        }

        /// VoiceOver entre dans le champ sans cliquer.
        override func setAccessibilityFocused(_ focalise: Bool) {
            if focalise { saisir() }
            super.setAccessibilityFocused(focalise)
        }

        func saisir() {
            (window as? PanneauVerre)?.prendreClavier()
            window?.makeFirstResponder(self)
        }

        /// L'app n'a pas de menu Édition, qui porte d'habitude ces raccourcis.
        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            guard currentEditor() != nil,
                  event.modifierFlags.intersection([.command, .option, .control, .shift]) == .command else {
                return super.performKeyEquivalent(with: event)
            }
            let action: Selector? = switch event.charactersIgnoringModifiers {
            case "a": #selector(NSText.selectAll(_:))
            case "c": #selector(NSText.copy(_:))
            case "v": #selector(NSText.paste(_:))
            case "x": #selector(NSText.cut(_:))
            default: nil
            }
            guard let action else { return super.performKeyEquivalent(with: event) }
            return NSApp.sendAction(action, to: currentEditor(), from: self)
        }
    }
}
