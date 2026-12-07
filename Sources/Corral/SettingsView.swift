import AppKit
import Carbon
import Combine
import ServiceManagement
import SwiftUI

/// Lancement à l'ouverture de session (macOS 13+)
enum LoginItem {
    static var isEnabled: Bool { SMAppService.mainApp.status == .enabled }

    static func set(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSLog("Corral : lancement au démarrage impossible : \(error.localizedDescription)")
        }
    }
}

// MARK: - Fenêtre

enum SettingsPane: String, CaseIterable, Identifiable {
    case general, grid, mouse, shortcuts, layouts

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return "Général"
        case .grid: return "Grille"
        case .mouse: return "Souris"
        case .shortcuts: return "Raccourcis"
        case .layouts: return "Dispositions"
        }
    }

    var subtitle: String {
        switch self {
        case .general: return "Autorisations, démarrage et apparence"
        case .grid: return "Nombre de cases et espacement des fenêtres"
        case .mouse: return "Déplacer et redimensionner sans viser la barre de titre"
        case .shortcuts: return "Cliquez sur un raccourci pour le modifier"
        case .layouts: return "Mémorisez et restaurez vos arrangements de fenêtres"
        }
    }

    var symbol: String {
        switch self {
        case .general: return "gearshape.fill"
        case .grid: return "square.grid.3x3.fill"
        case .mouse: return "cursorarrow.motionlines"
        case .shortcuts: return "command"
        case .layouts: return "rectangle.3.group.fill"
        }
    }

    var tint: Color {
        switch self {
        case .general: return .gray
        case .grid: return .blue
        case .mouse: return .purple
        case .shortcuts: return .orange
        case .layouts: return .green
        }
    }
}

final class SettingsNavigation: ObservableObject {
    static let shared = SettingsNavigation()
    @Published var pane: SettingsPane = .general
}

final class SettingsWindowController {
    private var window: NSWindow?

