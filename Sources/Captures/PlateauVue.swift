import CapturesCoeur
import SwiftUI

struct PlateauVue: View {
    let modele: Modele
    let plateau: Plateau
    let controleur: PlateauControleur

    @Environment(\.colorScheme) private var apparence
    @State private var demande = 0

    private var enHaut: Bool { modele.coin.estEnHaut }
    private var aGauche: Bool { modele.coin.estAGauche }

    private var capsule: UnitPoint {
        let hauteur = max(1, plateau.taille.height)
        return UnitPoint(x: aGauche ? 0.2 : 0.8, y: enHaut ? -40 / hauteur : 1 + 40 / hauteur)
    }

    var body: some View {
        VStack(spacing: 0) {
            entete
            ListeVue(plateau: plateau, controleur: controleur)
                .overlay(alignment: .bottom) { barre }
        }
        .frame(width: plateau.taille.width, height: plateau.taille.height)
        .clipShape(.rect(cornerRadius: 32))
        .glassEffect(.teinte(apparence), in: .rect(cornerRadius: 32))
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Plateau de captures")
        .passage(plateau.passage, capsule: capsule, enHaut: enHaut)
        .padding(Mesures.ombre)
        // Pendant les animations, la fenêtre va jusqu'à la capsule : le plateau reste du côté opposé.
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: Alignment(
            horizontal: aGauche ? .leading : .trailing, vertical: enHaut ? .bottom : .top
        ))
        // À l'ouverture, puis à chaque changement du dossier.
        .task(id: modele.revision) { await plateau.relire(oublier: !modele.disqueAbsent) }
    }

    private var entete: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                champ
                Button(action: controleur.ouvrirReglages) {
                    Image(systemName: "slider.horizontal.3").font(.system(size: 16, weight: .medium))
                }
                .buttonStyle(BoutonRond())
                .background(.primary.opacity(0.08), in: .circle)
                .overlay(alignment: .topTrailing) {
                    if controleur.miseAJour.aSignaler {
                        Circle().fill(.tint).frame(width: 8, height: 8).padding(9).allowsHitTesting(false)
                    }
                }
                .help("Réglages")
                .accessibilityLabel(controleur.miseAJour.aSignaler ? "Réglages, mise à jour à voir" : "Réglages")
            }
            .frame(height: 44)
            filtres
        }
        .padding(EdgeInsets(top: 14, leading: 14, bottom: 8, trailing: 14))
    }

    private var champ: some View {
        @Bindable var plateau = plateau
        return HStack(spacing: 9) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            ChampRecherche(
                texte: $plateau.saisie, invite: "Rechercher un mot dans l'image", nom: "Rechercher dans les captures",
                demande: demande
            )
            if !plateau.saisie.isEmpty {
                Button { plateau.saisie = "" } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .help("Effacer (Échap)")
                .accessibilityLabel("Effacer la recherche")
            }
        }
        .padding(.leading, 15)
        .padding(.trailing, plateau.saisie.isEmpty ? 15 : 8)
        .frame(height: 44)
        .background(.primary.opacity(0.08), in: .capsule)
        .contentShape(.capsule)
        .onTapGesture { demande += 1 }
    }

    private var filtres: some View {
        HStack(spacing: 4) {
            ForEach(Filtre.allCases, id: \.self) { filtre in
                let actif = plateau.filtre == filtre
                Button { plateau.filtre = filtre } label: {
                    Text(filtre.nom)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(actif ? .primary : .secondary)
                        .padding(.horizontal, 13)
                        .frame(height: 32)
                        .background(.primary.opacity(actif ? 0.14 : 0), in: .capsule)
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(actif ? .isSelected : [])
            }
            Spacer(minLength: 0)
            // La recherche n'est pas complète tant que des images restent à lire.
            if !plateau.recherche.estVide, plateau.textes.restantes > 0 {
                Text("\(plateau.textes.restantes) à lire")
                    .font(.system(size: 12))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .help("Images dont le texte n'a pas encore été lu")
            }
        }
        .frame(height: 32)
    }

    // MARK: Sélection

    private var barre: some View {
        ZStack {
            if !plateau.selection.isEmpty {
                let nombre = plateau.selection.count
                let dejaEpinglees = plateau.cochees.allSatisfy(\.epinglee)
                HStack(spacing: 2) {
                    bouton("Annuler la sélection (Échap)", icone: "xmark", action: plateau.toutDecocher)
                    Text(nombre > 1 ? "\(nombre) captures" : "1 capture")
                        .font(.system(size: 14, weight: .semibold))
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    bouton(
                        dejaEpinglees ? "Retirer l'épingle" : "Épingler la sélection",
                        icone: dejaEpinglees ? "pin.slash" : "pin", action: controleur.epinglerSelection
                    )
                    bouton("Supprimer la sélection", icone: "trash", action: controleur.supprimerSelection)
                    Button { controleur.copier(plateau.cochees.map(\.url)) } label: {
                        Text("Copier")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                            .frame(width: 84, height: 44)
                            .background(Color.accentColor, in: .capsule)
                            .contentShape(.capsule)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.leading, 8)
                .padding(.trailing, 6)
                .frame(height: 56)
                // Pas de verre sur du verre : une matière standard suffit à détacher la barre.
                .background(.thickMaterial, in: .capsule)
                .shadow(color: .black.opacity(0.18), radius: 10, y: 4)
                .transition(Passage.sansMouvement ? .identity : .scale(scale: 0.88).combined(with: .opacity))
            }
        }
        .padding(14)
        .animation(Passage.sansMouvement ? nil : .snappy(duration: 0.24), value: plateau.selection.isEmpty)
    }

    private func bouton(_ nom: String, icone: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: icone).font(.system(size: 16, weight: .medium)) }
            .buttonStyle(BoutonRond())
            .help(nom)
            .accessibilityLabel(nom)
    }
}

