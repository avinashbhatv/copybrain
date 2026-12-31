import AppKit

// MARK: - BrandIcon

/// The CopyBrain brain as a menu-bar template image (drawn in code, adapts to light/dark menu bars).
/// Same idea as the app icon: two hemispheres with a few folds.
enum BrandIcon {

    static func menuBarImage(pointSize: CGFloat = 18) -> NSImage {
        let image = NSImage(size: NSSize(width: pointSize, height: pointSize), flipped: false) { rect in
            let s = rect.width / 18
            NSColor.black.setStroke()
            NSColor.black.setFill()

            func blob(cx: CGFloat, cy: CGFloat, rx: CGFloat, ry: CGFloat, bumps: Double, amp: Double, flat: CGFloat = 1) -> NSBezierPath {
                let p = NSBezierPath()
                let steps = 120
                for i in 0...steps {
                    let t = Double(i) / Double(steps) * 2 * .pi
                    let c = cos(t), sn = sin(t)
                    let x = pow(abs(c), 2 / 2.3) * (c < 0 ? -1 : 1)
                    var y = pow(abs(sn), 2 / 2.3) * (sn < 0 ? -1 : 1)
                    if y < 0 { y *= Double(flat) }
                    let w = 1 + amp * sin(bumps * t + 0.6)
                    let pt = NSPoint(x: (cx + CGFloat(x * w) * rx) * s, y: (cy + CGFloat(y * w) * ry) * s)
                    if i == 0 { p.move(to: pt) } else { p.line(to: pt) }
                }
                p.close()
                return p
            }

            // two hemispheres (front view), like the app icon
            for (cx, phase) in [(5.0, 0.4), (13.0, 2.1)] as [(CGFloat, Double)] {
                let h = NSBezierPath()
                let steps = 120
                for i in 0...steps {
                    let t = Double(i) / Double(steps) * 2 * .pi
                    let c = cos(t), sn = sin(t)
                    let x = pow(abs(c), 2 / 2.6) * (c < 0 ? -1 : 1)
                    let y = pow(abs(sn), 2 / 2.6) * (sn < 0 ? -1 : 1)
                    let w = 1 + 0.05 * sin(9 * t + phase)
                    let pt = NSPoint(x: (cx + CGFloat(x * w) * 3.7) * s, y: (9.0 + CGFloat(y * w) * 6.8) * s)
                    if i == 0 { h.move(to: pt) } else { h.line(to: pt) }
                }
                h.close()
                h.lineWidth = 1.1 * s
                h.lineJoinStyle = .round
                h.stroke()
            }

            // a fold on each side
            let folds = NSBezierPath()
            folds.lineWidth = 1.0 * s
            folds.lineCapStyle = .round
            folds.move(to: NSPoint(x: 2.6 * s, y: 10.6 * s))
            folds.curve(to: NSPoint(x: 6.2 * s, y: 9.4 * s), controlPoint1: NSPoint(x: 3.6 * s, y: 12.2 * s), controlPoint2: NSPoint(x: 5.2 * s, y: 8.2 * s))
            folds.move(to: NSPoint(x: 2.8 * s, y: 6.6 * s))
            folds.curve(to: NSPoint(x: 6.0 * s, y: 5.6 * s), controlPoint1: NSPoint(x: 3.8 * s, y: 8.0 * s), controlPoint2: NSPoint(x: 5.0 * s, y: 4.6 * s))
            folds.move(to: NSPoint(x: 15.4 * s, y: 10.6 * s))
            folds.curve(to: NSPoint(x: 11.8 * s, y: 9.4 * s), controlPoint1: NSPoint(x: 14.4 * s, y: 12.2 * s), controlPoint2: NSPoint(x: 12.8 * s, y: 8.2 * s))
            folds.move(to: NSPoint(x: 15.2 * s, y: 6.6 * s))
            folds.curve(to: NSPoint(x: 12.0 * s, y: 5.6 * s), controlPoint1: NSPoint(x: 14.2 * s, y: 8.0 * s), controlPoint2: NSPoint(x: 13.0 * s, y: 4.6 * s))
            folds.stroke()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "CopyBrain"
        return image
    }
}
