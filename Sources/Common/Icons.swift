import AppKit

enum Icons {
    /// Menu bar icon: a Polaroid, a nod to the film.
    static var menuBar: NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { _ in
            let card = NSBezierPath(roundedRect: NSRect(x: 2.5, y: 1.5, width: 13, height: 15), xRadius: 2.2, yRadius: 2.2)
            card.lineWidth = 1.5
            NSColor.black.setStroke()
            card.stroke()
            let photo = NSBezierPath(roundedRect: NSRect(x: 5, y: 6.5, width: 8, height: 7.5), xRadius: 1, yRadius: 1)
            NSColor.black.setFill()
            photo.fill()
            let line = NSBezierPath()
            line.move(to: NSPoint(x: 5.5, y: 3.9))
            line.line(to: NSPoint(x: 10, y: 3.9))
            line.lineWidth = 1.2
            line.lineCapStyle = .round
            line.stroke()
            return true
        }
        image.isTemplate = true
        return image
    }
}