/// Vignettes rangées par jour. Seules celles qui sont près de l'écran existent.
private struct ListeVue: View {
    let plateau: Plateau
    let controleur: PlateauControleur

    /// Le défilement est suivi par paliers, pour ne pas tout recalculer à chaque point.
    private static let palier: CGFloat = 200
    private static let avance: CGFloat = 300
    @State private var rang = 0
    @State private var position = ScrollPosition(edge: .top)

    private var vide: String {
        guard !plateau.recherche.estVide else { return plateau.filtre.vide }
        if plateau.textes.restantes > 0 { return "Lecture du texte des images en cours…" }
        return "Aucune capture ne contient « \(plateau.saisie.trimmingCharacters(in: .whitespaces)) »."
    }

    var body: some View {
        let disposition = plateau.disposition
        let haut = CGFloat(rang) * Self.palier - Self.avance
        let bas = CGFloat(rang + 1) * Self.palier + plateau.taille.height + Self.avance
        ScrollView {
            ZStack(alignment: .topLeading) {
                ForEach(disposition.titres.filter { $0.y >= haut && $0.y <= bas }) { titre in
                    Text(titre.nom)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.leading, 4)
                        .frame(height: Disposition.titre)
                        .offset(y: titre.y)
                }
                ForEach(disposition.tuiles(de: haut, a: bas)) { tuile in
                    TuileVue(tuile: tuile, plateau: plateau, controleur: controleur)
                        .offset(x: tuile.cadre.minX, y: tuile.cadre.minY)
                        .transition(.scale(scale: 0.88).combined(with: .opacity))
                }
            }
            .frame(width: Disposition.largeur, height: disposition.hauteur, alignment: .topLeading)
            .padding(.horizontal, 14)
            .padding(.bottom, 88) // La barre de sélection ne cache pas les dernières vignettes.
        }
        .scrollIndicators(.never)
        .scrollPosition($position)
        .onScrollGeometryChange(for: Int.self) { geometrie in
            max(0, Int(geometrie.contentOffset.y / Self.palier))
        } action: { _, nouveau in
            rang = nouveau
        }
        .id(plateau.filtre) // Un autre filtre repart du haut.
        .onChange(of: plateau.filtre) { rang = 0 }
        .onChange(of: plateau.saisie) { position.scrollTo(edge: .top) }
        .frame(maxHeight: .infinity)
        .overlay(alignment: .top) {
            if plateau.lu, disposition.tuiles.isEmpty {
                Text(vide)
                    .font(.system(size: 14))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 30)
                    .padding(.top, 90)
            }
        }
    }
}

