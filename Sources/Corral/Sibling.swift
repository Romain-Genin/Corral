import AppKit

/// Coopération avec Lucarne, l'autre app de la même famille.
/// Chaque app publie dans ses préférences les raccourcis qu'elle a réellement enregistrés,
/// et lit ceux de l'autre pour refuser un raccourci déjà pris et signaler les touches
/// maintenues en commun. Si Lucarne n'a jamais été lancée, rien n'est vérifié.
enum Sibling {
    static let name = "Lucarne"
    static let bundleID = "local.lucarne.app"

    private static var defaults: UserDefaults? {
        guard let d = UserDefaults(suiteName: bundleID), d.object(forKey: "didLaunchBefore") != nil else { return nil }
        return d
    }

    /// Raccourcis globaux enregistrés par Lucarne
    static var registeredCombos: [KeyCombo] {
        guard let data = defaults?.data(forKey: "registeredHotKeys"),
              let combos = try? JSONDecoder().decode([KeyCombo].self, from: data) else { return [] }
        return combos
    }

    /// Touches maintenues par Lucarne pour ajuster sa zone (« optionCommand »…), nil si désactivé
    static var heldModifier: String? {
        guard let d = defaults else { return nil }
        let enabled = d.object(forKey: "zoneHandleEnabled") as? Bool ?? true
        return enabled ? (d.string(forKey: "zoneHandleModifier") ?? "optionCommand") : nil
    }

    /// Publie les raccourcis de Corral pour que Lucarne puisse les éviter
    static func publish(registered combos: [KeyCombo]) {
        UserDefaults.standard.set(try? JSONEncoder().encode(combos), forKey: "registeredHotKeys")
    }
}
