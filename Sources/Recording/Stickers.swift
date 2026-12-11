import AppKit
import CoreImage

/// A picture worn on the face, drawn once as vectors and placed on every frame by the eyes.
struct Sticker {
    let image: CIImage
    /// Width in eye distances.
    let width: CGFloat
    /// The point of the picture, as a share of its size, that sits on the face's anchor.
    let pin: CGPoint
    /// For headwear: how many eye distances above the eyes the pin goes.
    let lift: CGFloat

    init?(_ face: FaceEffect) {
        let drawing: (NSRect) -> Void
        let size: NSSize
        switch face {
        case .sunglasses:
            size = NSSize(width: 600, height: 200)
            drawing = Sticker.sunglasses
            width = 2.1
            pin = CGPoint(x: 0.5, y: 0.52)
            lift = 0
        case .mustache:
            size = NSSize(width: 600, height: 200)
            drawing = Sticker.mustache
            width = 1.5
            pin = CGPoint(x: 0.5, y: 0.7)
            lift = 0
        case .topHat:
            size = NSSize(width: 600, height: 560)
            drawing = Sticker.topHat
            width = 2.8
            pin = CGPoint(x: 0.5, y: 0.06)
            lift = 1.25
        case .crown:
            size = NSSize(width: 600, height: 380)
            drawing = Sticker.crown
            width = 2.2
            pin = CGPoint(x: 0.5, y: 0.04)
            lift = 1.3
        case .catEars:
            size = NSSize(width: 700, height: 300)
            drawing = Sticker.catEars
            width = 2.9
            pin = CGPoint(x: 0.5, y: 0.05)
            lift = 1.15
        case .none, .blur, .pixelate:
            return nil
        }
        let picture = NSImage(size: size, flipped: false) { rect in
            drawing(rect)
            return true
        }
        guard let cg = picture.cgImage else { return nil }
        image = CIImage(cgImage: cg)
    }

    private static func sunglasses(_ rect: NSRect) {
        let frame = NSColor(white: 0.08, alpha: 1)
        for x in [40.0, 330.0] {
            let lens = NSBezierPath(roundedRect: NSRect(x: x, y: 30, width: 230, height: 150), xRadius: 60, yRadius: 60)
            NSGradient(starting: NSColor(white: 0.32, alpha: 0.96), ending: NSColor(white: 0.04, alpha: 0.98))?.draw(in: lens, angle: -90)
            frame.setStroke()
            lens.lineWidth = 12
            lens.stroke()
            let shine = NSBezierPath()
            shine.move(to: NSPoint(x: x + 50, y: 140))
            shine.line(to: NSPoint(x: x + 110, y: 160))
            NSColor.white.withAlphaComponent(0.35).setStroke()
            shine.lineWidth = 10
            shine.lineCapStyle = .round
            shine.stroke()
        }
        let bridge = NSBezierPath()
        bridge.move(to: NSPoint(x: 268, y: 140))
        bridge.curve(to: NSPoint(x: 332, y: 140), controlPoint1: NSPoint(x: 285, y: 165), controlPoint2: NSPoint(x: 315, y: 165))
        let temples = NSBezierPath()
        temples.move(to: NSPoint(x: 0, y: 150))
        temples.line(to: NSPoint(x: 44, y: 150))
        temples.move(to: NSPoint(x: 556, y: 150))
        temples.line(to: NSPoint(x: 600, y: 150))
        frame.setStroke()
        for path in [bridge, temples] {
            path.lineWidth = 12
            path.lineCapStyle = .round
            path.stroke()
        }
    }

    private static func mustache(_ rect: NSRect) {
        let path = NSBezierPath()
        path.move(to: NSPoint(x: 300, y: 150))
        // The right half, then the same shape mirrored.
        path.curve(to: NSPoint(x: 560, y: 120), controlPoint1: NSPoint(x: 380, y: 190), controlPoint2: NSPoint(x: 480, y: 60))
        path.curve(to: NSPoint(x: 520, y: 175), controlPoint1: NSPoint(x: 600, y: 150), controlPoint2: NSPoint(x: 580, y: 190))
        path.curve(to: NSPoint(x: 300, y: 70), controlPoint1: NSPoint(x: 470, y: 30), controlPoint2: NSPoint(x: 360, y: 40))
        path.curve(to: NSPoint(x: 80, y: 175), controlPoint1: NSPoint(x: 240, y: 40), controlPoint2: NSPoint(x: 130, y: 30))
        path.curve(to: NSPoint(x: 40, y: 120), controlPoint1: NSPoint(x: 20, y: 190), controlPoint2: NSPoint(x: 0, y: 150))
        path.curve(to: NSPoint(x: 300, y: 150), controlPoint1: NSPoint(x: 120, y: 60), controlPoint2: NSPoint(x: 220, y: 190))
        path.close()
        NSGradient(starting: NSColor(red: 0.36, green: 0.22, blue: 0.12, alpha: 1), ending: NSColor(red: 0.16, green: 0.09, blue: 0.05, alpha: 1))?.draw(in: path, angle: -90)
    }

