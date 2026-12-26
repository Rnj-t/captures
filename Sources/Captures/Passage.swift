import AppKit
import Observation
import SwiftUI

/// Arrivée et départ animés d'un élément flottant. Durées et courbes de la maquette.
@MainActor
@Observable
final class Passage {
    enum Etape {
        case avant, visible
        /// Se range dans la capsule.
        case rangee
        /// S'efface sur place.
        case effacee

        var duree: Double {
            switch self {
            case .avant: 0
            case .visible: 0.5
            case .rangee: 0.3
            case .effacee: 0.24
            }
        }
    }

    fileprivate(set) var etape: Etape

    static var sansMouvement: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }

    init() { etape = Self.sansMouvement ? .visible : .avant }

    /// À appeler quand l'élément apparaît, s'il anime lui-même ses étapes.
    func montrer() { if etape == .avant { etape = .visible } }

    /// Joue la sortie, puis ferme le panneau. Il n'intercepte plus rien pendant ce temps.
    func quitter(_ sortie: Etape, panneau: PanneauVerre, termine: @escaping () -> Void) {
        panneau.ignoresMouseEvents = true
        let duree = Self.sansMouvement ? 0 : sortie.duree
        if duree > 0 { etape = sortie } else { panneau.orderOut(nil) }
        Task {
            if duree > 0 { try? await Task.sleep(for: .seconds(duree)) }
            panneau.close()
            termine()
        }
    }
}

extension View {
    /// `capsule` : centre de la capsule, dans le repère de l'élément.
    func passage(_ passage: Passage, capsule: UnitPoint, enHaut: Bool) -> some View {
        modifier(EffetPassage(passage: passage, capsule: capsule, enHaut: enHaut))
    }
}

private struct EffetPassage: ViewModifier {
    let passage: Passage
    let capsule: UnitPoint
    let enHaut: Bool

    private var echelle: CGSize {
        switch passage.etape {
        case .avant: CGSize(width: 0.72, height: 0.72)
        case .visible: CGSize(width: 1, height: 1)
        case .rangee: CGSize(width: 0.16, height: 0.12)
        case .effacee: CGSize(width: 0.88, height: 0.88)
        }
    }

    private var mouvement: Animation {
        switch passage.etape {
        case .avant, .visible: .timingCurve(0.2, 1.15, 0.32, 1, duration: Passage.Etape.visible.duree)
        case .rangee: .timingCurve(0.45, 0, 0.75, 0.35, duration: Passage.Etape.rangee.duree)
        case .effacee: .timingCurve(0.4, 0, 0.8, 0.4, duration: Passage.Etape.effacee.duree)
        }
    }

    /// Rangée, la carte reste visible jusqu'aux abords de la capsule.
    private var fondu: Animation {
        passage.etape == .rangee ? .easeIn(duration: 0.12).delay(0.18) : mouvement
    }

    func body(content: Content) -> some View {
        content
            .opacity(passage.etape == .visible ? 1 : 0)
            .animation(fondu, value: passage.etape)
            .scaleEffect(echelle, anchor: passage.etape == .effacee ? .center : capsule)
            .offset(y: passage.etape == .avant ? (enHaut ? -26 : 26) : 0)
            .animation(mouvement, value: passage.etape)
            .onAppear { passage.montrer() }
    }
}

/// Bouton rond, sans fond au repos, qui s'enfonce au clic.
struct BoutonRond: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { FondBouton(configuration: configuration) }
}

private struct FondBouton: View {
    let configuration: ButtonStyleConfiguration
    @State private var survole = false

    var body: some View {
        configuration.label
            .frame(minWidth: Mesures.bouton, minHeight: Mesures.bouton)
            .background(.primary.opacity(survole ? 0.14 : 0), in: .capsule)
            .contentShape(.capsule)
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.easeOut(duration: 0.15), value: survole)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
            .onHover { survole = $0 }
    }
}

/// Fait lire un texte par VoiceOver sans déplacer son curseur.
@MainActor
func annoncerVoiceOver(_ texte: String, depuis panneau: NSPanel) {
    NSAccessibility.post(element: panneau, notification: .announcementRequested, userInfo: [
        .announcement: texte, .priority: NSAccessibilityPriorityLevel.high.rawValue,
    ])
}
