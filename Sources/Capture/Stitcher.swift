import AppKit

/// Glues consecutive frames of a scrolled area into one tall image by matching rows.
final class Stitcher {
    enum Step {
        case first, moved, still, lost, full
    }

    /// Row hashes in a few vertical bands. Bands vote on the shift, so a part that scrolls on its own
    /// (an editor's minimap, a sidebar) cannot spoil the match.
    private struct Rows {
        let bands: [[UInt64]]
        let blank: [[Bool]]
    }

    private static let bandCount = 4

    private var first: CGImage?
    private var last: CGImage?
    private var reference: Rows?
    private var strips: [CGImage] = []
    private var footer: Int?
    private(set) var pixelHeight = 0
    private let limit = 40_000

    func add(_ image: CGImage) -> Step {
        guard let rows = Stitcher.rows(of: image) else { return .lost }
        guard let reference, let first else {
            self.first = image
            self.last = image
            self.reference = rows
            pixelHeight = image.height
            return .first
        }
        guard pixelHeight < limit else { return .full }
        guard image.width == first.width, image.height == first.height else { return .lost }
        if Stitcher.isStill(reference, rows) { return .still }

        let height = image.height
        let header = Stitcher.staticRows(reference, rows, fromTop: true, limit: height / 3)
        let bottom = Stitcher.staticRows(reference, rows, fromTop: false, limit: height / 3)
        guard let dy = Stitcher.offset(from: reference, to: rows, skipTop: header.count, skipBottom: bottom.count) else {
            return .lost
        }

        let fixed = footer ?? (bottom.meaningful ? min(bottom.count, height - dy - 1) : 0)
        guard height - fixed - dy >= 0, let strip = Stitcher.copy(image, rows: (height - fixed - dy)..<(height - fixed)) else {
            return .lost
        }
        footer = fixed
        strips.append(strip)
        last = image
        self.reference = rows
        pixelHeight += dy
        return .moved
    }

    func compose(scale: CGFloat) -> NSImage? {
        guard let output = composedImage() else { return nil }
        return NSImage(cgImage: output, size: NSSize(width: CGFloat(output.width) / scale, height: CGFloat(output.height) / scale))
    }

    func composedImage() -> CGImage? {
        guard let first, let last else { return nil }
        let width = first.width
        let height = first.height
        let fixed = footer ?? 0
        let total = height + strips.reduce(0) { $0 + $1.height }
        guard let context = bitmapContext(width: width, height: total, space: first.colorSpace) else { return nil }

        var top = total
        func put(_ part: CGImage?) {
            guard let part else { return }
            top -= part.height
            context.draw(part, in: CGRect(x: 0, y: top, width: part.width, height: part.height))
        }
        put(first.cropping(to: CGRect(x: 0, y: 0, width: width, height: height - fixed)))
        strips.forEach(put)
        if fixed > 0 {
            put(last.cropping(to: CGRect(x: 0, y: height - fixed, width: width, height: fixed)))
        }
        return context.makeImage()
    }

    private static func rows(of image: CGImage) -> Rows? {
        let width = image.width
        let height = image.height
        guard
            width > 0, height > 0,
            let context = CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let data = context.data else { return nil }
        let pixels = data.bindMemory(to: UInt32.self, capacity: width * height)

        // Both side edges are left out: overlay scrollbars and window borders change there while scrolling.
        let margin = min(width / 12, 48)
        let usable = max(bandCount, width - margin * 2)
        var bands: [[UInt64]] = []
        var blank: [[Bool]] = []
        for band in 0..<bandCount {
            let start = min(width - 1, margin + usable * band / bandCount)
            let end = min(width, max(start + 1, margin + usable * (band + 1) / bandCount))
            var hashes = [UInt64](repeating: 0, count: height)
            var uniform = [Bool](repeating: true, count: height)
            for y in 0..<height {
                let row = pixels + y * width
                let firstPixel = row[start] & 0xF0F0_F0F0
                var hash: UInt64 = 0xCBF2_9CE4_8422_2325
                var same = true
                for x in start..<end {
                    let value = row[x] & 0xF0F0_F0F0
                    if value != firstPixel { same = false }
                    hash = (hash ^ UInt64(value)) &* 0x100_0000_01B3
                }
                hashes[y] = hash
                uniform[y] = same
            }
            bands.append(hashes)
            blank.append(uniform)
        }
        return Rows(bands: bands, blank: blank)
    }

