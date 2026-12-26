import AppKit
import CapturesCoeur
import SwiftUI

/// Moniteurs proposés dans le plan « Quel écran ? », et leurs miniatures.
@MainActor
@Observable
final class ChoixEcran {
    struct Moniteur: Identifiable {
        let id: CGDirectDisplayID
        let nom: String
        let ecran: NSScreen
        let place: PlanEcrans.Case
    }

    let moniteurs: [Moniteur]
    let taille: CGSize
    private(set) var images: [CGDirectDisplayID: CGImage] = [:]
    /// Moniteur sous le pointeur : le vrai est encadré.
    private(set) var survole: CGDirectDisplayID?
    @ObservationIgnored private var repere: Repere?
    @ObservationIgnored private var lecture: Task<Void, Never>?

    init(_ ecrans: [NSScreen]) {
        let connus = ecrans.compactMap { ecran in ecran.numero.map { (numero: $0, ecran: ecran) } }
        let plan = PlanEcrans(connus.map(\.ecran.frame))
        let noms = PlanEcrans.distinguer(plan.cases.map { connus[$0.rang].ecran.localizedName })
        moniteurs = zip(plan.cases, noms).map { place, nom in
            Moniteur(id: connus[place.rang].numero, nom: nom, ecran: connus[place.rang].ecran, place: place)
        }
        taille = plan.taille
        // Deux pixels par point : les miniatures restent nettes sur un écran Retina.
        let tailles = Dictionary(uniqueKeysWithValues: moniteurs.map {
            ($0.id, CGSize(width: $0.place.miniature.width * 2, height: $0.place.miniature.height * 2))
        })
        lecture = Task { [weak self] in
            let images = await Capture.miniatures(tailles)
            guard !Task.isCancelled else { return }
            self?.images = images
        }
    }

    func survoler(_ moniteur: Moniteur, _ dessus: Bool) {
        // En passant d'une case à l'autre, la sortie de la première peut arriver après l'entrée dans la seconde.
        guard dessus || survole == moniteur.id else { return }
        survole = dessus ? moniteur.id : nil
        repere?.close()
        repere = dessus ? Repere(moniteur.ecran) : nil
        repere?.orderFrontRegardless()
    }

    func fermer() {
        lecture?.cancel()
        repere?.close()
        repere = nil
    }
}

extension NSScreen {
    var numero: CGDirectDisplayID? {
        (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value
    }
}

/// Encadre un moniteur, sans rien intercepter.
private final class Repere: NSPanel {
    init(_ ecran: NSScreen) {
        super.init(contentRect: ecran.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .screenSaver
        ignoresMouseEvents = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        animationBehavior = .none
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
        contentView = NSHostingView(rootView: Rectangle()
            .strokeBorder(.white, lineWidth: 8)
            .overlay(Rectangle().strokeBorder(.blue, lineWidth: 5))
            .ignoresSafeArea()
            .accessibilityHidden(true))
        setFrame(ecran.frame, display: true)
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    /// Sans cela, macOS pourrait décaler le cadre sous la barre des menus.
    override func constrainFrameRect(_ cadre: NSRect, to ecran: NSScreen?) -> NSRect { cadre }
}

struct PlanVue: View {
    let etat: EtatOptions
    let choix: ChoixEcran
    let coin: Coin
    let capturer: (NSScreen) -> Void
    @Environment(\.colorScheme) private var apparence

    /// Assez large pour rester sous le pointeur, qui vient de cliquer sur « Écran » dans la disposition « En ligne ».
    private static let largeur: CGFloat = 200
    private static let bord: CGFloat = 14
    private static let titre: CGFloat = 28

    static func taille(_ choix: ChoixEcran) -> CGSize {
        CGSize(width: max(largeur, choix.taille.width + 2 * bord), height: choix.taille.height + titre + 2 * bord)
    }

    var body: some View {
        let taille = Self.taille(choix)
        VStack(spacing: 0) {
            Text("Quel écran ?")
                .font(.system(size: 14, weight: .semibold))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 6)
                .frame(height: Self.titre, alignment: .top)
                .accessibilityAddTraits(.isHeader)
            ZStack(alignment: .topLeading) {
                ForEach(choix.moniteurs) { moniteur in
                    Button { capturer(moniteur.ecran) } label: { contenu(moniteur) }
                        .buttonStyle(.plain)
                        .onHover { choix.survoler(moniteur, $0) }
                        .accessibilityLabel("Capturer : \(moniteur.nom)")
                        .offset(x: moniteur.place.cadre.minX, y: moniteur.place.cadre.minY)
                }
            }
            .frame(width: choix.taille.width, height: choix.taille.height, alignment: .topLeading)
        }
        .padding(Self.bord)
        .frame(width: taille.width, height: taille.height)
        .glassEffect(.teinte(apparence), in: .rect(cornerRadius: 26))
        .scaleEffect(etat.developpe ? 1 : 0.5, anchor: UnitPoint(x: coin.estAGauche ? 0 : 1, y: coin.estEnHaut ? 0 : 1))
        .opacity(etat.developpe ? 1 : 0)
        .padding(Mesures.ombre)
    }

    private func contenu(_ moniteur: ChoixEcran.Moniteur) -> some View {
        let place = moniteur.place
        return VStack(spacing: 0) {
            ZStack {
                Color.black.opacity(0.55)
                if let image = choix.images[moniteur.id] {
                    Image(decorative: image, scale: 2).resizable().transition(.opacity)
                }
            }
            .animation(.easeOut(duration: 0.15), value: choix.images[moniteur.id] != nil)
            .frame(width: place.miniature.width, height: place.miniature.height)
            .clipShape(.rect(cornerRadius: 5))
            .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(.primary.opacity(0.35)))
            Text(moniteur.nom)
                .font(.system(size: 12, weight: .semibold))
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(height: PlanEcrans.legende, alignment: .bottom)
        }
        .padding(PlanEcrans.marge)
        .frame(width: place.cadre.width, height: place.cadre.height)
        .background(.blue.opacity(choix.survole == moniteur.id ? 0.28 : 0), in: .rect(cornerRadius: 14))
        .contentShape(.rect(cornerRadius: 14))
        .help(moniteur.nom)
    }
}
