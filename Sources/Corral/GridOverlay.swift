import AppKit
import Carbon
import QuartzCore

/// Fenêtre transparente plein écran qui accueille la grille.
final class OverlayWindow: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    static func make(for screen: NSScreen) -> OverlayWindow {
        let window = OverlayWindow(contentRect: screen.frame, styleMask: [.borderless],
                                   backing: .buffered, defer: false)
        window.setFrame(screen.frame, display: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.level = .screenSaver
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        window.isReleasedWhenClosed = false
        window.hidesOnDeactivate = false
        window.acceptsMouseMovedEvents = true
        window.isMovable = false
        window.appearance = NSAppearance(named: .darkAqua)
        window.alphaValue = 0
        return window
    }
}

/// Application dont on place la fenêtre (affichée dans le badge de sélection)
struct OverlayTarget {
    let appName: String
    let icon: NSImage?
}

/// Affiche une grille sur chaque écran : on « lasse » des cases à la souris (ou au clavier)
/// et la fenêtre active prend exactement cette zone.
final class GridOverlayController {
    private var overlays: [(window: OverlayWindow, view: GridOverlayView)] = []
    private var target: ManagedWindow?
    private var activeIndex = 0

    var isVisible: Bool { !overlays.isEmpty }

    func toggle() {
        if isVisible { cancel() } else { show() }
    }

    func show() {
        guard let window = ManagedWindow.focused() else {
            NSSound.beep()
            return
        }
        target = window
        let settings = AppSettings.shared
        let app = NSRunningApplication(processIdentifier: window.pid)
        let info = OverlayTarget(appName: app?.localizedName ?? "Fenêtre", icon: app?.icon)
        let frameAX = window.frame
        let windowScreen = frameAX.flatMap { ScreenMath.screen(forAX: $0) }

        activeIndex = 0
        for (index, screen) in ScreenMath.screens.enumerated() {
            let overlay = OverlayWindow.make(for: screen)
            let size = screen.frame.size

            let container: NSView
            if settings.blurOverlay {
                let effect = NSVisualEffectView(frame: NSRect(origin: .zero, size: size))
                effect.material = .fullScreenUI
                effect.blendingMode = .behindWindow
                effect.state = .active
                container = effect
            } else {
                container = NSView(frame: NSRect(origin: .zero, size: size))
            }

            let view = GridOverlayView(screen: screen,
                                       cols: settings.columns,
                                       rows: settings.rows,
                                       gap: CGFloat(settings.gap),
                                       target: info,
                                       showHints: settings.showHints,
                                       dimAlpha: settings.blurOverlay ? 0.18 : 0.4)
            view.frame = container.bounds
            view.autoresizingMask = [.width, .height]
            view.controller = self
            container.addSubview(view)
            overlay.contentView = container

            if screen == windowScreen, let f = frameAX {
                activeIndex = index
                let cocoaFrame = ScreenMath.toCocoa(f)
                view.currentWindowFrame = cocoaFrame
                view.setSelection(GridMath.selection(covering: cocoaFrame,
                                                     in: screen.visibleFrame,
                                                     cols: settings.columns,
                                                     rows: settings.rows),
                                  animated: false)
            }
            overlays.append((window: overlay, view: view))
        }

        NSApp.activate(ignoringOtherApps: true)
        for overlay in overlays { overlay.window.orderFrontRegardless() }
        focus(index: activeIndex)

        let windows = overlays.map { $0.window }
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.16
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            for window in windows { window.animator().alphaValue = 1 }
        }, completionHandler: nil)
    }

    private func focus(index: Int) {
        guard overlays.indices.contains(index) else { return }
        activeIndex = index
        for (i, overlay) in overlays.enumerated() { overlay.view.isActive = (i == index) }
        let overlay = overlays[index]
        overlay.window.makeKeyAndOrderFront(nil)
        overlay.window.makeFirstResponder(overlay.view)
    }

    func activate(_ view: GridOverlayView) {
        if let index = overlays.firstIndex(where: { $0.view === view }) { focus(index: index) }
    }

    /// Passe la sélection sur l'écran suivant / précédent
    func cycleScreen(by delta: Int) {
        guard overlays.count > 1 else { return }
        let current = overlays[activeIndex].view
        let next = (activeIndex + delta + overlays.count) % overlays.count
        let moved = current.selection ?? GridSelection(anchor: GridCell(c: 0, r: 0), cursor: GridCell(c: 0, r: 0))
        current.setSelection(nil, animated: false)
        overlays[next].view.setSelection(moved, animated: false)
        focus(index: next)
    }

    func commit(from view: GridOverlayView) {
        guard let target = target, let selection = view.selection else {
            cancel()
            return
        }
        let unit = selection.unitRect(cols: view.cols, rows: view.rows)
        let frame = GridMath.frame(unit: unit, in: view.displayScreen.visibleFrame, gap: view.gap)
        close()
        target.setFrame(ScreenMath.toAX(frame))
        target.focus()
    }

    func cancel() {
        let previous = target
        close()
        previous?.focus()
    }

    /// Fondu de sortie, puis retrait des fenêtres
    private func close() {
        let windows = overlays.map { $0.window }
        overlays.removeAll()
        target = nil
        for window in windows { window.ignoresMouseEvents = true }
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.14
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            for window in windows { window.animator().alphaValue = 0 }
        }, completionHandler: {
            for window in windows { window.orderOut(nil) }
        })
    }
}

