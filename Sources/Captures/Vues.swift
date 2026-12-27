import AppKit
import CapturesCoeur
import SwiftUI

/// Dimensions de la maquette, en points.
enum Mesures {
    static let ecart = Gabarit.ecart
    static let bouton = Carte.bouton
    /// Bouton de capture au repos : plus petit que la capsule, qui le recouvre.
    static let boutonCache: CGFloat = 24
    static let plateau = CGSize(width: 384, height: 572)
    /// Distance au bord de l'écran.
    static let marge: CGFloat = 20
    /// Bord transparent autour du verre, pour ne pas couper son ombre.
    static let ombre: CGFloat = 24
}

struct CapsuleVue: View {
    let modele: Modele
    let autorisation: Autorisation
    let capturer: () -> Void
    /// Types de capture proposés aussi par VoiceOver.
    let capturerEcran: () -> Void
    let capturerFenetre: () -> Void
    let reglages: () -> Void
    let basculer: () -> Void
    let glisser: () -> Void
    let deposer: () -> Void

    @Environment(\.accessibilityReduceMotion) private var sansAnimation
    @Environment(\.colorScheme) private var apparence

    private var gabarit: Gabarit { modele.gabarit }
    private var coteBouton: CGFloat { modele.reduite ? Mesures.boutonCache : gabarit.bouton }
    private var retrait: CGFloat { modele.reduite ? (gabarit.hauteur - coteBouton) / 2 : 0 }

    var body: some View {
        // Dans un même conteneur, les deux verres se rejoignent comme deux gouttes.
        GlassEffectContainer(spacing: Mesures.ecart) {
            // Le bouton ne disparaît jamais : au repos, il est caché dans la capsule. Ajouté à l'ouverture, il serait
            // trop loin d'elle pour que macOS les joigne, et apparaîtrait en fondu au lieu d'en sortir.
            HStack(spacing: modele.reduite ? -Mesures.boutonCache : Mesures.ecart) {
                Button(action: capturer) {
                    Image(systemName: "plus.viewfinder")
                        .font(.system(size: 20, weight: .medium))
                        .scaleEffect(modele.reduite ? 0.5 : 1)
                        .blur(radius: modele.reduite ? 6 : 0)
                        .opacity(modele.reduite ? 0 : 1)
                        .frame(width: coteBouton, height: coteBouton)
                        .contentShape(.circle)
                }
                .help(autorisation.accordee ? "Zone personnalisée (\(Preferences.partagees.raccourci.texte))"
                    : autorisation.estCoupee ? "Rétablir l'accès à l'écran" : "Autoriser la capture d'écran")
                .accessibilityLabel(autorisation.accordee ? "Nouvelle capture"
                    : autorisation.estCoupee ? "Nouvelle capture, accès à rétablir" : "Nouvelle capture, à autoriser")
                .accessibilityActions {
                    if autorisation.accordee {
                        Button("Capturer l'écran", action: capturerEcran)
                        Button("Capturer une fenêtre", action: capturerFenetre)
                    }
                }
                .glassEffect(.teinte(apparence).interactive(), in: .capsule)
                .opacity(modele.boutonAgrandi ? 0 : 1)
                // Vers le milieu de la capsule, qu'elle soit rangée à droite ou à gauche de l'écran.
                .padding(.leading, retrait)
                .padding(.trailing, -retrait)
                .allowsHitTesting(!modele.reduite)
                .accessibilityHidden(modele.reduite)

                Button(action: basculer) {
                    contenu
                        .environment(\.layoutDirection, .leftToRight)
                        .frame(width: gabarit.capsule, height: gabarit.hauteur)
                        .clipShape(.capsule) // Pendant l'ouverture, la flèche déborderait du verre.
                        .contentShape(.capsule)
                }
                .accessibilityLabel(modele.plateauOuvert ? "Fermer le plateau" : "Ouvrir le plateau")
                .accessibilityValue(modele.nombre == 0 ? "Aucune capture" : modele.nombre == 1 ? "1 capture" : "\(modele.nombre) captures")
                .glassEffect(.teinte(apparence).interactive(), in: .capsule)
            }
            // Le bouton reste du côté de l'intérieur de l'écran, où il a la place de se développer.
            .environment(\.layoutDirection, modele.coin.estAGauche ? .rightToLeft : .leftToRight)
        }
        // Hors du conteneur : à l'intérieur, le verre passerait par-dessus le repère.
        .overlay(alignment: modele.coin.estAGauche ? .topTrailing : .topLeading) {
            if !autorisation.accordee {
                Image(systemName: "exclamationmark.circle.fill")
                    .font(.system(size: modele.reduite ? 13 : 18))
                    .foregroundStyle(.white, .red)
                    .frame(
                        width: modele.reduite ? gabarit.capsule : gabarit.bouton,
                        height: gabarit.hauteur, alignment: .topTrailing
                    )
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(.plain)
        .highPriorityGesture(
            DragGesture(minimumDistance: 4, coordinateSpace: .global)
                .onChanged { _ in glisser() }
                .onEnded { _ in deposer() }
        )
        .contextMenu {
            Button("Réglages", action: reglages)
            Divider()
            Button("Quitter Captures") { NSApplication.shared.terminate(nil) }
        }
        .padding(Mesures.ombre)
        // Pendant les animations, la fenêtre est plus grande que le verre : il reste dans son coin.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: Alignment(
            horizontal: modele.coin.estAGauche ? .leading : .trailing,
            vertical: modele.coin.estEnHaut ? .top : .bottom
        ))
    }

