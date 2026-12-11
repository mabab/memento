import AppKit
import Vision

enum OCR {
    static func recognize(_ cg: CGImage) -> String {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.automaticallyDetectsLanguage = true
        let wanted = ["uk-UA", "en-US", "ru-RU"]
        if let supported = try? request.supportedRecognitionLanguages() {
            request.recognitionLanguages = wanted.filter(supported.contains)
        }
        try? VNImageRequestHandler(cgImage: cg).perform([request])
        let lines = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
        return lines.joined(separator: "\n")
    }

    static func copyText(from image: NSImage) {
        guard let cg = image.cgImage else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            let text = recognize(cg)
            DispatchQueue.main.async {
                if text.isEmpty {
                    Toast.show("No text found", symbol: "text.magnifyingglass")
                    return
                }
                Clipboard.copy(text)
                Toast.show("Text copied", symbol: "text.viewfinder")
            }
        }
    }
}
