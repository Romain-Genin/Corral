import AppKit

// Corral — petit gestionnaire de fenêtres pour la barre des menus de macOS.
// Point d'entrée : application sans icône dans le Dock (LSUIElement).

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
