import AppKit

/// Positions prédéfinies (moitiés, quarts, tiers…) appliquées à la fenêtre active.
enum WindowActions {
    static func perform(_ action: WindowAction) {
        switch action {
        case .grid:
            break // géré par GridOverlayController
        case .nextScreen:
            moveToAdjacentScreen(1)
        case .previousScreen:
            moveToAdjacentScreen(-1)
        case .center:
            center()
        default:
            if let unit = action.unitRect { place(unit: unit) }
        }
    }

    private struct Context {
        let window: ManagedWindow
        let frame: CGRect      // coordonnées AX
        let screen: NSScreen
    }

    private static func focusedContext() -> Context? {
        guard let window = ManagedWindow.focused(),
              let frame = window.frame,
              let screen = ScreenMath.screen(forAX: frame) else {
            NSSound.beep()
            return nil
        }
        return Context(window: window, frame: frame, screen: screen)
    }

    static func place(unit: CGRect) {
        guard let ctx = focusedContext() else { return }
        let target = GridMath.frame(unit: unit, in: ctx.screen.visibleFrame, gap: CGFloat(AppSettings.shared.gap))
        ctx.window.setFrame(ScreenMath.toAX(target))
    }

    static func center() {
        guard let ctx = focusedContext() else { return }
        let area = ctx.screen.visibleFrame
        let width = min(ctx.frame.width, area.width)
        let height = min(ctx.frame.height, area.height)
        let target = CGRect(x: (area.midX - width / 2).rounded(),
                            y: (area.midY - height / 2).rounded(),
                            width: width, height: height)
        ctx.window.setFrame(ScreenMath.toAX(target))
    }

    /// Envoie la fenêtre sur l'écran voisin en conservant sa position relative
    static func moveToAdjacentScreen(_ delta: Int) {
        guard let ctx = focusedContext() else { return }
        let screens = ScreenMath.screens
        guard screens.count > 1, let index = screens.firstIndex(of: ctx.screen) else {
            NSSound.beep()
            return
        }
        let next = screens[(index + delta + screens.count) % screens.count]
        let from = ScreenMath.toAX(ctx.screen.visibleFrame)
        let to = ScreenMath.toAX(next.visibleFrame)
        let f = ctx.frame
        let width = min(f.width / from.width, 1) * to.width
        let height = min(f.height / from.height, 1) * to.height
        var x = to.minX + (f.minX - from.minX) / from.width * to.width
        var y = to.minY + (f.minY - from.minY) / from.height * to.height
        x = clamp(x, to.minX, to.maxX - width)
        y = clamp(y, to.minY, to.maxY - height)
        ctx.window.setFrame(CGRect(x: x.rounded(), y: y.rounded(), width: width.rounded(), height: height.rounded()))
    }
}
