// Draws the app icon (two Polaroids, a nod to the film) into an .iconset folder.
// Usage: swift Tools/make-icon.swift <output.iconset>
import AppKit

let output = URL(fileURLWithPath: CommandLine.arguments[1])
try? FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

func polaroid(in context: CGContext, center: CGPoint, angle: CGFloat, photo: [NSColor], caption: Bool) {
    let width: CGFloat = 470
    let height: CGFloat = 560
    context.saveGState()
    context.translateBy(x: center.x, y: center.y)
    context.rotate(by: angle * .pi / 180)
    context.setShadow(offset: CGSize(width: 0, height: -14), blur: 36, color: NSColor.black.withAlphaComponent(0.45).cgColor)

    let card = CGRect(x: -width / 2, y: -height / 2, width: width, height: height)
    context.addPath(CGPath(roundedRect: card, cornerWidth: 18, cornerHeight: 18, transform: nil))
    context.setFillColor(NSColor(white: 0.97, alpha: 1).cgColor)
    context.fillPath()
    context.setShadow(offset: .zero, blur: 0)

    let inset: CGFloat = 34
    let picture = CGRect(x: card.minX + inset, y: card.minY + 130, width: width - inset * 2, height: height - 130 - inset)
    context.saveGState()
    context.addPath(CGPath(roundedRect: picture, cornerWidth: 6, cornerHeight: 6, transform: nil))
    context.clip()
    let gradient = CGGradient(
        colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
        colors: photo.map(\.cgColor) as CFArray,
        locations: nil
    )!
    context.drawLinearGradient(gradient, start: CGPoint(x: picture.minX, y: picture.maxY), end: CGPoint(x: picture.maxX, y: picture.minY), options: [])
    // A viewfinder in the picture.
    context.setStrokeColor(NSColor.white.withAlphaComponent(0.9).cgColor)
    context.setLineWidth(14)
    context.setLineCap(.round)
    let corner: CGFloat = 56
    let frame = picture.insetBy(dx: 70, dy: 70)
    for (x, y, dx, dy) in [
        (frame.minX, frame.maxY, 1.0, -1.0), (frame.maxX, frame.maxY, -1.0, -1.0),
        (frame.minX, frame.minY, 1.0, 1.0), (frame.maxX, frame.minY, -1.0, 1.0),
    ] as [(CGFloat, CGFloat, CGFloat, CGFloat)] {
        context.move(to: CGPoint(x: x + dx * corner, y: y))
        context.addLine(to: CGPoint(x: x, y: y))
        context.addLine(to: CGPoint(x: x, y: y + dy * corner))
    }
    context.strokePath()
    context.restoreGState()

    if caption {
        // A handwritten note under the picture.
        context.setStrokeColor(NSColor(calibratedRed: 0.18, green: 0.2, blue: 0.32, alpha: 1).cgColor)
        context.setLineWidth(11)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        let y = card.minY + 66
        context.move(to: CGPoint(x: card.minX + 60, y: y))
        context.addCurve(to: CGPoint(x: card.minX + 170, y: y + 6), control1: CGPoint(x: card.minX + 95, y: y + 30), control2: CGPoint(x: card.minX + 130, y: y - 24))
        context.addCurve(to: CGPoint(x: card.minX + 300, y: y + 2), control1: CGPoint(x: card.minX + 210, y: y + 34), control2: CGPoint(x: card.minX + 250, y: y - 22))
        context.strokePath()
    }
    context.restoreGState()
}

func render(size: Int) -> Data {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let context = NSGraphicsContext.current!.cgContext
    context.scaleBy(x: CGFloat(size) / 1024, y: CGFloat(size) / 1024)

    let tile = CGRect(x: 100, y: 100, width: 824, height: 824)
    context.saveGState()
    context.addPath(CGPath(roundedRect: tile, cornerWidth: 185, cornerHeight: 185, transform: nil))
    context.clip()
    let background = CGGradient(
        colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
        colors: [
            NSColor(calibratedRed: 0.27, green: 0.2, blue: 0.62, alpha: 1).cgColor,
            NSColor(calibratedRed: 0.07, green: 0.06, blue: 0.16, alpha: 1).cgColor,
        ] as CFArray,
        locations: nil
    )!
    context.drawLinearGradient(background, start: CGPoint(x: tile.minX, y: tile.maxY), end: CGPoint(x: tile.maxX, y: tile.minY), options: [])

    polaroid(
        in: context,
        center: CGPoint(x: 560, y: 520),
        angle: 9,
        photo: [NSColor(calibratedRed: 0.35, green: 0.4, blue: 0.5, alpha: 1), NSColor(calibratedRed: 0.2, green: 0.22, blue: 0.3, alpha: 1)],
        caption: false
    )
    polaroid(
        in: context,
        center: CGPoint(x: 485, y: 500),
        angle: -7,
        photo: [
            NSColor(calibratedRed: 1.0, green: 0.62, blue: 0.27, alpha: 1),
            NSColor(calibratedRed: 0.93, green: 0.29, blue: 0.47, alpha: 1),
            NSColor(calibratedRed: 0.42, green: 0.25, blue: 0.85, alpha: 1),
        ],
        caption: true
    )
    context.restoreGState()
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

for points in [16, 32, 128, 256, 512] {
    try render(size: points).write(to: output.appendingPathComponent("icon_\(points)x\(points).png"))
    try render(size: points * 2).write(to: output.appendingPathComponent("icon_\(points)x\(points)@2x.png"))
}