    private static func topHat(_ rect: NSRect) {
        let black = NSColor(white: 0.07, alpha: 1)
        let crown = NSBezierPath()
        crown.move(to: NSPoint(x: 120, y: 50))
        crown.line(to: NSPoint(x: 140, y: 540))
        crown.curve(to: NSPoint(x: 460, y: 540), controlPoint1: NSPoint(x: 240, y: 565), controlPoint2: NSPoint(x: 360, y: 565))
        crown.line(to: NSPoint(x: 480, y: 50))
        crown.close()
        NSGradient(colors: [black, NSColor(white: 0.22, alpha: 1), black])?.draw(in: crown, angle: 0)
        NSColor(red: 0.72, green: 0.1, blue: 0.14, alpha: 1).setFill()
        NSBezierPath(rect: NSRect(x: 123, y: 80, width: 354, height: 70)).fill()
        let brim = NSBezierPath(ovalIn: NSRect(x: 0, y: 0, width: 600, height: 100))
        black.setFill()
        brim.fill()
    }

    private static func crown(_ rect: NSRect) {
        let gold = NSGradient(starting: NSColor(red: 1, green: 0.86, blue: 0.35, alpha: 1), ending: NSColor(red: 0.85, green: 0.6, blue: 0.1, alpha: 1))
        let body = NSBezierPath()
        body.move(to: NSPoint(x: 40, y: 0))
        body.line(to: NSPoint(x: 0, y: 300))
        body.line(to: NSPoint(x: 150, y: 170))
        body.line(to: NSPoint(x: 300, y: 370))
        body.line(to: NSPoint(x: 450, y: 170))
        body.line(to: NSPoint(x: 600, y: 300))
        body.line(to: NSPoint(x: 560, y: 0))
        body.close()
        gold?.draw(in: body, angle: -90)
        NSColor(red: 0.6, green: 0.4, blue: 0.05, alpha: 1).setStroke()
        body.lineWidth = 8
        body.stroke()
        for (x, color) in [(160.0, NSColor.systemRed), (300.0, NSColor.systemBlue), (440.0, NSColor.systemGreen)] {
            color.setFill()
            NSBezierPath(ovalIn: NSRect(x: x - 26, y: 50, width: 52, height: 52)).fill()
        }
        for point in [NSPoint(x: 0, y: 300), NSPoint(x: 300, y: 370), NSPoint(x: 600, y: 300)] {
            NSColor(red: 1, green: 0.95, blue: 0.7, alpha: 1).setFill()
            NSBezierPath(ovalIn: NSRect(x: point.x - 18, y: point.y - 28, width: 36, height: 36)).fill()
        }
    }

    private static func catEars(_ rect: NSRect) {
        for (base, tip) in [((40.0, 290.0), 110.0), ((410.0, 660.0), 590.0)] {
            let outer = NSBezierPath()
            outer.move(to: NSPoint(x: base.0, y: 0))
            outer.curve(to: NSPoint(x: tip, y: 300), controlPoint1: NSPoint(x: base.0 + 10, y: 160), controlPoint2: NSPoint(x: tip - 30, y: 280))
            outer.curve(to: NSPoint(x: base.1, y: 0), controlPoint1: NSPoint(x: tip + 60, y: 260), controlPoint2: NSPoint(x: base.1 - 20, y: 120))
            outer.close()
            NSColor(white: 0.18, alpha: 1).setFill()
            outer.fill()
            let inner = NSBezierPath()
            let mid = (base.0 + base.1) / 2
            inner.move(to: NSPoint(x: mid - 70, y: 20))
            inner.curve(to: NSPoint(x: tip, y: 220), controlPoint1: NSPoint(x: mid - 60, y: 120), controlPoint2: NSPoint(x: tip - 20, y: 200))
            inner.curve(to: NSPoint(x: mid + 70, y: 20), controlPoint1: NSPoint(x: tip + 40, y: 190), controlPoint2: NSPoint(x: mid + 60, y: 100))
            inner.close()
            NSColor(red: 0.98, green: 0.62, blue: 0.72, alpha: 1).setFill()
            inner.fill()
        }
    }
}
