import CapturesCoeur
import SwiftUI

/// Réglage de la disposition du bouton + : trois images à comparer, et la description de celle choisie.
struct ChoixDeploiement: View {
    let preferences: Preferences
    /// Côté de l'écran où la capsule est rangée : les images la montrent au même endroit.
    let aGauche: Bool
    /// Développe le vrai bouton un instant.
    let montrer: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Disposition du bouton +")
                Text("Au survol de +, les options s'affichent ainsi.").font(.subheadline).foregroundStyle(.secondary)
            }
            HStack(spacing: 0) {
                ForEach(Deploiement.allCases, id: \.self) { deploiement in
                    if deploiement != Deploiement.allCases.first { Spacer(minLength: 8) }
                    choix(deploiement)
                }
            }
            // La place de deux lignes est gardée : la fenêtre ne change pas de taille d'un choix à l'autre.
            Text(preferences.deploiement.description)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .lineLimit(2, reservesSpace: true)
        }
        .padding(.vertical, 2)
    }

    private func choix(_ deploiement: Deploiement) -> some View {
        let choisi = preferences.deploiement == deploiement
        return Button {
            preferences.deploiement = deploiement
            montrer()
        } label: {
            VStack(spacing: 8) {
                ImageDeploiement(deploiement: deploiement, aGauche: aGauche)
                    .frame(width: 112, height: 80)
                    .clipShape(.rect(cornerRadius: 8))
                    .padding(4)
                    .overlay {
                        if choisi { RoundedRectangle(cornerRadius: 12).strokeBorder(Color.accentColor, lineWidth: 2) }
                    }
                Text(deploiement.nom).fontWeight(choisi ? .semibold : .regular)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(deploiement.nom)
        .accessibilityHint(deploiement.description)
        .accessibilityAddTraits(choisi ? [.isButton, .isSelected] : .isButton)
    }
}

/// Petit bureau avec une fenêtre et la capsule ; les options y sont en couleur d'accent. Dessiné sur 112 × 80 points.
private struct ImageDeploiement: View {
    let deploiement: Deploiement
    let aGauche: Bool

    var body: some View {
        Canvas { dessin, _ in
            let encre = Color(red: 0.07, green: 0.1, blue: 0.12), vague = Color(red: 0.56, green: 0.69, blue: 0.77)
            func forme(_ x: CGFloat, _ y: CGFloat, _ l: CGFloat, _ h: CGFloat, _ rayon: CGFloat, _ couleur: Color) {
                dessin.fill(Path(roundedRect: CGRect(x: x, y: y, width: l, height: h), cornerRadius: rayon), with: .color(couleur))
            }
            func trait(_ x: CGFloat, _ y: CGFloat, _ longueur: CGFloat, _ couleur: Color) {
                forme(x, y - 0.75, longueur, 1.5, 0.75, couleur)
            }
            forme(0, 0, 112, 80, 0, Color(red: 0.66, green: 0.77, blue: 0.83))
            var colline = Path()
            colline.move(to: CGPoint(x: 0, y: 58))
            colline.addCurve(to: CGPoint(x: 112, y: 40), control1: CGPoint(x: 30, y: 44), control2: CGPoint(x: 62, y: 66))
            colline.addLine(to: CGPoint(x: 112, y: 80))
            colline.addLine(to: CGPoint(x: 0, y: 80))
            dessin.fill(colline, with: .color(vague))
            forme(0, 0, 112, 6, 0, .white.opacity(0.55))
            // Une fenêtre ouverte, du côté opposé à la capsule. Ses boutons restent à gauche, comme sur macOS.
            let fenetre: CGFloat = aGauche ? 40 : 10
            forme(fenetre, 13, 62, 38, 4, .white)
            forme(fenetre, 20, 62, 1, 0, encre.opacity(0.14))
            for x in [4.0, 8, 12] { forme(fenetre + x, 15.6, 2.4, 2.4, 1.2, encre.opacity(0.3)) }
            // La capsule, contre le bord. L'image y reste avant le nombre, des deux côtés.
            let capsule: CGFloat = aGauche ? 6 : 82
            forme(capsule, 62.5, 24, 11, 5.5, .white)
            forme(capsule + 4, 65, 6, 6, 1.5, vague)
            trait(capsule + 14, 68, 5, encre)
            // La suite est dessinée pour une capsule à droite, et retournée si elle est à gauche.
            if aGauche {
                dessin.translateBy(x: 112, y: 0)
                dessin.scaleBy(x: -1, y: 1)
            }
            // Les options, puis le bouton + par-dessus.
            switch deploiement {
            case .pastilles:
                forme(61, 43, 18.5, 8, 4, .accentColor)
                forme(57, 53, 22.5, 8, 4, .accentColor)
                trait(65, 47, 6, .white)
                trait(61, 57, 9, .white)
                for y in [47.0, 57] { forme(73.8, y - 1.2, 2.4, 2.4, 1.2, .white) }
            case .ligne:
                forme(39, 62.5, 40.5, 11, 5.5, .accentColor)
                trait(45, 68, 6, .white)
                trait(56, 68, 7, .white)
            case .colonne:
                forme(68.5, 37, 11, 36.5, 5.5, .accentColor)
                trait(72, 44, 4, .white)
                trait(71.5, 54, 5, .white)
            }
            forme(68.5, 62.5, 11, 11, 5.5, .white)
            trait(71.8, 68, 4.4, encre)
            forme(73.25, 65.8, 1.5, 4.4, 0.75, encre)
        }
        .accessibilityHidden(true)
    }
}
