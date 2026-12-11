import AppKit

let arguments = CommandLine.arguments
if arguments.count == 3, arguments[1] == "--qr" {
    guard let image = NSImage(contentsOfFile: arguments[2]), let cg = image.cgImage else {
        print("cannot read image")
        exit(1)
    }
    print(Codes.payloads(cg).joined(separator: "\n"))
    exit(0)
}
if arguments.count == 3, arguments[1] == "--ocr" {
    guard let image = NSImage(contentsOfFile: arguments[2]), let cg = image.cgImage else {
        print("cannot read image")
        exit(1)
    }
    print(OCR.recognize(cg))
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
