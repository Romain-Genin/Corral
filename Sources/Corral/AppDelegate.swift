import AppKit
import ApplicationServices
import Carbon

/// Élément de menu qui exécute une closure.
final class ClosureMenuItem: NSMenuItem {
    private let handler: () -> Void

    init(_ title: String, image: NSImage? = nil, handler: @escaping () -> Void) {
        self.handler = handler
        super.init(title: title, action: #selector(ClosureMenuItem.run), keyEquivalent: "")
        target = self
        self.image = image
    }

    required init(coder: NSCoder) {
        fatalError("init(coder:) n'est pas utilisé")
    }

    @objc private func run() {
        handler()
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem!
    private let grid = GridOverlayController()
    private let dragger = ModifierDragController()
    private let settingsWindow = SettingsWindowController()

    private static let layoutKeys = [kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5,
                                     kVK_ANSI_6, kVK_ANSI_7, kVK_ANSI_8, kVK_ANSI_9]

    // MARK: Cycle de vie

    func applicationDidFinishLaunching(_ notification: Notification) {
        installMainMenu()
        // Délai max. des appels d'accessibilité (une app figée ne bloque pas Corral)
        AXUIElementSetMessagingTimeout(AXUIElementCreateSystemWide(), 1.0)

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.image = Icons.statusBar
            button.toolTip = "Corral"
        }
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        LayoutStore.shared.load()
        registerHotKeys()
        dragger.start()

        NotificationCenter.default.addObserver(self, selector: #selector(hotKeysChanged),
                                               name: AppSettings.hotKeysChanged, object: nil)

        if !UserDefaults.standard.bool(forKey: "didLaunchBefore") {
            UserDefaults.standard.set(true, forKey: "didLaunchBefore")
            settingsWindow.show(pane: .general)
        }
        if !AXPermission.isTrusted {
            AXPermission.prompt()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        HotKeyCenter.shared.unregisterAll()
        dragger.stop()
    }

    /// Menu principal invisible (app sans Dock) : permet ⌘W, ⌘Q, copier/coller dans les champs.
    private func installMainMenu() {
        let main = NSMenu()

        let appItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "Fermer la fenêtre", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        appMenu.addItem(withTitle: "Quitter Corral", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appItem.submenu = appMenu
        main.addItem(appItem)

        let editItem = NSMenuItem()
        let editMenu = NSMenu(title: "Édition")
        editMenu.addItem(withTitle: "Annuler", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "Couper", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copier", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Coller", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Tout sélectionner", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = editMenu
        main.addItem(editItem)

        NSApp.mainMenu = main
    }

    // MARK: Raccourcis

    @objc private func hotKeysChanged() {
        registerHotKeys()
    }

    private func registerHotKeys() {
        let center = HotKeyCenter.shared
        center.unregisterAll()
        var registered: [KeyCombo] = []
        var unavailable = Set<String>()
        for action in WindowAction.allCases {
            guard let combo = AppSettings.shared.combo(for: action) else { continue }
            let ok = center.register(combo) { [weak self] in self?.perform(action) }
            if ok { registered.append(combo) } else { unavailable.insert(action.rawValue) }
        }
        for (index, layout) in LayoutStore.shared.layouts.prefix(9).enumerated() {
            let id = layout.id
            let combo = KeyCombo(AppDelegate.layoutKeys[index], KeyCombo.ctrlOptCmd)
            let ok = center.register(combo) { LayoutStore.shared.apply(id: id) }
            if ok { registered.append(combo) }
        }
        // Raccourcis refusés par macOS (déjà pris par une autre app) : signalés dans les réglages
        AppSettings.shared.unavailable = unavailable
        Sibling.publish(registered: registered)
    }

    private func perform(_ action: WindowAction) {
        guard AXPermission.isTrusted else {
            AXPermission.prompt()
            return
        }
        if action == .grid {
            grid.toggle()
        } else if !grid.isVisible {
            WindowActions.perform(action)
        }
    }

    // MARK: Menu de la barre des menus

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        if !AXPermission.isTrusted {
            menu.addItem(ClosureMenuItem("Autoriser l'accès « Accessibilité »…",
                                         image: Icons.symbol("exclamationmark.triangle")) {
                AXPermission.prompt()
                AXPermission.openSettings()
            })
            menu.addItem(.separator())
        }

        menu.addItem(actionItem(.grid))
        menu.addItem(.separator())

        // Positions les plus courantes directement dans le menu, le reste en sous-menu
        for action in [WindowAction.leftHalf, .rightHalf, .maximize, .center] {
            menu.addItem(actionItem(action))
        }

        let more = NSMenuItem(title: "Autres positions", action: nil, keyEquivalent: "")
        more.image = Icons.symbol("rectangle.split.2x2")
        let moreMenu = NSMenu()
        for (i, section) in WindowAction.shortcutSections.enumerated() {
            if i > 0 { moreMenu.addItem(.separator()) }
            let header = NSMenuItem(title: section.title, action: nil, keyEquivalent: "")
            header.isEnabled = false
            moreMenu.addItem(header)
            for action in section.actions { moreMenu.addItem(actionItem(action)) }
        }
        more.submenu = moreMenu
        menu.addItem(more)

        menu.addItem(.separator())
        let layouts = NSMenuItem(title: "Dispositions", action: nil, keyEquivalent: "")
        layouts.image = Icons.symbol("rectangle.3.group")
        layouts.submenu = layoutsMenu()
        menu.addItem(layouts)

        menu.addItem(.separator())
        let settingsItem = ClosureMenuItem("Réglages…", image: Icons.symbol("gearshape")) { [weak self] in
            self?.settingsWindow.show()
        }
        settingsItem.keyEquivalent = ","
        menu.addItem(settingsItem)

        let quit = ClosureMenuItem("Quitter Corral", image: Icons.symbol("power")) { NSApp.terminate(nil) }
        quit.keyEquivalent = "q"
        menu.addItem(quit)
    }

    private func actionItem(_ action: WindowAction) -> NSMenuItem {
        let item = ClosureMenuItem(action.title, image: Icons.image(for: action)) { [weak self] in
            self?.perform(action)
        }
        if let combo = AppSettings.shared.combo(for: action),
           let key = KeyNames.menuEquivalent(for: combo.keyCode) {
            item.keyEquivalent = key
            item.keyEquivalentModifierMask = combo.cocoaFlags
        }
        return item
    }

    private func layoutsMenu() -> NSMenu {
        let menu = NSMenu()
        let store = LayoutStore.shared

        if store.layouts.isEmpty {
            let empty = NSMenuItem(title: "Aucune disposition enregistrée", action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
        } else {
            for (index, layout) in store.layouts.enumerated() {
                let id = layout.id
                let item = ClosureMenuItem(layout.name, image: Icons.symbol("macwindow.on.rectangle")) {
                    LayoutStore.shared.apply(id: id)
                }
                if index < 9 {
                    item.keyEquivalent = "\(index + 1)"
                    item.keyEquivalentModifierMask = [.control, .option, .command]
                }
                item.toolTip = "\(layout.windows.count) fenêtre(s)"
                menu.addItem(item)
            }
        }

        menu.addItem(.separator())
        menu.addItem(ClosureMenuItem("Enregistrer la disposition actuelle…", image: Icons.symbol("plus")) {
            LayoutActions.saveCurrent()
        })
        menu.addItem(ClosureMenuItem("Gérer les dispositions…", image: Icons.symbol("slider.horizontal.3")) { [weak self] in
            self?.settingsWindow.show(pane: .layouts)
        })
        return menu
    }
}
