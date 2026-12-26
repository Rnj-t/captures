import SwiftUI

/// Feuille du parcours : ce qui change, les étapes, la relance, puis les nouveautés au retour.
struct MiseAJourVue: View {
    let miseAJour: MiseAJour
    let feuille: MiseAJour.Feuille

    private var neuve: String { miseAJour.version?.nom ?? "" }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(titre).font(.system(size: 15, weight: .semibold)).accessibilityAddTraits(.isHeader)
            Text(detail).foregroundStyle(.secondary).padding(.top, 6)
            if !nouveautes.isEmpty { liste.padding(.top, 14) }
            if let rang { etapes(rang).padding(.top, 16) }
            if let empechement = miseAJour.empechement { Text(empechement).foregroundStyle(.secondary).padding(.top, 12) }
            boutons.padding(.top, 18)
        }
        .font(.system(size: 13))
        .fixedSize(horizontal: false, vertical: true)
        .frame(width: 280, alignment: .leading)
        .padding(20)
    }

    // MARK: Textes

    private var titre: String {
        if feuille == .nouveautes { return "Nouveautés de la version \(MiseAJour.nom)" }
        return switch miseAJour.etat {
        case .disponible: "Version \(neuve) disponible"
        case .telechargement, .verification: "Mise à jour en cours"
        case .prete: "Mise à jour prête"
        case .echec: "La mise à jour n'a pas abouti"
        case .retablie: "La nouvelle version n'a pas démarré"
        case .attente, .recherche, .aJour, .sansReponse: "Mise à jour"
        }
    }

    private var detail: String {
        if feuille == .nouveautes { return "La mise à jour est installée." }
        switch miseAJour.etat {
        case .disponible:
            let taille = miseAJour.version?.taille.map { " Téléchargement : \($0.formatted(.byteCount(style: .file)))." } ?? ""
            return "Vous utilisez la version \(MiseAJour.nom).\(taille)"
        case .telechargement, .verification: return "Vous pouvez continuer à utiliser Captures."
        case .prete:
            return "Captures va se fermer, puis se rouvrir en quelques secondes. Vos captures et vos réglages ne changent pas."
        case .echec(let message): return "\(message) Captures n'a pas changé."
        case .retablie:
            return "La version \(MiseAJour.nom) a été remise en place. Vos captures et vos réglages sont intacts. Captures vous proposera la version suivante."
        case .attente, .recherche, .aJour, .sansReponse: return miseAJour.situation
        }
    }

    // MARK: Nouveautés

    private var nouveautes: [String] {
        if feuille == .nouveautes { return miseAJour.nouveautesInstallees }
        return miseAJour.etat == .disponible ? miseAJour.version?.nouveautes ?? [] : []
    }

    private var liste: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 4) {
                if feuille == .parcours { Text("Nouveautés").fontWeight(.semibold) }
                ForEach(Array(nouveautes.enumerated()), id: \.offset) { _, texte in
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Text("•").accessibilityHidden(true)
                        Text(texte)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxHeight: 220)
        .background(.primary.opacity(0.06), in: .rect(cornerRadius: 12))
    }

    // MARK: Étapes

    /// Nombre d'étapes finies.
    private var rang: Int? {
        guard feuille == .parcours else { return nil }
        return switch miseAJour.etat {
        case .telechargement: 0
        case .verification: 1
        case .prete: 3
        default: nil
        }
    }

    private func etapes(_ rang: Int) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(["Téléchargement", "Vérification de l'authenticité", "Prête à installer"].enumerated()), id: \.offset) { numero, nom in
                HStack(spacing: 10) {
                    Image(systemName: numero < rang ? "checkmark.circle.fill" : numero == rang ? "circle.inset.filled" : "circle")
                        .font(.system(size: 18))
                        .foregroundStyle(numero <= rang ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                    Text(nom).fontWeight(.medium).foregroundStyle(numero <= rang ? .primary : .secondary)
                    Spacer(minLength: 0)
                    if numero == rang {
                        Text(note).foregroundStyle(.secondary).monospacedDigit()
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(nom)
                .accessibilityValue(numero < rang ? "terminé" : numero == rang ? note : "à venir")
            }
            if case .telechargement(let avancement) = miseAJour.etat {
                ProgressView(value: Double(avancement), total: 100).accessibilityLabel("Téléchargement")
            }
        }
    }

    private var note: String {
        if case .telechargement(let avancement) = miseAJour.etat { "\(avancement) %" } else { "en cours" }
    }

    // MARK: Boutons

    @ViewBuilder private var boutons: some View {
        HStack(spacing: 8) {
            switch feuille == .nouveautes ? .aJour : miseAJour.etat {
            case .disponible:
                bouton("Plus tard", action: fermer)
                principal("Mettre à jour") { miseAJour.telecharger() }
            case .telechargement, .verification:
                bouton("Continuer en arrière-plan", action: fermer)
            case .prete:
                bouton("Plus tard", action: fermer)
                principal("Relancer maintenant") { miseAJour.relancer() }
            case .echec:
                bouton("Plus tard", action: fermer)
                principal("Réessayer") { miseAJour.telecharger() }
            case .retablie, .attente, .recherche, .aJour, .sansReponse:
                principal("Fermer", action: fermer)
            }
        }
        .controlSize(.large)
    }

    private func bouton(_ nom: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(nom).fixedSize().padding(.horizontal, 10).frame(maxWidth: .infinity) }
            .keyboardShortcut(.cancelAction)
    }

    private func principal(_ nom: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Text(nom).fixedSize().padding(.horizontal, 10).frame(maxWidth: .infinity) }
            .buttonStyle(.borderedProminent)
            .keyboardShortcut(.defaultAction)
    }

    private func fermer() { miseAJour.feuille = nil }
}
