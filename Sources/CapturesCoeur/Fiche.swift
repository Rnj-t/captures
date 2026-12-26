import Foundation

/// Ce que le plateau sait d'une capture sans décoder l'image.
public struct Fiche: Identifiable, Equatable, Sendable {
    public let url: URL
    public let date: Date
    /// Dernier changement du contenu. L'épingle ne la modifie pas.
    public let modifiee: Date
    /// Taille en pixels, nulle si l'image est illisible.
    public let pixels: CGSize
    public var epinglee: Bool
    /// Reçue par AirDrop.
    public let recue: Bool
    public var id: URL { url }
    public var nom: String { url.deletingPathExtension().lastPathComponent }

    public init(url: URL, date: Date, modifiee: Date? = nil, pixels: CGSize, epinglee: Bool, recue: Bool = false) {
        self.url = url
        self.date = date
        self.modifiee = modifiee ?? date
        self.pixels = pixels
        self.epinglee = epinglee
        self.recue = recue
    }

    /// Toutes les images du dossier, de la plus récente à la plus ancienne.
    /// `connues` évite de rouvrir les images dont la taille a déjà été lue.
    public static func lire(_ dossier: URL, connues: [URL: Fiche] = [:]) -> [Fiche] {
        Inventaire.images(dossier).map { image in
            let connue = connues[image.url].flatMap { $0.modifiee == image.modifiee && $0.pixels != .zero ? $0.pixels : nil }
            return Fiche(
                url: image.url, date: image.date, modifiee: image.modifiee,
                pixels: connue ?? Vignette.pixels(image.url) ?? .zero,
                epinglee: Epingle.lire(image.url), recue: AirDrop.rangee(image.url) != nil
            )
        }
    }
}

/// Filtres du plateau.
public enum Filtre: CaseIterable, Sendable {
    case tout, aujourdhui, epinglees

    public var nom: String {
        switch self {
        case .tout: "Tout"
        case .aujourdhui: "Aujourd'hui"
        case .epinglees: "Épinglées"
        }
    }

    /// Texte affiché quand le filtre ne garde rien.
    public var vide: String {
        self == .epinglees ? "Épinglez une capture pour la garder ici." : "Vos prochaines captures arriveront ici."
    }

    public func garder(_ fiches: [Fiche], maintenant: Date = .now, calendrier: Calendar = .current) -> [Fiche] {
        switch self {
        case .tout: fiches
        case .aujourdhui: fiches.filter { calendrier.isDate($0.date, inSameDayAs: maintenant) }
        case .epinglees: fiches.filter(\.epinglee)
        }
    }
}

/// Nom du jour, comme « Hier » ou « Mardi 23 décembre ». L'année n'apparaît que si elle diffère.
public func nomDuJour(_ date: Date, maintenant: Date = .now, calendrier: Calendar = .current) -> String {
    if calendrier.isDate(date, inSameDayAs: maintenant) { return "Aujourd'hui" }
    if let hier = calendrier.date(byAdding: .day, value: -1, to: maintenant),
       calendrier.isDate(date, inSameDayAs: hier) { return "Hier" }
    let format = DateFormatter()
    format.locale = Locale(identifier: "fr_FR")
    format.calendar = calendrier
    format.timeZone = calendrier.timeZone
    let memeAnnee = calendrier.isDate(date, equalTo: maintenant, toGranularity: .year)
    format.dateFormat = memeAnnee ? "EEEE d MMMM" : "EEEE d MMMM yyyy"
    let nom = format.string(from: date)
    return nom.prefix(1).uppercased() + nom.dropFirst()
}

/// Jour et heure, comme « Hier à 14:05 ».
public func jourEtHeure(_ date: Date, maintenant: Date = .now, calendrier: Calendar = .current) -> String {
    let format = DateFormatter()
    format.locale = Locale(identifier: "fr_FR")
    format.calendar = calendrier
    format.timeZone = calendrier.timeZone
    format.dateFormat = "HH:mm"
    return nomDuJour(date, maintenant: maintenant, calendrier: calendrier) + " à " + format.string(from: date)
}
