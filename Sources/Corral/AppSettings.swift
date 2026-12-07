import AppKit
import Carbon
import Combine

/// Touches à maintenir pour déplacer (et, avec ⇧, redimensionner) la fenêtre sous le pointeur.
enum DragModifier: String, CaseIterable, Identifiable {
    case controlCommand, controlOption, optionCommand, controlOptionCommand

    var id: String { rawValue }

    var flags: NSEvent.ModifierFlags {
        switch self {
        case .controlCommand: return [.control, .command]
        case .controlOption: return [.control, .option]
        case .optionCommand: return [.option, .command]
        case .controlOptionCommand: return [.control, .option, .command]
        }
    }

    /// Touches séparées, pour l'affichage en « touches de clavier »
    var parts: [String] { label.map { String($0) } }

    var label: String {
        switch self {
        case .controlCommand: return "⌃⌘"
        case .controlOption: return "⌃⌥"
        case .optionCommand: return "⌥⌘"
        case .controlOptionCommand: return "⌃⌥⌘"
        }
    }
}

/// Actions disponibles au clavier et dans le menu.
enum WindowAction: String, CaseIterable {
    case grid
    case leftHalf, rightHalf, topHalf, bottomHalf
    case topLeft, topRight, bottomLeft, bottomRight
    case leftThird, centerThird, rightThird, leftTwoThirds, rightTwoThirds
    case maximize, almostMaximize, center
    case nextScreen, previousScreen

    var title: String {
        switch self {
        case .grid: return "Grille…"
        case .leftHalf: return "Moitié gauche"
        case .rightHalf: return "Moitié droite"
        case .topHalf: return "Moitié haute"
        case .bottomHalf: return "Moitié basse"
        case .topLeft: return "Quart haut gauche"
        case .topRight: return "Quart haut droit"
        case .bottomLeft: return "Quart bas gauche"
        case .bottomRight: return "Quart bas droit"
        case .leftThird: return "Tiers gauche"
        case .centerThird: return "Tiers central"
        case .rightThird: return "Tiers droit"
        case .leftTwoThirds: return "Deux tiers gauche"
        case .rightTwoThirds: return "Deux tiers droite"
        case .maximize: return "Agrandir"
        case .almostMaximize: return "Presque plein écran"
        case .center: return "Centrer"
        case .nextScreen: return "Écran suivant"
        case .previousScreen: return "Écran précédent"
        }
    }

    /// Zone cible en fractions de l'écran (origine en haut à gauche)
    var unitRect: CGRect? {
        let third: CGFloat = 1.0 / 3.0
        switch self {
        case .leftHalf: return CGRect(x: 0, y: 0, width: 0.5, height: 1)
        case .rightHalf: return CGRect(x: 0.5, y: 0, width: 0.5, height: 1)
        case .topHalf: return CGRect(x: 0, y: 0, width: 1, height: 0.5)
        case .bottomHalf: return CGRect(x: 0, y: 0.5, width: 1, height: 0.5)
        case .topLeft: return CGRect(x: 0, y: 0, width: 0.5, height: 0.5)
        case .topRight: return CGRect(x: 0.5, y: 0, width: 0.5, height: 0.5)
        case .bottomLeft: return CGRect(x: 0, y: 0.5, width: 0.5, height: 0.5)
        case .bottomRight: return CGRect(x: 0.5, y: 0.5, width: 0.5, height: 0.5)
        case .leftThird: return CGRect(x: 0, y: 0, width: third, height: 1)
        case .centerThird: return CGRect(x: third, y: 0, width: third, height: 1)
        case .rightThird: return CGRect(x: 2 * third, y: 0, width: third, height: 1)
        case .leftTwoThirds: return CGRect(x: 0, y: 0, width: 2 * third, height: 1)
        case .rightTwoThirds: return CGRect(x: third, y: 0, width: 2 * third, height: 1)
        case .maximize: return CGRect(x: 0, y: 0, width: 1, height: 1)
        case .almostMaximize: return CGRect(x: 0.05, y: 0.05, width: 0.9, height: 0.9)
        case .grid, .center, .nextScreen, .previousScreen: return nil
        }
    }

    /// Raccourcis par défaut, proches de ceux de Rectangle
    var defaultCombo: KeyCombo? {
        let co = KeyCombo.ctrlOpt
        switch self {
        case .grid: return KeyCombo(kVK_ANSI_L, co)
        case .leftHalf: return KeyCombo(kVK_LeftArrow, co)
        case .rightHalf: return KeyCombo(kVK_RightArrow, co)
        case .topHalf: return KeyCombo(kVK_UpArrow, co)
        case .bottomHalf: return KeyCombo(kVK_DownArrow, co)
        case .topLeft: return KeyCombo(kVK_ANSI_U, co)
        case .topRight: return KeyCombo(kVK_ANSI_I, co)
        case .bottomLeft: return KeyCombo(kVK_ANSI_J, co)
        case .bottomRight: return KeyCombo(kVK_ANSI_K, co)
        case .leftThird: return KeyCombo(kVK_ANSI_D, co)
        case .centerThird: return KeyCombo(kVK_ANSI_F, co)
        case .rightThird: return KeyCombo(kVK_ANSI_G, co)
        case .leftTwoThirds: return KeyCombo(kVK_ANSI_E, co)
        case .rightTwoThirds: return KeyCombo(kVK_ANSI_T, co)
        case .maximize: return KeyCombo(kVK_Return, co)
        case .almostMaximize: return nil
        case .center: return KeyCombo(kVK_ANSI_C, co)
        case .nextScreen: return KeyCombo(kVK_RightArrow, KeyCombo.ctrlOptCmd)
        case .previousScreen: return KeyCombo(kVK_LeftArrow, KeyCombo.ctrlOptCmd)
        }
    }