    func show(pane: SettingsPane? = nil) {
        if let pane = pane { SettingsNavigation.shared.pane = pane }
        if window == nil {
            let hosting = NSHostingController(rootView: SettingsView())
            let window = NSWindow(contentViewController: hosting)
            window.title = "Réglages de Corral"
            window.styleMask = [.titled, .closable, .miniaturizable, .fullSizeContentView]
            window.titlebarAppearsTransparent = true
            window.titleVisibility = .hidden
            window.isReleasedWhenClosed = false
            window.setContentSize(NSSize(width: 780, height: 580))
            window.center()
            self.window = window
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}

struct SettingsView: View {
    @ObservedObject private var navigation = SettingsNavigation.shared

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            detail
        }
        .frame(width: 780, height: 580)
        .ignoresSafeArea()
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 2) {
            Spacer().frame(height: 46) // place des boutons de fenêtre
            ForEach(SettingsPane.allCases) { pane in
                SidebarRow(pane: pane, selected: navigation.pane == pane)
                    .contentShape(Rectangle())
                    .onTapGesture { navigation.pane = pane }
            }
            Spacer()
            HStack(spacing: 8) {
                Image(nsImage: NSApp.applicationIconImage)
                    .resizable()
                    .frame(width: 20, height: 20)
                Text("Corral \(appVersion)")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 8)
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 14)
        .frame(width: 210)
        .frame(maxHeight: .infinity)
        .background { VisualEffect(material: .sidebar) }
    }

    private var detail: some View {
        VStack(alignment: .leading, spacing: 0) {
            PaneHeader(pane: navigation.pane)
                .padding(.horizontal, 28)
                .padding(.top, 34)
                .padding(.bottom, 2)
            Group {
                switch navigation.pane {
                case .general: GeneralPane()
                case .grid: GridPane()
                case .mouse: MousePane()
                case .shortcuts: ShortcutsPane()
                case .layouts: LayoutsPane()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

private var appVersion: String {
    Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
}

// MARK: - Composants

struct VisualEffect: NSViewRepresentable {
    var material: NSVisualEffectView.Material

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = .behindWindow
        view.state = .followsWindowActiveState
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
    }
}

/// Pastille colorée avec un symbole, comme dans Réglages Système
struct PaneIcon: View {
    let pane: SettingsPane
    var size: CGFloat = 22

    var body: some View {
        Image(systemName: pane.symbol)
            .font(.system(size: size * 0.52, weight: .semibold))
            .foregroundColor(.white)
            .frame(width: size, height: size)
            .background {
                RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                    .fill(pane.tint.gradient)
            }
    }
}

struct SidebarRow: View {
    let pane: SettingsPane
    let selected: Bool

    var body: some View {
        HStack(spacing: 9) {
            PaneIcon(pane: pane)
            Text(pane.title)
                .font(.system(size: 13, weight: selected ? .semibold : .regular))
                .foregroundColor(selected ? .white : .primary)
            Spacer()
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(selected ? Color.accentColor : Color.clear)
        }
    }
}

struct PaneHeader: View {
    let pane: SettingsPane

    var body: some View {
        HStack(spacing: 12) {
            PaneIcon(pane: pane, size: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(pane.title).font(.title2.weight(.semibold))
                Text(pane.subtitle).font(.callout).foregroundColor(.secondary)
            }
        }
    }
}

/// Touches dessinées comme sur un clavier
struct KeyCaps: View {
    let keys: [String]

    var body: some View {
        HStack(spacing: 3) {
            ForEach(Array(keys.enumerated()), id: \.offset) { _, key in
                Text(key)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .frame(minWidth: 22, minHeight: 22)
                    .padding(.horizontal, key.count > 1 ? 5 : 0)
                    .background {
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(Color(nsColor: .controlBackgroundColor))
                    }
                    .overlay {
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .stroke(Color.primary.opacity(0.18), lineWidth: 1)
                    }
                    .shadow(color: Color.black.opacity(0.1), radius: 0.5, x: 0, y: 1)
            }
        }
    }
}

struct StatusPill: View {
    let ok: Bool

    var body: some View {
        Label(ok ? "Prêt" : "Autorisation requise",
              systemImage: ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
            .font(.callout.weight(.medium))
            .foregroundColor(ok ? .green : .orange)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background {
                Capsule().fill((ok ? Color.green : Color.orange).opacity(0.15))
            }
    }
}

struct ActionIcon: View {
    let action: WindowAction

    var body: some View {
        Group {
            if let image = Icons.image(for: action) {
                Image(nsImage: image).renderingMode(.template)
            } else {
                Color.clear
            }
        }
        .foregroundColor(.accentColor)
        .frame(width: 22, height: 16)
    }
}

// MARK: - Général

struct GeneralPane: View {
    @ObservedObject private var settings = AppSettings.shared
    @State private var trusted = AXPermission.isTrusted
    @State private var launchAtLogin = LoginItem.isEnabled
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        Form {
            Section {
                HStack(spacing: 14) {
                    Image(nsImage: NSApp.applicationIconImage)
                        .resizable()
                        .frame(width: 56, height: 56)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Corral").font(.title3.weight(.semibold))
                        Text("Version \(appVersion)").font(.callout).foregroundColor(.secondary)
                    }
                    Spacer()
                    StatusPill(ok: trusted)
                }
                .padding(.vertical, 4)
            }

            Section {
                LabeledContent("Accessibilité") {
                    if trusted {
                        Text("Autorisée").foregroundColor(.secondary)
                    } else {
                        Button("Autoriser…") {
                            AXPermission.prompt()
                            AXPermission.openSettings()
                        }
                    }
                }
                Toggle("Ouvrir Corral à l'ouverture de session", isOn: Binding(
                    get: { launchAtLogin },
                    set: { value in
                        LoginItem.set(value)
                        launchAtLogin = LoginItem.isEnabled
                    }
                ))
            } header: {
                Text("Système")
            } footer: {
                if !trusted {
                    Text("Sans cette autorisation, Corral ne peut pas déplacer les fenêtres des autres applications.")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
            }

            Section {
                Toggle("Flouter l'arrière-plan", isOn: $settings.blurOverlay)
                Toggle("Afficher l'aide des raccourcis en bas de l'écran", isOn: $settings.showHints)
            } header: {
                Text("Apparence de la grille")
            }
        }
        .formStyle(.grouped)
        .onReceive(timer) { _ in trusted = AXPermission.isTrusted }
    }
}

// MARK: - Grille

struct GridPane: View {
    @ObservedObject private var settings = AppSettings.shared

    var body: some View {
        Form {
            Section {
                HStack(alignment: .center, spacing: 24) {
                    GridSizePicker(columns: $settings.columns, rows: $settings.rows)
                    VStack(alignment: .leading, spacing: 10) {
                        Text("\(settings.columns) × \(settings.rows)")
                            .font(.system(size: 30, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                        Text("Survolez la grille puis cliquez pour choisir les colonnes et les lignes.")
                            .font(.callout)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Stepper("Colonnes : \(settings.columns)", value: $settings.columns, in: 1...16)
                        Stepper("Lignes : \(settings.rows)", value: $settings.rows, in: 1...12)
                    }
                }
                .padding(.vertical, 6)
            } header: {
                Text("Taille de la grille")
            }

            Section {
                LabeledContent("Marge") {
                    HStack {
                        Slider(value: Binding(get: { Double(settings.gap) },
                                              set: { settings.gap = Int($0.rounded()) }),
                               in: 0...40, step: 2)
                            .frame(width: 220)
                        Text("\(settings.gap) pt")
                            .monospacedDigit()
                            .foregroundColor(.secondary)
                            .frame(width: 44, alignment: .trailing)
                    }
                }
                HStack {
                    Spacer()
                    ScreenPreview(columns: settings.columns, rows: settings.rows, gap: settings.gap)
                    Spacer()
                }
                .padding(.vertical, 6)
            } header: {
                Text("Espacement")
            }
        }
        .formStyle(.grouped)
    }
}

/// Sélecteur de taille façon « insérer un tableau » : survoler puis cliquer
struct GridSizePicker: View {
    @Binding var columns: Int
    @Binding var rows: Int
    @State private var hovered: GridCell? = nil

    private let maxColumns = 12
    private let maxRows = 8
    private let cell: CGFloat = 16
    private let spacing: CGFloat = 3
    private let inset: CGFloat = 8

    var body: some View {
        let shownColumns = hovered.map { $0.c + 1 } ?? columns
        let shownRows = hovered.map { $0.r + 1 } ?? rows

        VStack(spacing: spacing) {
            ForEach(0..<maxRows, id: \.self) { r in
                HStack(spacing: spacing) {
                    ForEach(0..<maxColumns, id: \.self) { c in
                        RoundedRectangle(cornerRadius: 3, style: .continuous)
                            .fill(color(c: c, r: r, columns: shownColumns, rows: shownRows))
                            .frame(width: cell, height: cell)
                    }
                }
            }
        }
        .padding(inset)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.primary.opacity(0.05))
        }
        .contentShape(Rectangle())
        .onContinuousHover { phase in
            switch phase {
            case .active(let location):
                let c = Int(((location.x - inset) / (cell + spacing)).rounded(.down))
                let r = Int(((location.y - inset) / (cell + spacing)).rounded(.down))
                if (0..<maxColumns).contains(c) && (0..<maxRows).contains(r) {
                    hovered = GridCell(c: c, r: r)
                } else {
                    hovered = nil
                }
            case .ended:
                hovered = nil
            }
        }
        .onTapGesture {
            if let h = hovered {
                columns = h.c + 1
                rows = h.r + 1
            }
        }
        .animation(.easeOut(duration: 0.08), value: hovered)
    }

    private func color(c: Int, r: Int, columns: Int, rows: Int) -> Color {
        guard c < columns && r < rows else { return Color.primary.opacity(0.1) }
        return hovered == nil ? Color.accentColor : Color.accentColor.opacity(0.7)
    }
}

/// Aperçu d'un écran découpé selon la grille et la marge
struct ScreenPreview: View {
    let columns: Int
    let rows: Int
    let gap: Int

    var body: some View {
        let spacing = CGFloat(gap) * 0.4

        VStack(spacing: 0) {
            Rectangle()
                .fill(Color.primary.opacity(0.15))
                .frame(height: 8)
            VStack(spacing: spacing) {
                ForEach(0..<rows, id: \.self) { _ in
                    HStack(spacing: spacing) {
                        ForEach(0..<columns, id: \.self) { _ in
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(Color.accentColor.opacity(0.55))
                        }
                    }
                }
            }
            .padding(spacing)
        }
        .frame(width: 320, height: 200)
        .background(Color.primary.opacity(0.06))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color.primary.opacity(0.2), lineWidth: 1)
        }
        .animation(.easeOut(duration: 0.15), value: gap)
    }
}

// MARK: - Souris

struct MousePane: View {
    @ObservedObject private var settings = AppSettings.shared
    @State private var siblingHeld = Sibling.heldModifier
    private let timer = Timer.publish(every: 2, on: .main, in: .common).autoconnect()

    var body: some View {
        Form {
            Section {
                Toggle("Déplacer et redimensionner avec les touches de modification", isOn: $settings.dragEnabled)
                Picker("Touches", selection: $settings.dragModifier) {
                    ForEach(DragModifier.allCases) { modifier in
                        Text(modifier.rawValue == siblingHeld ? "\(modifier.label) (\(Sibling.name))" : modifier.label)
                            .tag(modifier)
                    }
                }
                .pickerStyle(.segmented)
                .disabled(!settings.dragEnabled)
                if settings.dragEnabled, let held = siblingHeld, held == settings.dragModifier.rawValue {
                    let alternative = DragModifier.allCases.first { $0.rawValue != held } ?? .controlCommand
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundColor(.orange)
                        Text("\(Sibling.name) utilise aussi \(settings.dragModifier.label) pour ajuster sa zone.")
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer()
                        Button("Utiliser \(alternative.label)") { settings.dragModifier = alternative }
                    }
                }
            }

            Section {
                HStack(spacing: 12) {
                    GestureCard(symbol: "arrow.up.and.down.and.arrow.left.and.right",
                                title: "Déplacer",
                                keys: settings.dragModifier.parts,
                                detail: "Maintenez les touches et bougez la souris : la fenêtre sous le pointeur suit.")
                    GestureCard(symbol: "arrow.up.left.and.arrow.down.right",
                                title: "Redimensionner",
                                keys: settings.dragModifier.parts + ["⇧"],
                                detail: "Ajoutez ⇧ : la fenêtre s'étire depuis le coin le plus proche du pointeur.")
                }
                .padding(.vertical, 4)
                .opacity(settings.dragEnabled ? 1 : 0.45)
            } header: {
                Text("Gestes")
            } footer: {
                Text("Aucun clic n'est nécessaire : relâchez les touches pour terminer.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }
        }
        .formStyle(.grouped)
        .onReceive(timer) { _ in siblingHeld = Sibling.heldModifier }
    }
}

struct GestureCard: View {
    let symbol: String
    let title: String
    let keys: [String]
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.accentColor)
                Spacer()
                KeyCaps(keys: keys)
            }
            Text(title).font(.headline)
            Text(detail)
                .font(.callout)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.primary.opacity(0.05))
        }
    }
}

