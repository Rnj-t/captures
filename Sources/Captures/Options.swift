import AppKit
import CapturesCoeur
import SwiftUI

/// Bouton + développé : Écran et Fenêtre, dans la disposition choisie. Il a son propre panneau, pour que la capsule garde sa taille.
@MainActor
final class OptionsControleur {
    private let modele: Modele
    private let ecran: () -> Void
    private let fenetre: () -> Void
    private let zone: () -> Void
    private var ouvert: (panneau: PanneauVerre, etat: EtatOptions)?
    /// Choix du moniteur, quand il a remplacé les options.
    private var choix: ChoixEcran?
    /// Réservé le temps de ce choix : le reste du temps, Échap va à l'app active.
    private lazy var echap = Raccourci(.echap) { [weak self] in self?.fermer() }
    var estOuvert: Bool { ouvert != nil }
    /// Cadre visible des options, sans la marge de l'ombre.
    var cadre: NSRect { ouvert?.panneau.frame.insetBy(dx: Mesures.ombre, dy: Mesures.ombre) ?? .null }

    init(modele: Modele, ecran: @escaping () -> Void, fenetre: @escaping () -> Void, zone: @escaping () -> Void) {
        self.modele = modele
        self.ecran = ecran
        self.fenetre = fenetre
        self.zone = zone
    }

    func ouvrir(_ deploiement: Deploiement, bouton: NSRect) {
        fermer(anime: false)
        let etat = EtatOptions()
        let vue = OptionsVue(etat: etat, deploiement: deploiement, coin: modele.coin, ecran: ecran, fenetre: fenetre, zone: zone)
        let taille = deploiement.taille ?? {
            let mesure = NSHostingController(rootView: vue).sizeThatFits(in: CGSize(width: 600, height: 400))
            return CGSize(width: mesure.width - 2 * Mesures.ombre, height: mesure.height - 2 * Mesures.ombre)
        }()
        montrer(vue, etat, cadre: deploiement.cadre(taille: taille, bouton: bouton, coin: modele.coin, ecart: Mesures.ecart))
        modele.boutonAgrandi = deploiement.agranditLeBouton
        developper(etat)
    }

    /// Remplace les options par une rangée de moniteurs, la même dans les trois dispositions.
    func demanderEcran(bouton: NSRect, capturer: @escaping (NSScreen) -> Void) {
        fermer(anime: false)
        let etat = EtatOptions(), choix = ChoixEcran(NSScreen.screens), ouverture = ContinuousClock.now
        self.choix = choix
        let vue = ChoixEcranVue(etat: etat, choix: choix, coin: modele.coin) { ecran in
            // Le second clic d'un double-clic sur « Écran » tomberait sur une miniature.
            if ContinuousClock.now - ouverture > .milliseconds(300) { capturer(ecran) }
        }
        let panneau = montrer(vue, etat, cadre: Deploiement.pastilles.cadre(
            taille: ChoixEcranVue.taille(choix), bouton: bouton, coin: modele.coin, ecart: Mesures.ecart
        ))
        echap.activer()
        developper(etat)
        annoncerVoiceOver("Quel écran ?", depuis: panneau)
    }

    @discardableResult
    private func montrer(_ vue: some View, _ etat: EtatOptions, cadre: NSRect) -> PanneauVerre {
        let panneau = PanneauVerre(contenu: vue)
        ouvert = (panneau, etat)
        panneau.placer(cadre)
        panneau.orderFrontRegardless()
        return panneau
    }

    private func developper(_ etat: EtatOptions) {
        guard !Passage.sansMouvement else { return etat.developpe = true }
        // Au tour suivant : la première image montre le bouton encore replié, d'où part l'animation.
        DispatchQueue.main.async { withAnimation(.snappy(duration: 0.42)) { etat.developpe = true } }
    }

    func fermer(anime: Bool = true) {
        guard let (panneau, etat) = ouvert else { return }
        ouvert = nil
        if let choix {
            choix.fermer()
            echap.desactiver()
            self.choix = nil
        }
        panneau.ignoresMouseEvents = true
        guard anime, !Passage.sansMouvement else {
            modele.boutonAgrandi = false
            panneau.orderOut(nil)
            return panneau.close()
        }
        withAnimation(.snappy(duration: 0.24)) { etat.developpe = false }
        Task {
            try? await Task.sleep(for: .milliseconds(300))
            // Rouvert entre-temps, le bouton appartient déjà à un autre panneau.
            if ouvert == nil { modele.boutonAgrandi = false }
            panneau.close()
        }
    }
}

@MainActor
@Observable
final class EtatOptions {
    var developpe = false
}

private struct OptionsVue: View {
    let etat: EtatOptions
    let deploiement: Deploiement
    let coin: Coin
    let ecran: () -> Void
    let fenetre: () -> Void
    let zone: () -> Void
    @Environment(\.colorScheme) private var apparence

