import AppKit
import Vision

enum Redactor {
    private enum Kind {
        case plain, card, ip
    }

    private static let rules: [(Kind, NSRegularExpression)] = {
        let patterns: [(Kind, String)] = [
        (.plain, #"[A-Z0-9._%+\-]+@[A-Z0-9.\-]+\.[A-Z]{2,}"#),
        (.plain, #"\beyJ[A-Za-z0-9_\-]{5,}\.[A-Za-z0-9_\-]{5,}\.[A-Za-z0-9_\-]{5,}"#),
        (.plain, #"\b(?:sk|pk|rk)[-_][A-Za-z0-9_\-]{16,}"#),
        (.plain, #"\bgh[pousr]_[A-Za-z0-9]{20,}"#),
        (.plain, #"\bgithub_pat_[A-Za-z0-9_]{20,}"#),
        (.plain, #"\bAKIA[0-9A-Z]{16}\b"#),
        (.plain, #"\bxox[abprs]-[A-Za-z0-9\-]{10,}"#),
        (.plain, #"\bAIza[0-9A-Za-z_\-]{30,}"#),
        (.card, #"\b(?:\d[ \-]?){12,18}\d\b"#),
        (.plain, #"\+\d[\d ()\-]{7,}\d"#),
        (.ip, #"\b(?:\d{1,3}\.){3}\d{1,3}\b"#),
        (.plain, #"\b(?=[A-Za-z0-9_\-]*\d)(?=[A-Za-z0-9_\-]*[A-Za-z])[A-Za-z0-9_\-]{32,}\b"#),
        ]
        return patterns.compactMap { kind, pattern in
            (try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive])).map { (kind, $0) }
        }
    }()

    /// The parts of a line of text that look private.
    static func ranges(in text: String) -> [Range<String.Index>] {
        var found: [Range<String.Index>] = []
        let whole = NSRange(text.startIndex..., in: text)
        for (kind, regex) in rules {
            for match in regex.matches(in: text, range: whole) {
                guard let range = Range(match.range, in: text) else { continue }
                let value = String(text[range])
                if kind == .card, !passesLuhn(value) { continue }
                if kind == .ip, !isAddress(value) { continue }
                if found.contains(where: { $0.overlaps(range) }) { continue }
                found.append(range)
            }
        }
        return found
    }

    /// Boxes around private text, normalised with the origin at the bottom left, as Vision gives them.
    static func boxes(in cg: CGImage) -> [CGRect] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        try? VNImageRequestHandler(cgImage: cg).perform([request])
        var boxes: [CGRect] = []
        for observation in request.results ?? [] {
            guard let candidate = observation.topCandidates(1).first else { continue }
            for range in ranges(in: candidate.string) {
                if let box = try? candidate.boundingBox(for: range)?.boundingBox {
                    boxes.append(box)
                }
            }
        }
        return boxes
    }

    private static func passesLuhn(_ value: String) -> Bool {
        let digits = value.compactMap(\.wholeNumberValue)
        guard (13...19).contains(digits.count) else { return false }
        var sum = 0
        for (index, digit) in digits.reversed().enumerated() {
            if index % 2 == 1 {
                let doubled = digit * 2
                sum += doubled > 9 ? doubled - 9 : doubled
            } else {
                sum += digit
            }
        }
        return sum % 10 == 0
    }

    private static func isAddress(_ value: String) -> Bool {
        let parts = value.split(separator: ".").compactMap { Int($0) }
        return parts.count == 4 && parts.allSatisfy { (0...255).contains($0) }
    }
}
