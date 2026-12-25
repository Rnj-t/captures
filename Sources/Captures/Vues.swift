import AppKit
import CapturesCoeur
import SwiftUI

/// Dimensions de la maquette, en points.
enum Mesures {
    static let hauteur: CGFloat = 56
    static let ecart: CGFloat = 10
    static let compteur: CGFloat = 142
    static let capsule = CGSize(width: hauteur + ecart + compteur, height: hauteur)
    static let plateau = CGSize(width: 384, height: 572)
    /// Distance au bord de l'écran.
    static let marge: CGFloat = 20
    /// Bord transparent autour du verre, pour ne pas couper son ombre.
    static let ombre: CGFloat = 24
}

struct CapsuleVue: View {
    let modele: Modele
    let miseAJour: MiseAJour
    let autorisation: Autorisation
    let capturer: () -> Void
    let basculer: () -> Void
    let glisser: () -> Void
    let deposer: () -> Void

    var body: some View {
        GlassEffectContainer {
            HStack(spacing: Mesures.ecart) {
                // La capture arrive avec CAP-4.
                Button(action: capturer) {
                    Image(systemName: "plus.viewfinder")
                        .font(.system(size: 20, weight: .medium))
                        .frame(width: Mesures.hauteur, height: Mesures.hauteur)
                        .contentShape(.circle)
                }
                .disabled(autorisation.accordee)
                .help(autorisation.accordee ? "La capture arrive dans une prochaine version" : "Autoriser la capture d'écran")
                .accessibilityLabel(autorisation.accordee ? "Nouvelle capture" : "Nouvelle capture, à autoriser")
                .glassEffect(.regular.interactive(), in: .circle)
                .overlay(alignment: .topTrailing) {
                    if !autorisation.accordee {
                        Image(systemName: "exclamationmark.circle.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(.white, .red)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }

                Button(action: basculer) {
                    HStack(spacing: 8) {
                        PileVignettes(vignettes: modele.vignettes)
                        Text(modele.nombre > 999 ? "999+" : "\(modele.nombre)")
                            .font(.system(size: 15, weight: .semibold))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                        Image(systemName: "chevron.up")
                            .font(.system(size: 11, weight: .semibold))
                            .rotationEffect(.degrees(modele.plateauOuvert != modele.coin.estEnHaut ? 180 : 0))
                    }
                    .frame(width: Mesures.compteur, height: Mesures.hauteur)
                    .contentShape(.capsule)
                }
                .accessibilityLabel(modele.plateauOuvert ? "Fermer le plateau" : "Ouvrir le plateau")
                .accessibilityValue("\(modele.nombre) captures")
                .glassEffect(.regular.interactive(), in: .capsule)
            }
        }
        .buttonStyle(.plain)
        .highPriorityGesture(
            DragGesture(minimumDistance: 4, coordinateSpace: .global)
                .onChanged { _ in glisser() }
                .onEnded { _ in deposer() }
        )
        .contextMenu {
            Text("Version \(MiseAJour.version) (\(MiseAJour.numero))")
            if miseAJour.possible {
                Button(miseAJour.libelle) { miseAJour.chercher() }
                    .disabled(miseAJour.etat == .recherche)
            }
            Divider()
            Button("Quitter Captures") { NSApplication.shared.terminate(nil) }
        }
        .padding(Mesures.ombre)
        .animation(.snappy, value: modele.nombre)
    }
}

/// Les trois dernières captures, la plus récente au-dessus.
private struct PileVignettes: View {
    let vignettes: [Vignette]

    var body: some View {
        ZStack {
            if vignettes.isEmpty {
                Image(systemName: "photo.on.rectangle")
                    .font(.system(size: 18))
                    .foregroundStyle(.secondary)
            }
            ForEach(Array(vignettes.enumerated().reversed()), id: \.element.id) { rang, vignette in
                Image(decorative: vignette.image, scale: 2)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 34, height: 30)
                    .clipShape(.rect(cornerRadius: 7))
                    .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(.white.opacity(0.85), lineWidth: 1.5))
                    .rotationEffect(.degrees(Double(1 - rang) * 5))
                    .offset(x: CGFloat(1 - rang) * 10)
            }
        }
        .frame(width: 58, height: 40)
    }
}

/// Emplacement du plateau. Son contenu arrive avec CAP-8.
struct PlateauVue: View {
    let modele: Modele

    var body: some View {
        VStack(spacing: 6) {
            Text(modele.nombre == 1 ? "1 capture" : "\(modele.nombre) captures")
                .font(.system(size: 17, weight: .semibold))
            Text("Le plateau arrive dans une prochaine version.")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .glassEffect(.regular, in: .rect(cornerRadius: 32))
        .padding(Mesures.ombre)
    }
}