    var body: some View {
        Group {
            switch deploiement {
            case .pastilles: pastilles
            case .ligne: ligne
            case .colonne: colonne
            }
        }
        // À gauche de l'écran, tout est inversé.
        .environment(\.layoutDirection, coin.estAGauche ? .rightToLeft : .leftToRight)
        .buttonStyle(.plain)
        .padding(Mesures.ombre)
    }

    // MARK: Pastilles

    private var pastilles: some View {
        VStack(alignment: .trailing, spacing: 8) {
            if coin.estEnHaut {
                pastille("Fenêtre", "macwindow", fenetre)
                pastille("Écran", "display", ecran)
            } else {
                pastille("Écran", "display", ecran)
                pastille("Fenêtre", "macwindow", fenetre)
            }
        }
        .fixedSize()
        .scaleEffect(etat.developpe ? 1 : 0.4, anchor: UnitPoint(x: coin.estAGauche ? 0 : 1, y: coin.estEnHaut ? 0 : 1))
        .opacity(etat.developpe ? 1 : 0)
    }

    private func pastille(_ nom: String, _ picto: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Text(nom).font(.system(size: 13, weight: .semibold))
                Image(systemName: picto).font(.system(size: 16, weight: .medium))
            }
            .padding(.horizontal, 18)
            .frame(height: 48)
            .contentShape(.capsule)
        }
        .accessibilityLabel("Capturer : \(nom)")
        .glassEffect(.teinte(apparence).interactive(), in: .capsule)
    }

    // MARK: Bouton agrandi

    private var ligne: some View {
        HStack(spacing: 0) {
            HStack(spacing: 2) {
                option("Écran", "display", largeur: 60, hauteur: 48, police: 13, ecran)
                option("Fenêtre", "macwindow", largeur: 60, hauteur: 48, police: 13, fenetre)
                separateur.frame(width: 1, height: 24)
            }
            .frame(width: 133)
            .opacity(etat.developpe ? 1 : 0)
            plus
        }
        .modifier(BoutonAgrandi(taille: Deploiement.ligne.taille!, developpe: etat.developpe, ancrage: .trailing))
    }

    private var colonne: some View {
        VStack(spacing: 0) {
            if coin.estEnHaut {
                plus
                VStack(spacing: 2) {
                    separateur.frame(width: 24, height: 1)
                    option("Fenêtre", "macwindow", largeur: 52, hauteur: 54, police: 11, fenetre)
                    option("Écran", "display", largeur: 52, hauteur: 54, police: 11, ecran)
                }
                .frame(height: 121)
                .opacity(etat.developpe ? 1 : 0)
            } else {
                VStack(spacing: 2) {
                    option("Écran", "display", largeur: 52, hauteur: 54, police: 11, ecran)
                    option("Fenêtre", "macwindow", largeur: 52, hauteur: 54, police: 11, fenetre)
                    separateur.frame(width: 24, height: 1)
                }
                .frame(height: 121)
                .opacity(etat.developpe ? 1 : 0)
                plus
            }
        }
        .modifier(BoutonAgrandi(
            taille: Deploiement.colonne.taille!, developpe: etat.developpe, ancrage: coin.estEnHaut ? .top : .bottom
        ))
    }

    private var separateur: some View { Rectangle().fill(.primary.opacity(0.2)) }

    private var plus: some View {
        Button(action: zone) {
            Image(systemName: "plus.viewfinder")
                .font(.system(size: 20, weight: .medium))
                .frame(width: 48, height: 48)
        }
        .buttonStyle(BoutonRond())
        .help("Zone personnalisée (\(Preferences.partagees.raccourci.texte))")
        .accessibilityLabel("Capturer : Zone personnalisée")
        .frame(width: 56, height: 56)
    }

    private func option(
        _ nom: String, _ picto: String, largeur: CGFloat, hauteur: CGFloat, police: CGFloat, _ action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 2) {
                Image(systemName: picto).font(.system(size: 16, weight: .medium)).frame(height: 20)
                Text(nom).font(.system(size: police, weight: .semibold)).fixedSize()
            }
            .frame(width: largeur, height: hauteur)
        }
        .buttonStyle(BoutonRond())
        .accessibilityLabel("Capturer : \(nom)")
    }
}

/// Verre qui passe du rond de 56 points au bouton développé, sans que le + bouge.
private struct BoutonAgrandi: ViewModifier {
    let taille: CGSize
    let developpe: Bool
    let ancrage: Alignment
    @Environment(\.colorScheme) private var apparence

    func body(content: Content) -> some View {
        content
            .frame(width: taille.width, height: taille.height)
            .frame(width: developpe ? taille.width : 56, height: developpe ? taille.height : 56, alignment: ancrage)
            .clipShape(.capsule)
            .glassEffect(.teinte(apparence), in: .capsule)
            .frame(width: taille.width, height: taille.height, alignment: ancrage)
    }
}