// MARK: - Raccourcis

struct ShortcutsPane: View {
    @ObservedObject private var settings = AppSettings.shared

    var body: some View {
        Form {
            Section {
                shortcutRow(.grid)
            } header: {
                Text("Grille")
            }

            ForEach(Array(WindowAction.shortcutSections.enumerated()), id: \.offset) { _, section in
                Section {
                    ForEach(section.actions, id: \.self) { action in
                        shortcutRow(action)
                    }
                } header: {
                    Text(section.title)
                }
            }

            Section {
                LabeledContent("Dispositions 1 à 9") {
                    KeyCaps(keys: ["⌃", "⌥", "⌘", "1…9"])
                }
                HStack {
                    Spacer()
                    Button("Rétablir les raccourcis par défaut") {
                        settings.resetShortcuts()
                    }
                }
            } header: {
                Text("Autres")
            }
        }
        .formStyle(.grouped)
    }

    private func shortcutRow(_ action: WindowAction) -> some View {
        HStack(spacing: 10) {
            ActionIcon(action: action)
            Text(action.title)
            if settings.unavailable.contains(action.rawValue) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundColor(.orange)
                    .help("Raccourci déjà utilisé par une autre app : choisissez-en un autre.")
            }
            Spacer()
            KeyComboRecorder(action: action)
        }
    }
}

