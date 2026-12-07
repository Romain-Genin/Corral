import AppKit
import Combine

/// Position mémorisée d'une fenêtre, relative à la zone utile de son écran.
struct SavedWindow: Codable {
    var bundleID: String
    var appName: String
    var title: String
    var screenName: String
    var screenIndex: Int
    var unit: CGRect   // fractions de l'écran, origine en haut à gauche
}

struct SavedLayout: Codable, Identifiable {
    var id: UUID
    var name: String
    var created: Date
    var windows: [SavedWindow]
}

/// Dispositions enregistrées (~/Library/Application Support/Corral/layouts.json).
final class LayoutStore: ObservableObject {
    static let shared = LayoutStore()

    @Published private(set) var layouts: [SavedLayout] = []

    private static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }()

    private static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    private var fileURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("Corral", isDirectory: true).appendingPathComponent("layouts.json")
    }

    // MARK: Persistance

    func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? LayoutStore.decoder.decode([SavedLayout].self, from: data) else { return }
        layouts = decoded
    }

    private func save() {
        do {
            try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            try LayoutStore.encoder.encode(layouts).write(to: fileURL, options: .atomic)
        } catch {
            NSLog("Corral : impossible d'enregistrer les dispositions : \(error.localizedDescription)")
        }
        // Les raccourcis ⌃⌥⌘1…9 dépendent de l'ordre des dispositions
        NotificationCenter.default.post(name: AppSettings.hotKeysChanged, object: nil)
    }

    func export(to url: URL) throws {
        try LayoutStore.encoder.encode(layouts).write(to: url, options: .atomic)
    }

    @discardableResult
    func importLayouts(from url: URL) throws -> Int {
        let data = try Data(contentsOf: url)
        var incoming = try LayoutStore.decoder.decode([SavedLayout].self, from: data)
        let existing = Set(layouts.map { $0.id })
        for i in incoming.indices where existing.contains(incoming[i].id) {
            incoming[i].id = UUID()
        }
        layouts.append(contentsOf: incoming)
        save()
        return incoming.count
    }

    // MARK: Édition

    func add(name: String, windows: [SavedWindow]) {
        layouts.append(SavedLayout(id: UUID(), name: name, created: Date(), windows: windows))
        save()
    }

    func replaceWindows(id: UUID, with windows: [SavedWindow]) {
        guard let i = layouts.firstIndex(where: { $0.id == id }) else { return }
        layouts[i].windows = windows
        save()
    }

    func rename(id: UUID, to name: String) {
        guard let i = layouts.firstIndex(where: { $0.id == id }) else { return }
        layouts[i].name = name
        save()
    }

    func move(id: UUID, by delta: Int) {
        guard let i = layouts.firstIndex(where: { $0.id == id }) else { return }
        let j = i + delta
        guard layouts.indices.contains(j) else { return }
        layouts.swapAt(i, j)
        save()
    }

    func delete(id: UUID) {
        layouts.removeAll { $0.id == id }
        save()
    }

    // MARK: Capture / application

    /// Photographie la position de toutes les fenêtres visibles
    static func captureWindows() -> [SavedWindow] {
        let screens = ScreenMath.screens
        var result: [SavedWindow] = []
        for app in NSWorkspace.shared.runningApplications {
            guard app.activationPolicy == .regular,
                  !app.isHidden,
                  app.processIdentifier != getpid(),
                  let bundleID = app.bundleIdentifier else { continue }
            for window in ManagedWindow.windows(of: app) {
                guard window.isStandard, !window.isMinimized,
                      let f = window.frame,
                      let screen = ScreenMath.screen(forAX: f) else { continue }
                let area = ScreenMath.toAX(screen.visibleFrame)
                let unit = CGRect(x: (f.minX - area.minX) / area.width,
                                  y: (f.minY - area.minY) / area.height,
                                  width: f.width / area.width,
                                  height: f.height / area.height)
                result.append(SavedWindow(bundleID: bundleID,
                                          appName: app.localizedName ?? bundleID,
                                          title: window.title ?? "",
                                          screenName: screen.localizedName,
                                          screenIndex: screens.firstIndex(of: screen) ?? 0,
                                          unit: unit))
            }
        }
        return result
    }

    /// Replace les fenêtres. Si `screen` est fourni, toute la disposition est appliquée sur cet écran.
    func apply(id: UUID, on screen: NSScreen? = nil) {
        guard let layout = layouts.first(where: { $0.id == id }) else { return }
        guard AXPermission.isTrusted else {
            AXPermission.prompt()
            return
        }
        let running = NSWorkspace.shared.runningApplications
        let byApp = Dictionary(grouping: layout.windows, by: { $0.bundleID })

        for (bundleID, saved) in byApp {
            guard let app = running.first(where: { $0.bundleIdentifier == bundleID }) else { continue }
            if app.isHidden { app.unhide() }
            var available = ManagedWindow.windows(of: app).filter { $0.isStandard && !$0.isMinimized }
            var unmatched: [SavedWindow] = []

            // 1. même titre de fenêtre, 2. sinon dans l'ordre
            for entry in saved {
                if !entry.title.isEmpty, let i = available.firstIndex(where: { $0.title == entry.title }) {
                    place(available.remove(at: i), entry, on: screen)
                } else {
                    unmatched.append(entry)
                }
            }
            for entry in unmatched {
                guard !available.isEmpty else { break }
                place(available.removeFirst(), entry, on: screen)
            }
        }
    }

    private func place(_ window: ManagedWindow, _ entry: SavedWindow, on override: NSScreen?) {
        guard let screen = override ?? resolveScreen(for: entry) else { return }
        let area = ScreenMath.toAX(screen.visibleFrame)
        let frame = CGRect(x: area.minX + entry.unit.minX * area.width,
                           y: area.minY + entry.unit.minY * area.height,
                           width: min(entry.unit.width, 1) * area.width,
                           height: min(entry.unit.height, 1) * area.height)
        window.setFrame(frame.integral)
        window.raise()
    }

    private func resolveScreen(for entry: SavedWindow) -> NSScreen? {
        let screens = ScreenMath.screens
        if screens.indices.contains(entry.screenIndex),
           screens[entry.screenIndex].localizedName == entry.screenName {
            return screens[entry.screenIndex]
        }
        return screens.first(where: { $0.localizedName == entry.screenName }) ?? NSScreen.main
    }
}
