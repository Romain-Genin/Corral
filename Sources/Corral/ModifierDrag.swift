import AppKit

/// Maintenir les touches choisies (⌃⌘ par défaut) et bouger la souris déplace la fenêtre sous le pointeur ;
/// avec ⇧ en plus, la fenêtre est redimensionnée depuis le coin le plus proche. Aucun clic nécessaire.
final class ModifierDragController {
    private enum Mode { case idle, move, resize }

    private var monitor: Any?
    private var mode: Mode = .idle
    private var window: ManagedWindow?
    private var startMouse: CGPoint = .zero
    private var startFrame: CGRect = .zero
    private var fromLeft = false
    private var fromTop = false

    func start() {
        guard monitor == nil else { return }
        monitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved, .flagsChanged]) { [weak self] event in
            self?.handle(event)
        }
    }

    func stop() {
        if let monitor = monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        end()
    }

    private func handle(_ event: NSEvent) {
        let settings = AppSettings.shared
        guard settings.dragEnabled, AXPermission.isTrusted else {
            if mode != .idle { end() }
            return
        }

        let flags = event.modifierFlags.intersection([.command, .control, .option, .shift])
        let base = settings.dragModifier.flags
        let wanted: Mode
        if flags == base {
            wanted = .move
        } else if flags == base.union(.shift) {
            wanted = .resize
        } else {
            wanted = .idle
        }
        if wanted != mode { begin(wanted) }

        guard mode != .idle, event.type == .mouseMoved, let window = window else { return }
        let p = ScreenMath.mouseAX
        let dx = p.x - startMouse.x
        let dy = p.y - startMouse.y

        switch mode {
        case .move:
            window.setPosition(CGPoint(x: startFrame.minX + dx, y: startFrame.minY + dy))
        case .resize:
            let minWidth: CGFloat = 160
            let minHeight: CGFloat = 100
            var f = startFrame
            if fromLeft {
                let w = max(minWidth, startFrame.width - dx)
                f.origin.x = startFrame.maxX - w
                f.size.width = w
            } else {
                f.size.width = max(minWidth, startFrame.width + dx)
            }
            if fromTop {
                let h = max(minHeight, startFrame.height - dy)
                f.origin.y = startFrame.maxY - h
                f.size.height = h
            } else {
                f.size.height = max(minHeight, startFrame.height + dy)
            }
            window.setPosition(f.origin)
            window.setSize(f.size)
        case .idle:
            break
        }
    }

    private func begin(_ newMode: Mode) {
        guard newMode != .idle else {
            end()
            return
        }
        let p = ScreenMath.mouseAX
        // On garde la même fenêtre quand on passe de « déplacer » à « redimensionner »
        if window == nil { window = ManagedWindow.at(axPoint: p) }
        guard let window = window, let frame = window.frame else {
            end()
            return
        }
        mode = newMode
        startMouse = p
        startFrame = frame
        fromLeft = p.x < frame.midX
        fromTop = p.y < frame.midY
        window.raise()
    }

    private func end() {
        mode = .idle
        window = nil
    }
}
