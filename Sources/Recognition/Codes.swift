import AppKit
import Vision

enum Codes {
    static func payloads(_ cg: CGImage) -> [String] {
        let request = VNDetectBarcodesRequest()
        try? VNImageRequestHandler(cgImage: cg).perform([request])
        var seen = Set<String>()
        return (request.results ?? [])
            .compactMap { $0.payloadStringValue }
            .filter { seen.insert($0).inserted }
    }

    static func copy(from image: NSImage) {
        guard let cg = image.cgImage else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            let found = payloads(cg)
            DispatchQueue.main.async {
                guard let firstCode = found.first else {
                    Toast.show("No QR code found", symbol: "qrcode")
                    return
                }
                Clipboard.copy(found.joined(separator: "\n"))
                if found.count > 1 {
                    Toast.show(tr("%d codes copied", found.count), symbol: "qrcode")
                    return
                }
                let isLink = URL(string: firstCode)?.scheme?.hasPrefix("http") == true
                let preview = firstCode.count > 48 ? String(firstCode.prefix(48)) + "…" : firstCode
                Toast.show(tr(isLink ? "Link copied: %@" : "QR copied: %@", preview), symbol: "qrcode")
            }
        }
    }
}