/// Bouton qui enregistre la prochaine combinaison de touches.
struct KeyComboRecorder: View {
    let action: WindowAction
    @ObservedObject private var settings = AppSettings.shared
    @State private var recording = false
    @State private var monitor: Any?
    @State private var warning: String?

    var body: some View {
        HStack(spacing: 6) {
            Button {
                if recording { stop() } else { start() }
            } label: {
                Group {
                    if let warning = warning {
                        Text(warning)
                            .font(.callout)
                            .foregroundColor(.orange)
                            .padding(.horizontal, 8)
                            .frame(height: 24)
                    } else if recording {
                        Text("Tapez le raccourci…")
                            .font(.callout)
                            .foregroundColor(.accentColor)
                            .padding(.horizontal, 8)
                            .frame(height: 24)
                    } else if let combo = settings.combo(for: action) {
                        KeyCaps(keys: combo.parts)
                    } else {
                        Text("Aucun")
                            .font(.callout)
                            .foregroundColor(.secondary)
                            .padding(.horizontal, 8)
                            .frame(height: 24)
                    }
                }
                .frame(minWidth: 130, alignment: .trailing)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .overlay {
                if recording {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(Color.accentColor, lineWidth: 1.5)
                }
            }
            .help("Cliquez puis tapez une combinaison (Échap pour annuler)")

            Button {
                settings.setCombo(nil, for: action)
            } label: {
                Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
            }
            .buttonStyle(.borderless)
            .opacity(settings.combo(for: action) == nil ? 0 : 1)
            .disabled(settings.combo(for: action) == nil)
            .help("Retirer le raccourci")
        }
        .onDisappear { stop() }
    }

    private func start() {
        // Sinon les raccourcis déjà enregistrés seraient interceptés par Carbon
        HotKeyCenter.shared.unregisterAll()
        recording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if Int(event.keyCode) == kVK_Escape {
                stop()
                return nil
            }
            let modifiers = KeyCombo.carbonModifiers(from: event.modifierFlags)
            if modifiers & UInt32(cmdKey | controlKey | optionKey) == 0 {
                NSSound.beep() // au moins ⌘, ⌃ ou ⌥
                return nil
            }
            let combo = KeyCombo(keyCode: UInt32(event.keyCode), modifiers: modifiers)
            if Sibling.registeredCombos.contains(combo) {
                NSSound.beep()
                stop()
                warning = "Déjà utilisé par \(Sibling.name)"
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { warning = nil }
                return nil
            }
            settings.setCombo(combo, for: action)
            stop()
            return nil
        }
    }

