import AppKit

final class CenteringClipView: NSClipView {
    override func constrainBoundsRect(_ proposedBounds: NSRect) -> NSRect {
        var rect = super.constrainBoundsRect(proposedBounds)
        guard let document = documentView else { return rect }
        if rect.width > document.frame.width {
            rect.origin.x = (document.frame.width - rect.width) / 2
        }
        if rect.height > document.frame.height {
            rect.origin.y = (document.frame.height - rect.height) / 2
        }
        return rect
    }
}

/// The editor's scroll view, used like a whiteboard: pan by dragging, zoom with ⌘-scroll or a pinch.
final class BoardScrollView: NSScrollView {
    private var panStart: (mouse: NSPoint, origin: NSPoint)?

    func beginPan(_ event: NSEvent) {
        panStart = (event.locationInWindow, contentView.bounds.origin)
        NSCursor.closedHand.set()
    }

    func continuePan(_ event: NSEvent) {
        guard let start = panStart else { return }
        let dx = (event.locationInWindow.x - start.mouse.x) / magnification
        let dy = (event.locationInWindow.y - start.mouse.y) / magnification
        let proposed = NSRect(origin: NSPoint(x: start.origin.x - dx, y: start.origin.y + dy), size: contentView.bounds.size)
        contentView.scroll(to: contentView.constrainBoundsRect(proposed).origin)
        reflectScrolledClipView(contentView)
    }

    func endPan() {
        panStart = nil
        window?.invalidateCursorRects(for: self)
        documentView.map { window?.invalidateCursorRects(for: $0) }
    }

    override func otherMouseDown(with event: NSEvent) {
        beginPan(event)
    }

    override func otherMouseDragged(with event: NSEvent) {
        continuePan(event)
    }

    override func otherMouseUp(with event: NSEvent) {
        endPan()
    }

    override func scrollWheel(with event: NSEvent) {
        guard event.modifierFlags.contains(.command), let documentView else {
            super.scrollWheel(with: event)
            return
        }
        let step: CGFloat = event.hasPreciseScrollingDeltas ? 0.01 : 0.1
        let target = magnification * exp(event.scrollingDeltaY * step)
        let point = documentView.convert(event.locationInWindow, from: nil)
        setMagnification(min(max(target, minMagnification), maxMagnification), centeredAt: point)
    }

    /// Fits the rect into the window, never enlarging a small picture past its real size.
    func fit(_ rect: NSRect) {
        magnify(toFit: rect)
        if magnification > 1 {
            setMagnification(1, centeredAt: NSPoint(x: rect.midX, y: rect.midY))
        }
    }

    func zoom(by factor: CGFloat) {
        let visible = contentView.bounds
        let target = min(max(magnification * factor, minMagnification), maxMagnification)
        setMagnification(target, centeredAt: NSPoint(x: visible.midX, y: visible.midY))
    }
}

/// The dotted whiteboard under the picture; dragging it pans.
final class Board: NSView {
    override var isFlipped: Bool { true }

    private var scroll: BoardScrollView? {
        enclosingScrollView as? BoardScrollView
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.underPageBackgroundColor.setFill()
        dirtyRect.fill()

        // Keep the dots at least 16 screen points apart whatever the zoom.
        let magnification = scroll?.magnification ?? 1
        var step: CGFloat = 24
        while step * magnification < 16 {
            step *= 2
        }
        let dot = max(1.5, 2 / magnification)
        var dots: [NSRect] = []
        var y = floor(dirtyRect.minY / step) * step
        while y <= dirtyRect.maxY {
            var x = floor(dirtyRect.minX / step) * step
            while x <= dirtyRect.maxX {
                dots.append(NSRect(x: x - dot / 2, y: y - dot / 2, width: dot, height: dot))
                x += step
            }
            y += step
        }
        NSColor.tertiaryLabelColor.withAlphaComponent(0.4).setFill()
        NSGraphicsContext.current?.cgContext.fill(dots)
    }

    /// The hand only around the picture: overlapping cursor areas are not reliable under magnification.
    override func resetCursorRects() {
        let visible = visibleRect
        guard let picture = subviews.first?.frame else {
            addCursorRect(visible, cursor: .openHand)
            return
        }
        let around = [
            NSRect(x: visible.minX, y: visible.minY, width: visible.width, height: picture.minY - visible.minY),
            NSRect(x: visible.minX, y: picture.maxY, width: visible.width, height: visible.maxY - picture.maxY),
            NSRect(x: visible.minX, y: picture.minY, width: picture.minX - visible.minX, height: picture.height),
            NSRect(x: picture.maxX, y: picture.minY, width: visible.maxX - picture.maxX, height: picture.height),
        ]
        for rect in around {
            let part = rect.intersection(visible)
            if part.width > 0, part.height > 0 {
                addCursorRect(part, cursor: .openHand)
            }
        }
    }

    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(subviews.first)
        scroll?.beginPan(event)
    }

    override func mouseDragged(with event: NSEvent) {
        scroll?.continuePan(event)
    }

    override func mouseUp(with event: NSEvent) {
        scroll?.endPan()
    }
}