private struct TuileVue: View {
    let tuile: Disposition.Tuile
    let plateau: Plateau
    let controleur: PlateauControleur

    @State private var image: CGImage?
    @State private var survolee = false

    private var fiche: Fiche { tuile.fiche }

    var body: some View {
        let cochee = plateau.selection.contains(fiche.url)
        let enSelection = !plateau.selection.isEmpty
        let echelle = survolee && !Passage.sansMouvement ? 1.025 : 1
        Color.primary.opacity(0.08)
            .overlay {
                if let image {
                    Image(decorative: image, scale: 2).resizable().scaledToFill()
                }
            }
            .frame(width: tuile.cadre.width, height: tuile.cadre.height)
            .clipShape(.rect(cornerRadius: 15))
            .overlay {
                RoundedRectangle(cornerRadius: 15)
                    .strokeBorder(cochee ? Color.accentColor : .primary.opacity(0.1), lineWidth: cochee ? 3 : 1)
            }
            .overlay(alignment: .topLeading) {
                if fiche.recue {
                    // L'icône de macOS a déjà son fond : l'ombre suffit à la détacher d'une photo claire ou bleue.
                    IconeAirDrop(cote: 22)
                        .shadow(color: .black.opacity(0.35), radius: 2, y: 1)
                        .padding(8)
                        .allowsHitTesting(false) // Déjà dit avec le nom.
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if fiche.epinglee {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.black)
                        .frame(width: 24, height: 24)
                        .background(.white.opacity(0.94), in: .circle)
                        .padding(8)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true) // Déjà dit avec le nom.
                }
            }
            .scaleEffect(echelle)
            .allowsHitTesting(false)
            // Hors de l'agrandissement : une surface qui bouge sous le pointeur ferait clignoter les boutons.
            .overlay {
                PoigneeImage(
                    url: fiche.url, apercu: image,
                    nom: (enSelection ? (cochee ? "Désélectionner " : "Sélectionner ") : "Ouvrir ") + fiche.nom
                        + (fiche.recue ? ", reçue par AirDrop" : "") + (fiche.epinglee ? ", épinglée" : ""),
                    ouvrir: { controleur.ouvrirImage(fiche.url) },
                    compagnes: { controleur.compagnes(fiche.url) },
                    glisser: { controleur.glisser($0) },
                    deposer: { controleur.deposees($0) },
                    survoler: { survolee = $0 },
                    actions: [
                        ("Copier", { controleur.copier([fiche.url]) }),
                        (cochee ? "Désélectionner" : "Sélectionner", { plateau.cocher(fiche.url) }),
                    ]
                )
            }
            .overlay {
                bouton(cochee ? "Désélectionner" : "Sélectionner", visible: survolee || enSelection) {
                    plateau.cocher(fiche.url)
                } dessin: {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(cochee ? .white : .clear)
                        .frame(width: 24, height: 24)
                        .background(cochee ? Color.accentColor : .black.opacity(0.35), in: .circle)
                        .overlay(Circle().stroke(.white, lineWidth: 1.5))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                .scaleEffect(echelle)
            }
            .overlay {
                bouton("Copier la capture", visible: survolee) {
                    controleur.copier([fiche.url])
                } dessin: {
                    Image(systemName: "square.on.square")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.black)
                        .frame(width: 30, height: 30)
                        .background(.white.opacity(0.94), in: .circle)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .scaleEffect(echelle)
            }
            .animation(Passage.sansMouvement ? nil : .snappy(duration: 0.2), value: survolee)
            .task { image = await plateau.miniatures.image(tuile) }
    }

    /// Bouton posé sur la vignette. VoiceOver passe par les actions de l'image.
    private func bouton(
        _ nom: String, visible: Bool, action: @escaping () -> Void, @ViewBuilder dessin: () -> some View
    ) -> some View {
        Button(action: action) {
            dessin()
                .shadow(color: .black.opacity(0.3), radius: 4, y: 2)
                .frame(width: Mesures.bouton, height: Mesures.bouton)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(nom)
        .opacity(visible ? 1 : 0)
        .accessibilityHidden(true)
    }
}