    /// Still when most bands that show anything have not moved.
    private static func isStill(_ a: Rows, _ b: Rows) -> Bool {
        var voting = 0
        var still = 0
        for band in 0..<bandCount {
            var considered = 0
            var equal = 0
            for i in b.bands[band].indices where !b.blank[band][i] {
                considered += 1
                if a.bands[band][i] == b.bands[band][i] { equal += 1 }
            }
            guard considered >= 8 else { continue }
            voting += 1
            if equal * 100 >= considered * 95 { still += 1 }
        }
        return voting == 0 || still * 2 >= voting
    }

    /// The shift most bands agree on, comparing only the rows between the sticky header and footer.
    private static func offset(from a: Rows, to b: Rows, skipTop: Int, skipBottom: Int) -> Int? {
        var tally: [Int: (count: Int, score: Int)] = [:]
        for band in 0..<bandCount {
            guard let found = offset(a.bands[band], b.bands[band], blank: b.blank[band], skipTop: skipTop, skipBottom: skipBottom) else {
                continue
            }
            let entry = tally[found.dy] ?? (0, 0)
            tally[found.dy] = (entry.count + 1, entry.score + found.score)
        }
        let winner = tally.max { lhs, rhs in
            (lhs.value.count, lhs.value.score) < (rhs.value.count, rhs.value.score)
        }
        return winner?.key
    }

    private static func offset(_ old: [UInt64], _ new: [UInt64], blank: [Bool], skipTop: Int, skipBottom: Int) -> (dy: Int, score: Int)? {
        let height = min(old.count, new.count)
        let minOverlap = max(12, height / 10)
        guard height - minOverlap >= 1 else { return nil }

        var best: (dy: Int, score: Int)?
        old.withUnsafeBufferPointer { old in
            new.withUnsafeBufferPointer { new in
                blank.withUnsafeBufferPointer { blank in
                    for dy in 1...(height - minOverlap) {
                        var score = 0
                        var considered = 0
                        let end = min(height - dy, height - skipBottom - dy)
                        guard end > skipTop else { continue }
                        for i in skipTop..<end where !blank[i] {
                            considered += 1
                            if new[i] == old[i + dy] { score += 1 }
                        }
                        if considered >= 8, score > (best?.score ?? 0), score * 10 >= considered * 7 {
                            best = (dy, score)
                        }
                    }
                }
            }
        }
        return best
    }

    /// Rows at the top or bottom that stay in place while the content moves: a sticky header or footer.
    private static func staticRows(_ a: Rows, _ b: Rows, fromTop: Bool, limit: Int) -> (count: Int, meaningful: Bool) {
        let height = b.bands[0].count
        var count = 0
        var meaningful = false
        while count < limit {
            let row = fromTop ? count : height - 1 - count
            guard (0..<bandCount).allSatisfy({ a.bands[$0][row] == b.bands[$0][row] }) else { break }
            if (0..<bandCount).contains(where: { !b.blank[$0][row] }) { meaningful = true }
            count += 1
        }
        return (count, meaningful)
    }

    private static func copy(_ image: CGImage, rows range: Range<Int>) -> CGImage? {
        guard
            !range.isEmpty,
            let cropped = image.cropping(to: CGRect(x: 0, y: range.lowerBound, width: image.width, height: range.count)),
            let context = bitmapContext(width: cropped.width, height: cropped.height, space: image.colorSpace)
        else { return nil }
        context.draw(cropped, in: CGRect(x: 0, y: 0, width: cropped.width, height: cropped.height))
        return context.makeImage()
    }
}

/// The picture turned a quarter: clockwise maps the right edge to the bottom, so sideways scrolling
/// stitches like vertical scrolling.
func rotated(_ image: CGImage, clockwise: Bool) -> CGImage? {
    let width = image.width
    let height = image.height
    guard let context = bitmapContext(width: height, height: width, space: image.colorSpace) else { return nil }
    if clockwise {
        context.translateBy(x: 0, y: CGFloat(width))
        context.rotate(by: -.pi / 2)
    } else {
        context.translateBy(x: CGFloat(height), y: 0)
        context.rotate(by: .pi / 2)
    }
    context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
    return context.makeImage()
}
