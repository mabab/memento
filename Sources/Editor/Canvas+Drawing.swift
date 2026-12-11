import AppKit

extension Canvas {
    // MARK: Drawing

    override func draw(_ dirtyRect: NSRect) {
        paint()
    }

    func paint() {
        NSGraphicsContext.saveGraphicsState()
        if let backdrop {
            let colors = backdrop.colors
            NSGradient(starting: colors.0, ending: colors.1)?.draw(in: bounds, angle: -45)
        }
        let shift = NSAffineTransform()
        shift.translateX(by: offset.x, yBy: offset.y)
        shift.concat()
        paintPicture()
        var number = 0
        for mark in marks {
            if mark.tool == .counter { number += 1 }
            paint(mark, number: number)
        }
        if let draft {
            if draft.tool == .crop {
                paintCropDraft(rect(of: draft))
            } else {
                paint(adjusted(draft), number: number + 1)
            }
        }
        if !rendering, let selected, marks.indices.contains(selected) {
            paintSelection(marks[selected])
        }
        NSGraphicsContext.restoreGraphicsState()
    }

    /// The picture itself, with rounded corners and a shadow when it sits on a background, and the spotlight dimming.
    private func paintPicture() {
        NSGraphicsContext.saveGraphicsState()
        if backdrop != nil, let context = NSGraphicsContext.current?.cgContext {
            let shape = CGPath(roundedRect: crop, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)
            // Shadows are measured on the device, so they are scaled by hand to follow zoom and export.
            let scale = hypot(context.ctm.a, context.ctm.b)
            let blur = (max(crop.width, crop.height) * 0.02 + 10)
            let drop = CGSize(width: 0, height: -blur * 0.4).applying(CGAffineTransform(a: context.ctm.a, b: context.ctm.b, c: context.ctm.c, d: context.ctm.d, tx: 0, ty: 0))
            context.saveGState()
            context.setShadow(offset: drop, blur: blur * scale, color: NSColor.black.withAlphaComponent(0.4).cgColor)
            context.addPath(shape)
            context.setFillColor(NSColor.black.cgColor)
            context.fillPath()
            context.restoreGState()
            context.addPath(shape)
            context.clip()
        }
        image.draw(in: NSRect(origin: .zero, size: image.size))
        paintSpotlights()
        NSGraphicsContext.restoreGraphicsState()
    }

