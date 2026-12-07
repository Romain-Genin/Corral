import AppKit
import UniformTypeIdentifiers

/// Boîtes de dialogue simples (NSAlert)
enum Dialogs {
    static func askText(title: String, message: String, value: String, button: String) -> String? {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: button)
        alert.addButton(withTitle: "Annuler")
        let field = NSTextField(string: value)
        field.frame = NSRect(x: 0, y: 0, width: 280, height: 24)
        alert.accessoryView = field
        alert.window.initialFirstResponder = field
        NSApp.activate(ignoringOtherApps: true)
        guard alert.runModal() == .alertFirstButtonReturn else { return nil }
        let text = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    static func confirm(title: String, message: String, button: String) -> Bool {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.addButton(withTitle: button)
        alert.addButton(withTitle: "Annuler")
        NSApp.activate(ignoringOtherApps: true)
        return alert.runModal() == .alertFirstButtonReturn
    }

    static func message(_ title: String, _ text: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }
}

/// Actions sur les dispositions, partagées entre le menu et les réglages
enum LayoutActions {
    /// Mémorise les fenêtres visibles. Sans nom, une boîte de dialogue le demande.
    static func saveCurrent(name: String? = nil) {
        guard AXPermission.isTrusted else {
            AXPermission.prompt()
            return
        }
        // Capture avant toute boîte de dialogue (qui active Corral)
        let windows = LayoutStore.captureWindows()
        guard !windows.isEmpty else {
            Dialogs.message("Aucune fenêtre à enregistrer", "Aucune fenêtre visible n'a été trouvée.")
            return
        }
        var finalName = name ?? ""
        if finalName.isEmpty {
            let suggested = "Disposition \(LayoutStore.shared.layouts.count + 1)"
            guard let asked = Dialogs.askText(title: "Enregistrer la disposition",
                                              message: "\(windows.count) fenêtre(s) seront mémorisées.",
                                              value: suggested,
                                              button: "Enregistrer") else { return }
            finalName = asked
        }
        LayoutStore.shared.add(name: finalName, windows: windows)
    }

    static func rename(_ id: UUID) {
        guard let layout = LayoutStore.shared.layouts.first(where: { $0.id == id }),
              let name = Dialogs.askText(title: "Renommer la disposition", message: "",
                                         value: layout.name, button: "Renommer") else { return }
        LayoutStore.shared.rename(id: id, to: name)
    }

    static func delete(_ id: UUID) {
        guard let layout = LayoutStore.shared.layouts.first(where: { $0.id == id }) else { return }
        if Dialogs.confirm(title: "Supprimer « \(layout.name) » ?",
                           message: "Cette action est définitive.",
                           button: "Supprimer") {
            LayoutStore.shared.delete(id: id)
        }
    }

    static func exportAll() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "corral-dispositions.json"
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try LayoutStore.shared.export(to: url)
        } catch {
            Dialogs.message("Export impossible", error.localizedDescription)
        }
    }

    static func importFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            let count = try LayoutStore.shared.importLayouts(from: url)
            Dialogs.message("Import terminé", "\(count) disposition(s) importée(s).")
        } catch {
            Dialogs.message("Import impossible", error.localizedDescription)
        }
    }
}