/// Vue qui ne capte pas la souris (les clics vont à la grille en dessous)
class PassthroughView: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

/// Étiquette affichée au centre de la sélection : icône de l'app, nom, dimensions.
final class SelectionBadge: PassthroughView {
    private let iconView = NSImageView()
    private let titleLabel = NSTextField(labelWithString: "")
    private let detailLabel = NSTextField(labelWithString: "")

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer?.backgroundColor = NSColor.black.withAlphaComponent(0.55).cgColor
        layer?.borderColor = NSColor.white.withAlphaComponent(0.12).cgColor
        layer?.borderWidth = 1

        iconView.imageScaling = .scaleProportionallyUpOrDown
        titleLabel.font = .systemFont(ofSize: 15, weight: .semibold)
        titleLabel.textColor = .white
        titleLabel.lineBreakMode = .byTruncatingTail
        detailLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        detailLabel.textColor = NSColor.white.withAlphaComponent(0.75)

        addSubview(iconView)
        addSubview(titleLabel)
        addSubview(detailLabel)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) n'est pas utilisé")
    }

    func configure(icon: NSImage?, title: String) {
        iconView.image = icon
        titleLabel.stringValue = title
    }

    /// Met à jour le texte, dispose les éléments et renvoie la taille nécessaire.
    /// En mode compact, seules les dimensions sont affichées.
    func update(detail: String, compact: Bool) -> CGSize {
        detailLabel.stringValue = detail
        iconView.isHidden = compact
        titleLabel.isHidden = compact
        let detailSize = detailLabel.intrinsicContentSize
        let size: CGSize

        if compact {
            size = CGSize(width: ceil(detailSize.width) + 20, height: ceil(detailSize.height) + 12)
            detailLabel.frame = CGRect(x: 10, y: 6, width: ceil(detailSize.width), height: ceil(detailSize.height))
        } else {
            let titleSize = titleLabel.intrinsicContentSize
            let textWidth = ceil(min(max(titleSize.width, detailSize.width), 260))
            let iconSide: CGFloat = 36
            size = CGSize(width: 12 + iconSide + 10 + textWidth + 16, height: 56)
            iconView.frame = CGRect(x: 12, y: (size.height - iconSide) / 2, width: iconSide, height: iconSide)
            detailLabel.frame = CGRect(x: 58, y: 10, width: textWidth, height: ceil(detailSize.height))
            titleLabel.frame = CGRect(x: 58, y: 12 + ceil(detailSize.height), width: textWidth, height: ceil(titleSize.height))
        }
        layer?.cornerRadius = min(14, size.height / 2)
        return size
    }
}

/// Vue de la grille d'un écran.
final class GridOverlayView: NSView {
    weak var controller: GridOverlayController?
    let displayScreen: NSScreen
    let cols: Int
    let rows: Int
    let gap: CGFloat
    private let showHints: Bool
    private let dimAlpha: CGFloat