    private func paintSpotlights() {
        var lights = marks.filter { $0.tool == .spotlight }
        if let draft, draft.tool == .spotlight {
            lights.append(draft)
        }
        guard !lights.isEmpty, let context = NSGraphicsContext.current?.cgContext else { return }
        context.saveGState()
        context.beginTransparencyLayer(auxiliaryInfo: nil)
        context.setFillColor(NSColor.black.withAlphaComponent(0.55).cgColor)
        context.fill(crop)
        context.setBlendMode(.clear)
        for light in lights {
            let r = rect(of: light)
            let radius = min(8 * light.size, r.width / 2, r.height / 2)
            context.addPath(CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil))
        }
        context.fillPath()
        context.endTransparencyLayer()
        context.restoreGState()
    }

    func paint(_ mark: Mark, number: Int) {
        switch mark.tool {
        case .arrow:
            paintArrow(mark)
        case .rect:
            let path = NSBezierPath(roundedRect: rect(of: mark), xRadius: 4 * mark.size, yRadius: 4 * mark.size)
            path.lineWidth = lineWidth * mark.size
            mark.color.setStroke()
            path.stroke()
            if !mark.text.isEmpty {
                paintComment(mark)
            }
        case .highlight:
            guard let context = NSGraphicsContext.current?.cgContext else { return }
            context.saveGState()
            context.setBlendMode(.multiply)
            let r = rect(of: mark)
            let radius = min(3 * mark.size, r.height / 2)
            context.addPath(CGPath(roundedRect: r, cornerWidth: radius, cornerHeight: radius, transform: nil))
            context.setFillColor(mark.color.withAlphaComponent(0.5).cgColor)
            context.fillPath()
            context.restoreGState()
        case .counter:
            paintCounter(mark, number: number)
            if !mark.text.isEmpty {
                paintComment(mark)
            }
        case .blur:
            if mark.style == .box {
                NSColor(white: 0.12, alpha: 1).setFill()
                NSBezierPath(roundedRect: rect(of: mark), xRadius: 3 * mark.size, yRadius: 3 * mark.size).fill()
                return
            }
            NSGraphicsContext.saveGraphicsState()
            NSBezierPath(rect: rect(of: mark)).addClip()
            pixelated.draw(in: NSRect(origin: .zero, size: image.size))
            NSGraphicsContext.restoreGraphicsState()
        case .text:
            if mark.style == .box {
                let plate = NSBezierPath(roundedRect: textBounds(mark), xRadius: 6 * mark.size, yRadius: 6 * mark.size)
                mark.color.setFill()
                plate.fill()
            }
            (mark.text as NSString).draw(at: mark.start, withAttributes: textAttributes(mark.color, size: mark.size, style: mark.style))
        case .measure:
            paintMeasure(mark)
        case .select, .crop, .spotlight, .picker:
            break
        }
    }

    private func paintArrow(_ mark: Mark) {
        let dx = mark.end.x - mark.start.x
        let dy = mark.end.y - mark.start.y
        let length = hypot(dx, dy)
        guard length > 1 else { return }

        let angle = atan2(dy, dx)
        let head = min(length, 20 * mark.size)
        let spread = CGFloat.pi / 7
        let base = CGPoint(x: mark.end.x - cos(angle) * head * 0.8, y: mark.end.y - sin(angle) * head * 0.8)

        mark.color.set()
        let line = NSBezierPath()
        line.move(to: mark.start)
        line.line(to: base)
        line.lineWidth = lineWidth * mark.size
        line.lineCapStyle = .round
        line.stroke()

        let tip = NSBezierPath()
        tip.move(to: mark.end)
        tip.line(to: CGPoint(x: mark.end.x - cos(angle - spread) * head, y: mark.end.y - sin(angle - spread) * head))
        tip.line(to: CGPoint(x: mark.end.x - cos(angle + spread) * head, y: mark.end.y - sin(angle + spread) * head))
        tip.close()
        tip.fill()
    }

    private func paintCounter(_ mark: Mark, number: Int) {
        let r = counterRect(mark)
        let circle = NSBezierPath(ovalIn: r)
        mark.color.setFill()
        circle.fill()
        circle.lineWidth = 2 * mark.size
        contrast(to: mark.color).withAlphaComponent(0.9).setStroke()
        circle.stroke()
        let label = "\(number)" as NSString
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: (number > 9 ? 13 : 16) * mark.size, weight: .bold),
            .foregroundColor: contrast(to: mark.color),
        ]
        let size = label.size(withAttributes: attributes)
        label.draw(at: CGPoint(x: r.midX - size.width / 2, y: r.midY - size.height / 2), withAttributes: attributes)
    }

    private func paintMeasure(_ mark: Mark) {
        let r = rect(of: mark)
        let width = 2 * mark.size
        mark.color.setStroke()
        if r.width < 0.5 || r.height < 0.5 {
            let line = NSBezierPath()
            line.move(to: mark.start)
            line.line(to: mark.end)
            line.lineWidth = width
            line.stroke()
            // Ticks across both ends.
            let tick = 7 * mark.size
            let horizontal = r.height < 0.5
            for p in [mark.start, mark.end] {
                let end = NSBezierPath()
                if horizontal {
                    end.move(to: CGPoint(x: p.x, y: p.y - tick))
                    end.line(to: CGPoint(x: p.x, y: p.y + tick))
                } else {
                    end.move(to: CGPoint(x: p.x - tick, y: p.y))
                    end.line(to: CGPoint(x: p.x + tick, y: p.y))
                }
                end.lineWidth = width
                end.stroke()
            }
        } else {
            let box = NSBezierPath(rect: r)
            box.lineWidth = width
            box.setLineDash([6 * mark.size, 4 * mark.size], count: 2, phase: 0)
            box.stroke()
        }
        let label = measureLabel(mark) as NSString
        let attributes = measureAttributes(mark)
        let plate = measureLabelRect(mark)
        mark.color.setFill()
        NSBezierPath(roundedRect: plate, xRadius: plate.height / 2, yRadius: plate.height / 2).fill()
        let size = label.size(withAttributes: attributes)
        label.draw(at: CGPoint(x: plate.midX - size.width / 2, y: plate.midY - size.height / 2), withAttributes: attributes)
    }

    private func paintCropDraft(_ kept: NSRect) {
        let shade = NSBezierPath(rect: crop)
        shade.appendRect(kept)
        shade.windingRule = .evenOdd
        NSColor.black.withAlphaComponent(0.5).setFill()
        shade.fill()
        let outline = NSBezierPath(rect: kept)
        outline.lineWidth = 1.5 / magnification
        NSColor.white.setStroke()
        outline.stroke()
    }

    private func paintSelection(_ mark: Mark) {
        let unit = 1 / magnification
        let outline = NSBezierPath(rect: bounds(of: mark).insetBy(dx: -4 * unit, dy: -4 * unit))
        outline.lineWidth = 1.5 * unit
        outline.setLineDash([5 * unit, 3 * unit], count: 2, phase: 0)
        NSColor.controlAccentColor.setStroke()
        outline.stroke()
        for point in handles(of: mark) {
            let knob = NSBezierPath(ovalIn: NSRect(x: point.x - 5 * unit, y: point.y - 5 * unit, width: 10 * unit, height: 10 * unit))
            NSColor.white.setFill()
            knob.fill()
            knob.lineWidth = 1.5 * unit
            NSColor.controlAccentColor.setStroke()
            knob.stroke()
        }
    }
}
