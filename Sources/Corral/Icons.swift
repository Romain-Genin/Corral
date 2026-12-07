import AppKit

/// Petites icônes « gabarit » dessinées en code : elles s'adaptent au thème clair/sombre.
enum Icons {
    /// Mini-schéma d'écran avec la zone occupée par la fenêtre (unit : fractions, origine en haut à gauche)
    static func layout(_ unit: CGRect, size: NSSize = NSSize(width: 18, height: 13)) -> NSImage {
        let image = NSImage(size: size, flipped: true) { rect in
            let outer = rect.insetBy(dx: 0.75, dy: 0.75)
            let frame = NSBezierPath(roundedRect: outer, xRadius: 2.5, yRadius: 2.5)
            frame.lineWidth = 1.2
            NSColor.black.setStroke()
            frame.stroke()

            let inner = outer.insetBy(dx: 2, dy: 2)
            let fill = CGRect(x: inner.minX + unit.minX * inner.width,
                              y: inner.minY + unit.minY * inner.height,
                              width: unit.width * inner.width,
                              height: unit.height * inner.height)
            NSColor.black.setFill()
            NSBezierPath(roundedRect: fill, xRadius: 1.2, yRadius: 1.2).fill()
            return true
        }
        image.isTemplate = true
        return image
    }

    /// Grille 3 × 2 avec un bloc sélectionné : icône de la barre des menus et de l'action « Grille »
    static func grid(size: NSSize = NSSize(width: 18, height: 13)) -> NSImage {
        let image = NSImage(size: size, flipped: true) { rect in
            let outer = rect.insetBy(dx: 0.75, dy: 0.75)
            let frame = NSBezierPath(roundedRect: outer, xRadius: 2.5, yRadius: 2.5)
            frame.lineWidth = 1.2
            NSColor.black.setStroke()
            frame.stroke()

            let inner = outer.insetBy(dx: 2, dy: 2)
            let cellWidth = inner.width / 3
            let cellHeight = inner.height / 2

            // Bloc de 2 × 2 cases « lassé »
            let block = CGRect(x: inner.minX, y: inner.minY, width: cellWidth * 2, height: inner.height)
                .insetBy(dx: 0.5, dy: 0.5)
            NSColor.black.setFill()
            NSBezierPath(roundedRect: block, xRadius: 1.2, yRadius: 1.2).fill()

            // Colonne de droite : cases vides
            for row in 0..<2 {
                let cell = CGRect(x: inner.minX + cellWidth * 2, y: inner.minY + cellHeight * CGFloat(row),
                                  width: cellWidth, height: cellHeight).insetBy(dx: 0.9, dy: 0.9)
                let path = NSBezierPath(roundedRect: cell, xRadius: 0.8, yRadius: 0.8)
                path.lineWidth = 0.9
                path.stroke()
            }
            return true
        }
        image.isTemplate = true
        return image
    }

    static var statusBar: NSImage {
        grid(size: NSSize(width: 20, height: 15))
    }

    static func symbol(_ name: String) -> NSImage? {
        let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)
        image?.isTemplate = true
        return image
    }

    static func image(for action: WindowAction) -> NSImage? {
        if let unit = action.unitRect { return layout(unit) }
        switch action {
        case .grid: return grid()
        case .center: return layout(CGRect(x: 0.22, y: 0.18, width: 0.56, height: 0.64))
        case .nextScreen: return symbol("arrow.right.to.line")
        case .previousScreen: return symbol("arrow.left.to.line")
        default: return nil
        }
    }
}