    private func stop() {
        if let monitor = monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        if recording {
            recording = false
            NotificationCenter.default.post(name: AppSettings.hotKeysChanged, object: nil)
        }
    }
}

// MARK: - Dispositions

struct LayoutsPane: View {
    @ObservedObject private var store = LayoutStore.shared
    @State private var newName = ""

    var body: some View {
        Form {
            Section {
                HStack(spacing: 10) {
                    TextField("", text: $newName, prompt: Text("Nom de la disposition"))
                        .textFieldStyle(.roundedBorder)
                        .labelsHidden()
                    Button {
                        LayoutActions.saveCurrent(name: newName.trimmingCharacters(in: .whitespacesAndNewlines))
                        newName = ""
                    } label: {
                        Label("Enregistrer l'actuelle", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                }
            } header: {
                Text("Nouvelle disposition")
            } footer: {
                Text("Mémorise la position de toutes les fenêtres visibles, sur tous les écrans.")
                    .font(.footnote)
                    .foregroundColor(.secondary)
            }

            Section {
                if store.layouts.isEmpty {
                    HStack {
                        Spacer()
                        VStack(spacing: 8) {
                            Image(systemName: "rectangle.3.group")
                                .font(.system(size: 30))
                                .foregroundColor(.secondary)
                            Text("Aucune disposition enregistrée")
                                .foregroundColor(.secondary)
                        }
                        .padding(.vertical, 20)
                        Spacer()
                    }
                } else {
                    ForEach(Array(store.layouts.enumerated()), id: \.element.id) { index, layout in
                        LayoutRow(layout: layout, index: index, count: store.layouts.count)
                    }
                }
            } header: {
                Text("Dispositions enregistrées")
            }

            Section {
                HStack {
                    Button {
                        LayoutActions.importFile()
                    } label: {
                        Label("Importer…", systemImage: "square.and.arrow.down")
                    }
                    Button {
                        LayoutActions.exportAll()
                    } label: {
                        Label("Exporter…", systemImage: "square.and.arrow.up")
                    }
                    .disabled(store.layouts.isEmpty)
                    Spacer()
                }
            }
        }
        .formStyle(.grouped)
    }
}

struct LayoutRow: View {
    let layout: SavedLayout
    let index: Int
    let count: Int

    var body: some View {
        HStack(spacing: 12) {
            LayoutThumbnail(layout: layout)
                .frame(width: 64, height: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(layout.name).font(.body.weight(.medium))
                Text(summary)
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            Spacer()
            if index < 9 {
                KeyCaps(keys: ["⌃", "⌥", "⌘", "\(index + 1)"])
            }
            Button {
                LayoutStore.shared.apply(id: layout.id)
            } label: {
                Image(systemName: "play.fill")
            }
            .help("Appliquer")
            Menu {
                ForEach(ScreenMath.screens, id: \.self) { screen in
                    Button("Appliquer sur « \(screen.localizedName) »") {
                        LayoutStore.shared.apply(id: layout.id, on: screen)
                    }
                }
                Divider()
                Button("Remplacer par la disposition actuelle") {
                    LayoutStore.shared.replaceWindows(id: layout.id, with: LayoutStore.captureWindows())
                }
                Button("Renommer…") { LayoutActions.rename(layout.id) }
                Button("Monter") { LayoutStore.shared.move(id: layout.id, by: -1) }
                    .disabled(index == 0)
                Button("Descendre") { LayoutStore.shared.move(id: layout.id, by: 1) }
                    .disabled(index >= count - 1)
                Divider()
                Button("Supprimer…", role: .destructive) { LayoutActions.delete(layout.id) }
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
        }
        .padding(.vertical, 2)
    }

    private var summary: String {
        let apps = Array(Set(layout.windows.map { $0.appName })).sorted()
        let list = apps.prefix(3).joined(separator: ", ") + (apps.count > 3 ? "…" : "")
        return "\(layout.windows.count) fenêtre(s) · \(list)"
    }
}

/// Vignette : fenêtres de l'écran le plus utilisé de la disposition
struct LayoutThumbnail: View {
    let layout: SavedLayout

    var body: some View {
        let windows = mainScreenWindows
        Canvas { context, size in
            let background = Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 5)
            context.fill(background, with: .color(Color.primary.opacity(0.08)))
            for window in windows {
                let rect = CGRect(x: window.unit.minX * size.width,
                                  y: window.unit.minY * size.height,
                                  width: window.unit.width * size.width,
                                  height: window.unit.height * size.height).insetBy(dx: 1.5, dy: 1.5)
                let path = Path(roundedRect: rect, cornerRadius: 2.5)
                context.fill(path, with: .color(Color.accentColor.opacity(0.3)))
                context.stroke(path, with: .color(Color.accentColor), lineWidth: 1)
            }
        }
        .overlay {
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .stroke(Color.primary.opacity(0.15), lineWidth: 1)
        }
    }

    private var mainScreenWindows: [SavedWindow] {
        let byScreen = Dictionary(grouping: layout.windows, by: { $0.screenIndex })
        let best = byScreen.max { $0.value.count < $1.value.count }?.key ?? 0
        return layout.windows.filter { $0.screenIndex == best }
    }
}