    static let menuGroups: [[WindowAction]] = [
        [.leftHalf, .rightHalf, .topHalf, .bottomHalf],
        [.topLeft, .topRight, .bottomLeft, .bottomRight],
        [.leftThird, .centerThird, .rightThird, .leftTwoThirds, .rightTwoThirds],
        [.maximize, .almostMaximize, .center],
        [.nextScreen, .previousScreen],
    ]

    static let shortcutSections: [(title: String, actions: [WindowAction])] = [
        ("Moitiés", [.leftHalf, .rightHalf, .topHalf, .bottomHalf]),
        ("Quarts", [.topLeft, .topRight, .bottomLeft, .bottomRight]),
        ("Tiers", [.leftThird, .centerThird, .rightThird, .leftTwoThirds, .rightTwoThirds]),
        ("Taille", [.maximize, .almostMaximize, .center]),
        ("Écrans", [.nextScreen, .previousScreen]),
    ]

    static let positionActions: [WindowAction] = [
        .leftHalf, .rightHalf, .topHalf, .bottomHalf,
        .topLeft, .topRight, .bottomLeft, .bottomRight,
        .leftThird, .centerThird, .rightThird, .leftTwoThirds, .rightTwoThirds,
        .maximize, .almostMaximize, .center,
    ]
}

/// Réglages persistés dans UserDefaults.
final class AppSettings: ObservableObject {
    static let shared = AppSettings()
    static let hotKeysChanged = Notification.Name("CorralHotKeysChanged")

    private let defaults = UserDefaults.standard

    @Published var columns: Int { didSet { defaults.set(columns, forKey: "columns") } }
    @Published var rows: Int { didSet { defaults.set(rows, forKey: "rows") } }
    @Published var gap: Int { didSet { defaults.set(gap, forKey: "gap") } }
    @Published var dragEnabled: Bool { didSet { defaults.set(dragEnabled, forKey: "dragEnabled") } }
    @Published var dragModifier: DragModifier { didSet { defaults.set(dragModifier.rawValue, forKey: "dragModifier") } }
    @Published var blurOverlay: Bool { didSet { defaults.set(blurOverlay, forKey: "blurOverlay") } }
    @Published var showHints: Bool { didSet { defaults.set(showHints, forKey: "showHints") } }
    @Published private(set) var shortcuts: [String: KeyCombo]
    /// Actions dont le raccourci n'a pas pu être enregistré (pris par une autre app)
    @Published var unavailable: Set<String> = []

    private init() {
        let d = UserDefaults.standard
        _columns = Published(wrappedValue: d.object(forKey: "columns") as? Int ?? 6)
        _rows = Published(wrappedValue: d.object(forKey: "rows") as? Int ?? 4)
        _gap = Published(wrappedValue: d.object(forKey: "gap") as? Int ?? 8)
        _dragEnabled = Published(wrappedValue: d.object(forKey: "dragEnabled") as? Bool ?? true)
        _dragModifier = Published(wrappedValue: DragModifier(rawValue: d.string(forKey: "dragModifier") ?? "") ?? .controlCommand)
        _blurOverlay = Published(wrappedValue: d.object(forKey: "blurOverlay") as? Bool ?? true)
        _showHints = Published(wrappedValue: d.object(forKey: "showHints") as? Bool ?? true)
        var stored: [String: KeyCombo]?
        if let data = d.data(forKey: "shortcuts") {
            stored = try? JSONDecoder().decode([String: KeyCombo].self, from: data)
        }
        _shortcuts = Published(wrappedValue: stored ?? AppSettings.defaultShortcuts())
    }

    static func defaultShortcuts() -> [String: KeyCombo] {
        var result: [String: KeyCombo] = [:]
        for action in WindowAction.allCases {
            if let combo = action.defaultCombo { result[action.rawValue] = combo }
        }
        return result
    }

    func combo(for action: WindowAction) -> KeyCombo? {
        shortcuts[action.rawValue]
    }

    /// Assigne un raccourci (nil pour le retirer). Un raccourci déjà utilisé est retiré de l'autre action.
    func setCombo(_ combo: KeyCombo?, for action: WindowAction) {
        var updated = shortcuts
        if let combo = combo {
            for (key, value) in updated where value == combo { updated[key] = nil }
        }
        updated[action.rawValue] = combo
        shortcuts = updated
        persistShortcuts()
    }

    func resetShortcuts() {
        shortcuts = AppSettings.defaultShortcuts()
        persistShortcuts()
    }

    private func persistShortcuts() {
        if let data = try? JSONEncoder().encode(shortcuts) {
            defaults.set(data, forKey: "shortcuts")
        }
        NotificationCenter.default.post(name: AppSettings.hotKeysChanged, object: nil)
    }
}
