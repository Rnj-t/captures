// Mesure l'app sans agir sur elle : mémoire, processeur, et délai entre la fin du tracé et la carte.
// Usage : mesure memoire <numéro de l'app>
//         mesure repos <numéro de l'app> <secondes>
//         mesure delais <numéro de l'app> <nombre de captures> <secondes au plus> [fichier]
// Dès que ce fichier existe, les délais déjà relevés sont affichés sans attendre les captures manquantes.
import AppKit

func arreter(_ texte: String) -> Never { FileHandle.standardError.write(Data((texte + "\n").utf8)); exit(1) }

let options = CommandLine.arguments
guard options.count >= 3, let app = pid_t(options[2]) else { arreter("Usage : mesure memoire|repos|delais <numéro de l'app> …") }

/// Ce que macOS a compté pour l'app depuis son lancement.
struct Releve {
    let memoire: Double // Mo, comme dans le Moniteur d'activité.
    let calcul: Double // Millisecondes de processeur.
    let reveils: UInt64

    init(_ app: pid_t) {
        var brut = rusage_info_v4()
        let code = withUnsafeMutablePointer(to: &brut) {
            $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(app, RUSAGE_INFO_V4, $0) }
        }
        guard code == 0 else { arreter("L'app \(app) n'est pas lisible.") }
        // Ces durées sont en battements d'horloge, pas en nanosecondes, sur Apple silicon.
        var base = mach_timebase_info_data_t()
        mach_timebase_info(&base)
        memoire = Double(brut.ri_phys_footprint) / 1_048_576
        calcul = Double(brut.ri_user_time + brut.ri_system_time) * Double(base.numer) / Double(base.denom) / 1_000_000
        reveils = brut.ri_pkg_idle_wkups + brut.ri_interrupt_wkups
    }
}

func fenetres() -> [Int: CGSize] {
    let toutes = CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []
    var resultat: [Int: CGSize] = [:]
    for fenetre in toutes where fenetre[kCGWindowOwnerPID as String] as? Int == Int(app) {
        guard let numero = fenetre[kCGWindowNumber as String] as? Int,
              let cadre = fenetre[kCGWindowBounds as String] as? [String: Double] else { continue }
        resultat[numero] = CGSize(width: cadre["Width"] ?? 0, height: cadre["Height"] ?? 0)
    }
    return resultat
}

func nombre(_ valeur: Double, _ decimales: Int = 0) -> String { String(format: "%.\(decimales)f", valeur) }

switch options[1] {
case "memoire":
    print(nombre(Releve(app).memoire))
case "repos":
    guard options.count > 3, let duree = Double(options[3]), duree > 0 else { arreter("Durée absente") }
    let debut = Releve(app), heure = ContinuousClock.now
    Thread.sleep(forTimeInterval: duree)
    let fin = Releve(app), ecoule = (ContinuousClock.now - heure) / .seconds(1)
    let calcul = fin.calcul - debut.calcul
    print("\(nombre(calcul, 1)) ms de calcul en \(nombre(ecoule)) s, soit \(nombre(calcul / ecoule / 10, 3)) % d'un cœur ; "
        + "\(nombre(Double(fin.reveils - debut.reveils) / ecoule, 1)) réveil(s) par seconde")
case "delais":
    guard options.count > 4, let voulues = Int(options[3]), let duree = Double(options[4]) else { arreter("Nombre ou durée absents") }
    let limite = ContinuousClock.now + .seconds(duree)
    let largeurEcran = NSScreen.screens.map(\.frame.width).min() ?? 0
    func appuye() -> Bool { CGEventSource.buttonState(.combinedSessionState, button: .left) }
    func arret() -> Bool { options.count > 5 && access(options[5], F_OK) == 0 }
    var delais: [Double] = []
    while delais.count < voulues, ContinuousClock.now < limite, !arret() {
        guard appuye() else { usleep(1_000); continue }
        // Le voile de la visée couvre l'écran : sans lui, ce clic n'est pas une capture.
        let avant = fenetres()
        while appuye(), ContinuousClock.now < limite { usleep(500) }
        let relache = ContinuousClock.now
        guard avant.values.contains(where: { $0.width >= largeurEcran }) else { continue }
        while ContinuousClock.now - relache < .seconds(5) {
            if fenetres().contains(where: { avant[$0.key] == nil && $0.value.width >= 276 && $0.value.width < largeurEcran }) {
                delais.append((ContinuousClock.now - relache) / .milliseconds(1))
                break
            }
            usleep(1_000)
        }
    }
    guard !delais.isEmpty else { arreter("Aucune capture mesurée") }
    let ordre = delais.sorted()
    func rang(_ part: Double) -> String { nombre(ordre[min(ordre.count - 1, Int(Double(ordre.count) * part))]) }
    print("\(delais.count) mesure(s) : médiane \(rang(0.5)) ms, 95 % sous \(rang(0.95)) ms, la plus longue \(nombre(ordre.last!)) ms")
default: arreter("Mesure inconnue : \(options[1])")
}
