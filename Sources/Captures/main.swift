import AppKit

// Le même programme lit les images quand l'app le lance ainsi : voir `Lecteur`.
if CommandLine.arguments.dropFirst().first == Lecteur.option {
    // Pas de « await » ici : l'app entière tournerait alors dans une tâche, et sa file principale serait bloquée.
    Task.detached {
        await Lecteur.servir()
        exit(0)
    }
    dispatchMain()
}
// Écrire à un lecteur qui s'est arrêté doit donner une erreur, et non fermer l'app.
signal(SIGPIPE, SIG_IGN)

let delegue: any NSApplicationDelegate = DelegueDesinstalleur.estDemande ? DelegueDesinstalleur() : Delegue()
NSApplication.shared.delegate = delegue
NSApplication.shared.setActivationPolicy(.accessory)
NSApplication.shared.run()