    @ViewBuilder private var contenu: some View {
        if modele.nombre == 0 {
            Image(systemName: "photo.on.rectangle")
                .font(.system(size: modele.reduite ? 13 : 19, weight: .medium))
                .transition(apparition(.scale(scale: 0.5), delai: 0))
        } else {
            HStack(spacing: modele.reduite ? 7 : 11) {
                PileVignettes(vignettes: modele.vignettes, reduite: modele.reduite)
                    .transition(apparition(.scale(scale: 0.4), delai: 0.1))
                Text(modele.nombre > 999 ? "999+" : "\(modele.nombre)")
                    .font(.system(size: modele.reduite ? 13 : 15, weight: .semibold))
                    .monospacedDigit()
                    .fixedSize()
                    .contentTransition(.numericText())
                    .transition(apparition(.offset(x: -6), delai: 0.24))
                if !modele.reduite {
                    Image(systemName: "chevron.up")
                        .font(.system(size: 11, weight: .semibold))
                        .rotationEffect(.degrees(modele.plateauOuvert != modele.coin.estEnHaut ? 180 : 0))
                        .transition(.opacity)
                }
            }
        }
    }

    /// Arrive après `delai`, disparaît tout de suite. Sans mouvement si macOS le demande.
    private func apparition(_ mouvement: AnyTransition, delai: Double) -> AnyTransition {
        guard !sansAnimation else { return .identity }
        return .asymmetric(
            insertion: mouvement.combined(with: .opacity).animation(.snappy(duration: 0.3).delay(delai)),
            removal: .opacity.animation(.easeOut(duration: 0.15))
        )
    }
}

/// Les trois dernières captures, la plus récente au-dessus. Au repos, elles se resserrent en une seule.
private struct PileVignettes: View {
    let vignettes: [Vignette]
    let reduite: Bool

    private var largeur: CGFloat { reduite ? 20 : 34 + 10 * CGFloat(max(0, vignettes.count - 1)) }

    var body: some View {
        ZStack {
            if vignettes.isEmpty {
                Image(systemName: "photo.on.rectangle").font(.system(size: reduite ? 13 : 18))
            }
            ForEach(Array(vignettes.enumerated().reversed()), id: \.element.id) { rang, vignette in
                let place = reduite ? 0 : CGFloat(vignettes.count - 1) / 2 - CGFloat(rang)
                Image(decorative: vignette.image, scale: 2)
                    .resizable()
                    .scaledToFill()
                    .frame(width: reduite ? 20 : 34, height: reduite ? 20 : 30)
                    .clipShape(.rect(cornerRadius: reduite ? 5 : 7))
                    .overlay(
                        RoundedRectangle(cornerRadius: reduite ? 5 : 7)
                            .strokeBorder(.white.opacity(0.85), lineWidth: reduite ? 1 : 1.5)
                    )
                    .rotationEffect(.degrees(Double(place) * 5))
                    .offset(x: place * 10)
            }
        }
        .frame(width: largeur, height: reduite ? 20 : 40)
    }
}