    /// Cadre actuel de la fenêtre (Cocoa, global), dessiné en pointillés
    var currentWindowFrame: CGRect? = nil { didSet { needsDisplay = true } }
    private(set) var selection: GridSelection? = nil
    var isActive = false {
        didSet {
            needsDisplay = true
            updateSelectionStyle()
        }
    }
    private var hover: GridCell? = nil { didSet { if hover != oldValue { needsDisplay = true } } }
    private var dragging = false

    private let selectionView = PassthroughView()
    private let badge = SelectionBadge(frame: .zero)

    init(screen: NSScreen, cols: Int, rows: Int, gap: CGFloat, target: OverlayTarget, showHints: Bool, dimAlpha: CGFloat) {
        self.displayScreen = screen
        self.cols = max(1, cols)
        self.rows = max(1, rows)
        self.gap = gap
        self.showHints = showHints
        self.dimAlpha = dimAlpha
        super.init(frame: NSRect(origin: .zero, size: screen.frame.size))
        wantsLayer = true
        layerContentsRedrawPolicy = .onSetNeedsDisplay

        selectionView.wantsLayer = true
        selectionView.layer?.cornerRadius = 12
        selectionView.layer?.borderWidth = 2.5
        selectionView.isHidden = true
        addSubview(selectionView)

        badge.configure(icon: target.icon, title: target.appName)
        badge.isHidden = true
        addSubview(badge)

        updateSelectionStyle()
        addTrackingArea(NSTrackingArea(rect: .zero,
                                       options: [.mouseMoved, .mouseEnteredAndExited, .activeAlways, .inVisibleRect],
                                       owner: self,
                                       userInfo: nil))
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) n'est pas utilisé")
    }

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// Zone utile de l'écran (sans barre des menus ni Dock), en coordonnées de la vue
    private var gridRect: CGRect {
        let visible = displayScreen.visibleFrame
        let full = displayScreen.frame
        return CGRect(x: visible.minX - full.minX, y: visible.minY - full.minY,
                      width: visible.width, height: visible.height)
    }

    private func cell(at point: CGPoint) -> GridCell {
        let g = gridRect
        let c = Int(((point.x - g.minX) / g.width * CGFloat(cols)).rounded(.down))
        let r = Int(((g.maxY - point.y) / g.height * CGFloat(rows)).rounded(.down))
        return GridCell(c: clamp(c, 0, cols - 1), r: clamp(r, 0, rows - 1))
    }

    // MARK: Sélection

    private func updateSelectionStyle() {
        let accent = NSColor.controlAccentColor
        selectionView.layer?.backgroundColor = accent.withAlphaComponent(isActive ? 0.32 : 0.2).cgColor
        selectionView.layer?.borderColor = accent.withAlphaComponent(isActive ? 1 : 0.6).cgColor
        let glow = NSShadow()
        glow.shadowColor = accent.withAlphaComponent(isActive ? 0.7 : 0.3)
        glow.shadowBlurRadius = 22
        glow.shadowOffset = .zero
        selectionView.shadow = glow
    }

    func setSelection(_ newValue: GridSelection?, animated: Bool) {
        selection = newValue
        guard let sel = newValue else {
            selectionView.isHidden = true
            badge.isHidden = true
            return
        }

        let frame = GridMath.frame(unit: sel.unitRect(cols: cols, rows: rows), in: gridRect, gap: gap)
        let detail = "\(Int(frame.width)) × \(Int(frame.height))  ·  \(sel.maxC - sel.minC + 1)×\(sel.maxR - sel.minR + 1)"
        func fits(_ size: CGSize) -> Bool { size.width + 20 <= frame.width && size.height + 20 <= frame.height }
        var badgeSize = badge.update(detail: detail, compact: false)
        if !fits(badgeSize) { badgeSize = badge.update(detail: detail, compact: true) }
        let badgeFrame = CGRect(x: (frame.midX - badgeSize.width / 2).rounded(),
                                y: (frame.midY - badgeSize.height / 2).rounded(),
                                width: badgeSize.width, height: badgeSize.height)

        let wasHidden = selectionView.isHidden
        selectionView.isHidden = false
        badge.isHidden = !fits(badgeSize)

        if animated && !wasHidden {
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.12
                context.timingFunction = CAMediaTimingFunction(name: .easeOut)
                context.allowsImplicitAnimation = true
                self.selectionView.animator().frame = frame
                self.badge.animator().frame = badgeFrame
            }, completionHandler: nil)
        } else {
            selectionView.frame = frame
            badge.frame = badgeFrame
        }
    }

    // MARK: Dessin

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(isActive ? dimAlpha : dimAlpha + 0.15).setFill()
        bounds.fill(using: .copy)

        // Cases
        let cellGap = max(gap, 8)
        for r in 0..<rows {
            for c in 0..<cols {
                let cellSelection = GridSelection(anchor: GridCell(c: c, r: r), cursor: GridCell(c: c, r: r))
                let rect = GridMath.frame(unit: cellSelection.unitRect(cols: cols, rows: rows), in: gridRect, gap: cellGap)
                let path = NSBezierPath(roundedRect: rect, xRadius: 10, yRadius: 10)
                let hovered = !dragging && hover == GridCell(c: c, r: r)
                NSColor.white.withAlphaComponent(hovered ? 0.16 : 0.06).setFill()
                path.fill()
                NSColor.white.withAlphaComponent(hovered ? 0.45 : 0.16).setStroke()
                path.lineWidth = 1
                path.stroke()
            }
        }

        // Position actuelle de la fenêtre, en pointillés
        if let current = currentWindowFrame {
            let local = current.offsetBy(dx: -displayScreen.frame.minX, dy: -displayScreen.frame.minY)
            let path = NSBezierPath(roundedRect: local.insetBy(dx: 1, dy: 1), xRadius: 10, yRadius: 10)
            let dash: [CGFloat] = [8, 6]
            path.setLineDash(dash, count: dash.count, phase: 0)
            path.lineWidth = 2
            NSColor.white.withAlphaComponent(0.55).setStroke()
            path.stroke()
        }

        if isActive {
            if showHints { drawHints() }
        } else {
            drawScreenName()
        }
    }

    /// Barre d'aide en bas : touches dessinées comme sur un clavier
    private func drawHints() {
        let items: [(key: String?, text: String)] = [
            (nil, "Glissez sur la grille"),
            ("←↑↓→", "déplacer"),
            ("⇧", "agrandir"),
            ("↩", "valider"),
            ("⇥", "autre écran"),
            ("esc", "annuler"),
        ]
        let textAttributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12.5, weight: .medium),
            .foregroundColor: NSColor.white.withAlphaComponent(0.85),
        ]
        let keyAttributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 11.5, weight: .semibold),
            .foregroundColor: NSColor.white,
        ]
        let pieces: [(key: NSAttributedString?, text: NSAttributedString)] = items.map { item in
            (key: item.key.map { NSAttributedString(string: $0, attributes: keyAttributes) },
             text: NSAttributedString(string: item.text, attributes: textAttributes))
        }

        let keyHeight: CGFloat = 20
        let keyPadding: CGFloat = 6
        let keyTextSpacing: CGFloat = 6
        let itemSpacing: CGFloat = 18
        func keyWidth(_ key: NSAttributedString) -> CGFloat { max(key.size().width + keyPadding * 2, keyHeight) }

        var total: CGFloat = 0
        for (i, piece) in pieces.enumerated() {
            if let key = piece.key { total += keyWidth(key) + keyTextSpacing }
            total += piece.text.size().width
            if i < pieces.count - 1 { total += itemSpacing }
        }

        let g = gridRect
        let height: CGFloat = 36
        let bar = CGRect(x: (g.midX - total / 2 - 18).rounded(), y: g.minY + 22, width: total + 36, height: height)
        let barPath = NSBezierPath(roundedRect: bar, xRadius: height / 2, yRadius: height / 2)
        NSColor.black.withAlphaComponent(0.6).setFill()
        barPath.fill()
        NSColor.white.withAlphaComponent(0.12).setStroke()
        barPath.lineWidth = 1
        barPath.stroke()

        var x = bar.minX + 18
        for piece in pieces {
            if let key = piece.key {
                let width = keyWidth(key)
                let keyRect = CGRect(x: x, y: bar.midY - keyHeight / 2, width: width, height: keyHeight)
                let keyPath = NSBezierPath(roundedRect: keyRect, xRadius: 5, yRadius: 5)
                NSColor.white.withAlphaComponent(0.16).setFill()
                keyPath.fill()
                NSColor.white.withAlphaComponent(0.3).setStroke()
                keyPath.stroke()
                let keySize = key.size()
                key.draw(at: CGPoint(x: keyRect.midX - keySize.width / 2, y: keyRect.midY - keySize.height / 2))
                x += width + keyTextSpacing
            }
            let textSize = piece.text.size()
            piece.text.draw(at: CGPoint(x: x, y: bar.midY - textSize.height / 2))
            x += textSize.width + itemSpacing
        }
    }

    /// Sur les écrans inactifs : nom de l'écran et invitation à cliquer
    private func drawScreenName() {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .center
        let title = NSAttributedString(string: displayScreen.localizedName + "\n", attributes: [
            .font: NSFont.systemFont(ofSize: 22, weight: .semibold),
            .foregroundColor: NSColor.white.withAlphaComponent(0.8),
            .paragraphStyle: paragraph,
        ])
        let subtitle = NSAttributedString(string: "Cliquez ou appuyez sur ⇥ pour placer la fenêtre ici", attributes: [
            .font: NSFont.systemFont(ofSize: 14, weight: .medium),
            .foregroundColor: NSColor.white.withAlphaComponent(0.55),
            .paragraphStyle: paragraph,
        ])
        let text = NSMutableAttributedString(attributedString: title)
        text.append(subtitle)
        let g = gridRect
        let box = CGSize(width: min(g.width - 40, 600), height: .greatestFiniteMagnitude)
        let height = text.boundingRect(with: box, options: [.usesLineFragmentOrigin], context: nil).height
        let rect = CGRect(x: g.midX - box.width / 2, y: g.midY - height / 2, width: box.width, height: height)
        text.draw(with: rect, options: [.usesLineFragmentOrigin], context: nil)
    }

    // MARK: Souris

    override func mouseMoved(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        hover = gridRect.contains(p) ? cell(at: p) : nil
    }

    override func mouseExited(with event: NSEvent) {
        hover = nil
    }

    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        guard gridRect.contains(p) else {
            controller?.cancel()
            return
        }
        controller?.activate(self)
        let c = cell(at: p)
        dragging = true
        needsDisplay = true
        setSelection(GridSelection(anchor: c, cursor: c), animated: true)
    }

    override func mouseDragged(with event: NSEvent) {
        guard dragging, var current = selection else { return }
        let c = cell(at: convert(event.locationInWindow, from: nil))
        guard c != current.cursor else { return }
        current.cursor = c
        setSelection(current, animated: true)
    }

    override func mouseUp(with event: NSEvent) {
        guard dragging else { return }
        dragging = false
        controller?.commit(from: self)
    }

    override func rightMouseDown(with event: NSEvent) {
        controller?.cancel()
    }

    // MARK: Clavier

    override func keyDown(with event: NSEvent) {
        let shift = event.modifierFlags.contains(.shift)
        switch Int(event.keyCode) {
        case kVK_Escape:
            controller?.cancel()
        case kVK_Return, kVK_ANSI_KeypadEnter, kVK_Space:
            controller?.commit(from: self)
        case kVK_Tab:
            controller?.cycleScreen(by: shift ? -1 : 1)
        case kVK_LeftArrow:
            step(-1, 0, extend: shift)
        case kVK_RightArrow:
            step(1, 0, extend: shift)
        case kVK_UpArrow:
            step(0, -1, extend: shift)
        case kVK_DownArrow:
            step(0, 1, extend: shift)
        default:
            super.keyDown(with: event)
        }
    }

    /// Flèches : déplace la sélection. ⇧ + flèches : agrandit/réduit depuis le coin « curseur ».
    private func step(_ dc: Int, _ dr: Int, extend: Bool) {
        var s = selection ?? GridSelection(anchor: GridCell(c: 0, r: 0), cursor: GridCell(c: 0, r: 0))
        if extend {
            s.cursor.c = clamp(s.cursor.c + dc, 0, cols - 1)
            s.cursor.r = clamp(s.cursor.r + dr, 0, rows - 1)
        } else {
            let mc = clamp(dc, -s.minC, cols - 1 - s.maxC)
            let mr = clamp(dr, -s.minR, rows - 1 - s.maxR)
            s.anchor.c += mc
            s.cursor.c += mc
            s.anchor.r += mr
            s.cursor.r += mr
        }
        setSelection(s, animated: true)
    }
}
