import AppKit
import AVFoundation
import Carbon.HIToolbox
import CoreImage
import ScreenCaptureKit
import ServiceManagement
import Vision

// MARK: - Capture

enum Capture {
    /// Interactive area capture; Space switches to picking a window, shadow included.
    static func area(_ completion: @escaping (NSImage?) -> Void) {
        run(["-i", "-x"], completion)
    }

    static func window(_ completion: @escaping (NSImage?) -> Void) {
        run(["-i", "-W", "-x"], completion)
    }

    /// The whole screen under the mouse.
    static func screen(_ completion: @escaping (NSImage?) -> Void) {
        let mouse = NSEvent.mouseLocation
        let index = NSScreen.screens.firstIndex { $0.frame.contains(mouse) } ?? 0
        run(["-x", "-D", "\(index + 1)"], completion)
    }

    /// A fixed area given in Cocoa screen coordinates.
    static func rect(_ rect: NSRect, _ completion: @escaping (NSImage?) -> Void) {
        let top = (NSScreen.screens.first?.frame.maxY ?? 0) - rect.maxY
        let spec = [rect.minX, top, rect.width, rect.height].map { String(Int($0.rounded())) }.joined(separator: ",")
        run(["-x", "-R", spec], completion)
    }

    private static func run(_ options: [String], _ completion: @escaping (NSImage?) -> Void) {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("memento-\(UUID().uuidString).png")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
        process.arguments = options + [url.path]
        process.terminationHandler = { _ in
            let data = try? Data(contentsOf: url)
            try? FileManager.default.removeItem(at: url)
            DispatchQueue.main.async {
                completion(data.flatMap { NSImage(data: $0) })
            }
        }
        do {
            try process.run()
        } catch {
            completion(nil)
        }
    }
}

extension NSImage {
    var cgImage: CGImage? {
        cgImage(forProposedRect: nil, context: nil, hints: nil)
    }

    var pngData: Data? {
        guard let cg = cgImage else { return nil }
        let rep = NSBitmapImageRep(cgImage: cg)
        rep.size = size
        return rep.representation(using: .png, properties: [:])
    }
}

func bitmapContext(width: Int, height: Int, space: CGColorSpace?) -> CGContext? {
    let info = CGImageAlphaInfo.premultipliedLast.rawValue
    let candidates = [space, CGColorSpace(name: CGColorSpace.sRGB)].compactMap { $0 }
    for candidate in candidates {
        let context = CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: candidate,
            bitmapInfo: info
        )
        if let context { return context }
    }
    return nil
}

func symbol(_ name: String, _ description: String, size: CGFloat = 13) -> NSImage {
    let image = NSImage(systemSymbolName: name, accessibilityDescription: tr(description)) ?? NSImage()
    return image.withSymbolConfiguration(.init(pointSize: size, weight: .medium)) ?? image
}

extension NSMenuItem {
    /// macOS 27 hides menu item images unless asked to show them.
    func setSymbol(_ name: String) {
        image = NSImage(systemSymbolName: name, accessibilityDescription: title)
        if #available(macOS 27.0, *) {
            preferredImageVisibility = .visible
        }
    }
}

extension NSMenu {
    @discardableResult
    func add(_ title: String, _ symbolName: String, _ action: Selector?, key: String = "", target: AnyObject? = nil) -> NSMenuItem {
        let item = addItem(withTitle: tr(title), action: action, keyEquivalent: key)
        item.setSymbol(symbolName)
        item.target = target
        return item
    }
}

// MARK: - Language

enum Language: String, CaseIterable {
    case system, english, ukrainian
}

/// The interface speaks English or Ukrainian; by default it follows the system's first language.
enum Localization {
    private static let key = "language"

    static var choice: Language {
        get { UserDefaults.standard.string(forKey: key).flatMap(Language.init) ?? .system }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: key) }
    }

    static var isUkrainian: Bool {
        switch choice {
        case .english: return false
        case .ukrainian: return true
        case .system: return Locale.preferredLanguages.first?.hasPrefix("uk") ?? false
        }
    }

    static var locale: Locale {
        Locale(identifier: isUkrainian ? "uk_UA" : "en_US")
    }

    /// "3 секунди", "5 секунд": Ukrainian counts need three forms.
    static func seconds(_ count: Int) -> String {
        guard isUkrainian else { return count == 1 ? "1 second" : "\(count) seconds" }
        let last = count % 10
        let lastTwo = count % 100
        if last == 1, lastTwo != 11 { return "\(count) секунда" }
        if (2...4).contains(last), !(12...14).contains(lastTwo) { return "\(count) секунди" }
        return "\(count) секунд"
    }

    static let ukrainian: [String: String] = [
        // Notifications
        "Could not save": "Не вдалося зберегти",
        "Saved to Pictures/Memento": "Збережено в Зображення/Memento",
        "No text found": "Тексту не знайдено",
        "Text copied": "Текст скопійовано",
        "No QR code found": "QR-коду не знайдено",
        "%d codes copied": "Скопійовано кодів: %d",
        "Link copied: %@": "Посилання скопійовано: %@",
        "QR copied: %@": "QR скопійовано: %@",
        "Copied: paste into %@ with ⌘V": "Скопійовано: вставте в %@ через ⌘V",
        "Copied": "Скопійовано",
        "Copied %@": "Скопійовано %@",
        "Size %d%%": "Розмір %d%%",
        "Looking for sensitive data…": "Шукаю чутливі дані…",
        "No sensitive data found": "Чутливих даних не знайдено",
        "Hid 1 item": "Сховано 1 фрагмент",
        "Hid %d items": "Сховано фрагментів: %d",
        "The picture would be too big": "Картинка вийде завелика",
        "No picture on the clipboard": "У буфері немає картинки",
        "Could not start scrolling capture": "Не вдалося почати довгий знімок",
        "Allow Screen Recording for Memento in System Settings": "Дозвольте Memento запис екрана в Системних параметрах",
        "Allow Accessibility for Memento to scroll automatically": "Дозвольте Memento універсальний доступ, щоб прокручувати автоматично",
        "Could not capture this area": "Не вдалося зняти цю область",
        "Could not follow this page: try scrolling by hand": "Сторінка не піддається: спробуйте прокручувати вручну",
        "Shortcut taken by another app: %@": "Цю комбінацію клавіш уже зайняла інша програма: %@",
        "Memento lives in the menu bar. ⇧⌘2 captures an area": "Memento живе в рядку меню. ⇧⌘2 знімає область",
        "This capture is gone": "Цього знімка вже немає",
        "History cleared": "Історію очищено",
        "Could not change Launch at Login": "Не вдалося змінити запуск під час входу",
        "Language: %@": "Мова: %@",

        // Buttons and tips on pinned pictures and the corner thumbnail
        "Copy": "Копіювати",
        "Copy text": "Копіювати текст",
        "Copy Text": "Копіювати текст",
        "Read QR code": "Прочитати QR-код",
        "Read QR Code": "Прочитати QR-код",
        "Edit": "Редагувати",
        "Save": "Зберегти",
        "Share": "Поділитися",
        "Share…": "Поділитися…",
        "Close": "Закрити",
        "Save to Pictures/Memento": "Зберегти в Зображення/Memento",
        "Pin on top": "Закріпити поверх вікон",

        // Editor
        "Type…": "Текст…",
        "Tools": "Інструменти",
        "Color": "Колір",
        "Style": "Стиль",
        "Smaller": "Менше",
        "Larger": "Більше",
        "Plain text": "Звичайний текст",
        "Outlined text": "Текст з обведенням",
        "Text on a plate": "Текст на плашці",
        "Text on a coloured plate": "Текст на кольоровій плашці",
        "Smaller: the selected mark, or the next ones": "Менше: виділена позначка або наступні",
        "Larger: the selected mark, or the next ones": "Більше: виділена позначка або наступні",
        "Select and move (V)": "Вибрати й перемістити (V)",
        "Arrow (A)": "Стрілка (A)",
        "Box (R)": "Рамка (R)",
        "Box with a comment (R): type right after drawing, double-click to edit": "Рамка з коментарем (R): пишіть одразу після малювання, подвійний клік — змінити",
        "Comment…": "Коментар…",
        "Text (T). Double-click a text to edit it": "Текст (T). Подвійний клік по тексту відкриває його для правки",
        "Highlighter (H): a stroke along a line of text fits the line": "Маркер (H): проведіть уздовж рядка, і смуга стане по його висоті",
        "Numbered steps (N): click to place 1, 2, 3…, then type a caption if you like": "Нумеровані кроки (N): кожен клік ставить 1, 2, 3…, одразу можна підписати",
        "Spotlight (S): dims everything else": "Підсвітка (S): затемнює все інше",
        "Blur (B)": "Розмиття (B)",
        "Crop (C)": "Обрізати (C)",
        "Measure in pixels (M)": "Лінійка в пікселях (M)",
        "Pick a colour (I): copies its hex code": "Піпетка (I): копіює колір у форматі HEX",
        "Undo (⌘Z)": "Відмінити (⌘Z)",
        "Share to Slack, Telegram, Messages, AirDrop…": "Поділитися в Slack, Telegram, Повідомлення, AirDrop…",
        "Capture and Add Below": "Зняти й додати знизу",
        "Capture and Add on the Right": "Зняти й додати праворуч",
        "Paste Below (⌘V)": "Вставити знизу (⌘V)",
        "Paste on the Right": "Вставити праворуч",
        "Combine with another screenshot. You can also drop a picture onto this one": "Об'єднати з іншим знімком. Можна й просто перетягнути картинку сюди",
        "Copy text or read a QR code": "Скопіювати текст або прочитати QR-код",
        "Background, padding and shape for slides and posts": "Фон, поля й форма для слайдів і постів",
        "Hide emails, card numbers, IP addresses, phones and keys": "Сховати емейли, номери карток, IP-адреси, телефони й ключі",
        "Pin on top of all windows": "Закріпити поверх усіх вікон",
        "Save to Pictures/Memento (⌘S)": "Зберегти в Зображення/Memento (⌘S)",
        "Copy and close (Return). ⌘C copies and keeps the window": "Копіювати й закрити (Return). ⌘C копіює і лишає вікно відкритим",
        "Background": "Фон",
        "Padding": "Поля",
        "Shape": "Форма",
        "Auto": "Авто",

        // Area selection and scrolling capture
        "Drag over the area you will scroll  ·  Esc cancels": "Виділіть область, яку прокручуватимете  ·  Esc скасовує",
        "Drag over the area you will scroll sideways  ·  Esc cancels": "Виділіть область, яку прокручуватимете вбік  ·  Esc скасовує",
        "Drag over the area: it is captured %d seconds later  ·  Esc cancels": "Виділіть область: знімок буде через %d с  ·  Esc скасовує",
        "Scroll down slowly": "Повільно прокручуйте вниз",
        "Scroll right slowly": "Повільно прокручуйте праворуч",
        "Scroll down slowly…  Esc stops": "Повільно прокручуйте вниз…  Esc зупиняє",
        "Scroll right slowly…  Esc stops": "Повільно прокручуйте праворуч…  Esc зупиняє",
        "Scrolling…  Esc stops": "Прокручую…  Esc зупиняє",
        "Getting ready…": "Готуюся…",
        "Catching up…": "Наздоганяю…",
        "Too fast: scroll back a bit": "Надто швидко: прокрутіть трохи назад",
        "Too fast: scroll back up a bit": "Надто швидко: прокрутіть трохи вгору",
        "Maximum width reached": "Досягнуто найбільшої ширини",
        "Maximum height reached": "Досягнуто найбільшої висоти",
        "Stitching…": "Склеюю…",
        "Cancel": "Скасувати",
        "Done": "Готово",

        // Menu bar menu
        "Capture Area": "Знімок області",
        "Capture Window": "Знімок вікна",
        "Capture Screen": "Знімок екрана",
        "Scrolling Capture": "Довгий знімок",
        "Scrolling Capture Sideways": "Довгий знімок убік",
        "Capture with Timer": "Знімок із таймером",
        "Capture Text": "Розпізнати текст",
        "Capture and Pin": "Зняти й закріпити",
        "Recent Captures": "Останні знімки",
        "No captures yet": "Знімків ще немає",
        "Clear History": "Очистити історію",
        "Open Screenshots Folder": "Відкрити папку знімків",
        "Launch at Login": "Запускати під час входу",
        "Language": "Мова",
        "Same as System": "Як у системі",
        "Quit Memento": "Вийти з Memento",

        // Screen recording
        "Record Screen": "Записати екран",
        "Record Area": "Записати область",
        "Stop Recording": "Зупинити запис",
        "Drag over the area to record  ·  Esc cancels": "Виділіть область для запису  ·  Esc скасовує",
        "Camera": "Камера",
        "Microphone": "Мікрофон",
        "System sound": "Звук системи",
        "Start Recording": "Почати запис",
        "Choose camera and microphone": "Вибрати камеру й мікрофон",
        "None found": "Не знайдено",
        "%@: on": "%@: увімкнено",
        "%@: off": "%@: вимкнено",
        "Stop": "Стоп",
        "Recording": "Запис",
        "Discard the recording": "Скасувати й видалити запис",
        "Starting in %d…": "Починаю через %d…",
        "Saving video…": "Зберігаю відео…",
        "Double-click to change size, drag to move": "Подвійний клік змінює розмір, перетягуйте, щоб перемістити",
        "Could not start recording": "Не вдалося почати запис",
        "Could not start recording: %@": "Не вдалося почати запис: %@",
        "Recording stopped: %@": "Запис зупинився: %@",
        "Recording failed: %@": "Запис не вдався: %@",
        "Recording discarded": "Запис видалено",
        "Could not save the recording": "Не вдалося зберегти запис",
        "Allow Camera for Memento in System Settings": "Дозвольте Memento доступ до камери в Системних параметрах",
        "Allow Microphone for Memento in System Settings": "Дозвольте Memento доступ до мікрофона в Системних параметрах",
        "No camera found": "Камеру не знайдено",
        "Copy the video file": "Копіювати відеофайл",
        "Video copied: paste it into Slack or Telegram": "Відео скопійовано: вставте його в Slack чи Telegram",
        "Show in Finder": "Показати у Finder",
        "Move to Trash": "Перемістити в Смітник",
        "Video moved to Trash": "Відео переміщено в Смітник",
        "Could not move the video to Trash": "Не вдалося перемістити відео в Смітник",
        "Play": "Відтворити",
    ]
}

/// The text in the interface language; extra arguments fill a format such as "Copied %@".
func tr(_ key: String, _ arguments: CVarArg...) -> String {
    let template = Localization.isUkrainian ? (Localization.ukrainian[key] ?? key) : key
    return arguments.isEmpty ? template : String(format: template, arguments: arguments)
}

// MARK: - Clipboard, storage, toast

enum Clipboard {
    static func copy(_ image: NSImage) {
        let board = NSPasteboard.general
        board.clearContents()
        board.declareTypes([.png, .tiff], owner: nil)
        if let png = image.pngData {
            board.setData(png, forType: .png)
        }
        if let tiff = image.tiffRepresentation {
            board.setData(tiff, forType: .tiff)
        }
    }

    /// A file, as Finder copies it: Slack, Telegram and Mail paste it as an attachment.
    static func copyFile(_ url: URL) {
        let board = NSPasteboard.general
        board.clearContents()
        board.writeObjects([url as NSURL])
    }

    static func copy(_ text: String) {
        let board = NSPasteboard.general
        board.clearContents()
        board.setString(text, forType: .string)
    }
}

enum Storage {
    static var folder: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Pictures/Memento")
    }

    static var videoFolder: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Movies/Memento")
    }

    static func save(_ image: NSImage) -> URL? {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        let url = folder.appendingPathComponent("Memento \(formatter.string(from: Date())).png")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            guard let png = image.pngData else { return nil }
            try png.write(to: url)
            return url
        } catch {
            return nil
        }
    }

    private static var shareFolder: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("Memento", isDirectory: true)
    }

    /// A PNG in the temporary folder, for the Share menu: apps take a file more readily than raw image data.
    /// Each editor writes into its own folder, and every other call into a new one, so no share overwrites another.
    static func shareFile(_ image: NSImage, in subfolder: String = UUID().uuidString) -> URL? {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        let folder = shareFolder.appendingPathComponent(subfolder, isDirectory: true)
        let url = folder.appendingPathComponent("Memento \(formatter.string(from: Date())).png")
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            guard let png = image.pngData else { return nil }
            try png.write(to: url)
            return url
        } catch {
            return nil
        }
    }

    /// Files left for the Share menu by an earlier run. The current run's stay: a share may still be reading one.
    static func clearShareFiles() {
        try? FileManager.default.removeItem(at: shareFolder)
    }

    static func saveWithToast(_ image: NSImage) {
        if Storage.save(image) == nil {
            Toast.show("Could not save", symbol: "exclamationmark.triangle")
            return
        }
        Toast.show("Saved to Pictures/Memento", symbol: "square.and.arrow.down")
    }
}

enum Toast {
    private static var panel: NSPanel?
    private static var hideWork: DispatchWorkItem?

    static func show(_ text: String, symbol name: String = "checkmark.circle.fill") {
        panel?.orderOut(nil)

        let icon = NSImageView(image: symbol(name, text, size: 15))
        icon.contentTintColor = .white
        icon.imageScaling = .scaleNone
        let label = NSTextField(labelWithString: tr(text))
        label.font = .systemFont(ofSize: 13, weight: .semibold)
        label.textColor = .white
        label.sizeToFit()

        // Laid out by hand: everything centred on the pill's middle line.
        let iconSize = NSSize(width: 18, height: 18)
        let gap: CGFloat = 8
        let size = NSSize(width: 16 + iconSize.width + gap + label.frame.width + 18, height: 40)
        icon.frame = NSRect(origin: NSPoint(x: 16, y: (size.height - iconSize.height) / 2), size: iconSize)
        label.frame.origin = NSPoint(x: icon.frame.maxX + gap, y: (size.height - label.frame.height) / 2)

        let visible = (NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        let frame = NSRect(
            x: visible.midX - size.width / 2,
            y: visible.maxY - size.height - 24,
            width: size.width,
            height: size.height
        )
        let toast = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        toast.isOpaque = false
        toast.backgroundColor = .clear
        toast.level = .statusBar
        toast.ignoresMouseEvents = true
        toast.isReleasedWhenClosed = false
        toast.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let background = HUD(frame: NSRect(origin: .zero, size: size), radius: size.height / 2)
        background.addSubview(icon)
        background.addSubview(label)

        toast.contentView = background
        toast.alphaValue = 0
        toast.orderFrontRegardless()
        toast.animator().alphaValue = 1
        panel = toast

        hideWork?.cancel()
        let work = DispatchWorkItem {
            NSAnimationContext.runAnimationGroup({ _ in
                toast.animator().alphaValue = 0
            }, completionHandler: {
                toast.orderOut(nil)
                if panel === toast { panel = nil }
            })
        }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4, execute: work)
    }

    static func hide() {
        hideWork?.cancel()
        panel?.orderOut(nil)
        panel = nil
    }
}

final class HUD: NSVisualEffectView {
    init(frame: NSRect, radius: CGFloat) {
        super.init(frame: frame)
        material = .hudWindow
        state = .active
        blendingMode = .behindWindow
        appearance = NSAppearance(named: .darkAqua)
        wantsLayer = true
        layer?.cornerRadius = radius
        layer?.masksToBounds = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }
}

// MARK: - Text recognition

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

// MARK: - QR and barcodes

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

// MARK: - Icons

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

// MARK: - Share

/// Slack and Telegram in the Share menu even when their share extensions are off: the picture goes to the
/// clipboard and the app comes forward, ready for ⌘V.
enum QuickShare {
    private static let apps = [
        ("Slack", "com.tinyspeck.slackmacgap"),
        ("Telegram", "ru.keepcoder.Telegram"),
        ("Telegram", "org.telegram.desktop"),
    ]

    static func services(for items: [Any], adding proposed: [NSSharingService]) -> [NSSharingService] {
        var titles = Set(proposed.map(\.title))
        var extra: [NSSharingService] = []
        for (name, bundle) in apps {
            guard !titles.contains(name), let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle) else { continue }
            titles.insert(name)
            let icon = NSWorkspace.shared.icon(forFile: app.path)
            extra.append(NSSharingService(title: name, image: icon, alternateImage: nil) {
                guard let file = items.first as? URL, let image = NSImage(contentsOf: file) else { return }
                Clipboard.copy(image)
                NSWorkspace.shared.openApplication(at: app, configuration: NSWorkspace.OpenConfiguration())
                Toast.show(tr("Copied: paste into %@ with ⌘V", name), symbol: "doc.on.clipboard")
            })
        }
        return extra + proposed
    }
}

// MARK: - Window keeper

enum WindowKeeper {
    private static var kept: [ObjectIdentifier: (window: NSWindow, observer: NSObjectProtocol)] = [:]

    static func keep(_ window: NSWindow, onClose: (() -> Void)? = nil) {
        let key = ObjectIdentifier(window)
        let observer = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification,
            object: window,
            queue: .main
        ) { _ in
            if let entry = kept.removeValue(forKey: key) {
                NotificationCenter.default.removeObserver(entry.observer)
            }
            onClose?()
        }
        kept[key] = (window, observer)
    }
}

// MARK: - Pin

final class PinPanel: NSPanel {
    override var canBecomeKey: Bool { true }

    override func cancelOperation(_ sender: Any?) {
        close()
    }
}

final class PinView: NSImageView, NSSharingServicePickerDelegate {
    private let bar = HUD(frame: .zero, radius: 10)
    private var tracking: NSTrackingArea?

    override init(frame: NSRect) {
        super.init(frame: frame)
        let buttons = [
            barButton("doc.on.doc", "Copy", #selector(copyImage)),
            barButton("text.viewfinder", "Copy text", #selector(copyText)),
            barButton("qrcode.viewfinder", "Read QR code", #selector(readCode)),
            barButton("pencil.tip", "Edit", #selector(editImage)),
            barButton("square.and.arrow.down", "Save", #selector(saveImage)),
            barButton("square.and.arrow.up", "Share", #selector(shareImage(_:))),
            barButton("xmark", "Close", #selector(closePin)),
        ]
        let stack = NSStackView(views: buttons)
        stack.spacing = 2
        stack.edgeInsets = NSEdgeInsets(top: 3, left: 4, bottom: 3, right: 4)
        bar.frame = NSRect(origin: .zero, size: stack.fittingSize)
        stack.frame = bar.bounds
        bar.addSubview(stack)
        bar.alphaValue = 0
        addSubview(bar)
        placeBar()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    private func barButton(_ name: String, _ tip: String, _ action: Selector) -> NSButton {
        let button = NSButton(image: symbol(name, tip), target: self, action: action)
        button.isBordered = false
        button.contentTintColor = .white
        button.toolTip = tr(tip)
        button.widthAnchor.constraint(equalToConstant: 28).isActive = true
        button.heightAnchor.constraint(equalToConstant: 26).isActive = true
        return button
    }

    private func placeBar() {
        bar.setFrameOrigin(NSPoint(x: max(6, bounds.maxX - bar.frame.width - 8), y: bounds.maxY - bar.frame.height - 8))
    }

    override func resizeSubviews(withOldSize oldSize: NSSize) {
        super.resizeSubviews(withOldSize: oldSize)
        placeBar()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with event: NSEvent) {
        bar.animator().alphaValue = 1
    }

    override func mouseExited(with event: NSEvent) {
        bar.animator().alphaValue = 0
    }

    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 {
            window?.close()
            return
        }
        window?.performDrag(with: event)
    }

    override func scrollWheel(with event: NSEvent) {
        guard let window, let image else { return }
        let step: CGFloat = event.hasPreciseScrollingDeltas ? 0.005 : 0.05
        let factor = 1 + event.scrollingDeltaY * step
        var frame = window.frame
        let width = max(80, min(frame.width * factor, image.size.width * 4))
        let height = width * image.size.height / image.size.width
        frame.origin.x += (frame.width - width) / 2
        frame.origin.y += (frame.height - height) / 2
        frame.size = NSSize(width: width, height: height)
        window.setFrame(frame, display: true)
    }

    override func keyDown(with event: NSEvent) {
        if event.modifierFlags.contains(.command), event.charactersIgnoringModifiers == "c" {
            copyImage()
            return
        }
        super.keyDown(with: event)
    }

    private var menuPoint: NSPoint = .zero

    override func menu(for event: NSEvent) -> NSMenu? {
        menuPoint = convert(event.locationInWindow, from: nil)
        let menu = NSMenu()
        menu.add("Copy", "doc.on.doc", #selector(copyImage), target: self)
        menu.add("Copy Text", "text.viewfinder", #selector(copyText), target: self)
        menu.add("Read QR Code", "qrcode.viewfinder", #selector(readCode), target: self)
        menu.addItem(.separator())
        menu.add("Edit", "pencil.tip", #selector(editImage), target: self)
        menu.add("Save", "square.and.arrow.down", #selector(saveImage), target: self)
        menu.add("Share…", "square.and.arrow.up", #selector(shareFromMenu), target: self)
        menu.addItem(.separator())
        menu.add("Close", "xmark", #selector(closePin), target: self)
        return menu
    }

    @objc private func shareFromMenu() {
        guard let image, let file = Storage.shareFile(image) else { return }
        let picker = NSSharingServicePicker(items: [file])
        picker.delegate = self
        picker.show(relativeTo: NSRect(origin: menuPoint, size: NSSize(width: 1, height: 1)), of: self, preferredEdge: .minY)
    }

    @objc private func copyImage() {
        guard let image else { return }
        Clipboard.copy(image)
        Toast.show("Copied")
    }

    @objc private func editImage() {
        guard let image else { return }
        Editor(image: image).show()
        window?.close()
    }

    @objc private func copyText() {
        guard let image else { return }
        OCR.copyText(from: image)
    }

    @objc private func readCode() {
        guard let image else { return }
        Codes.copy(from: image)
    }

    @objc private func saveImage() {
        guard let image else { return }
        Storage.saveWithToast(image)
    }

    @objc private func shareImage(_ sender: NSButton) {
        guard let image, let file = Storage.shareFile(image) else { return }
        let picker = NSSharingServicePicker(items: [file])
        picker.delegate = self
        picker.show(relativeTo: sender.bounds, of: sender, preferredEdge: .minY)
    }

    func sharingServicePicker(
        _ sharingServicePicker: NSSharingServicePicker,
        sharingServicesForItems items: [Any],
        proposedSharingServices proposedServices: [NSSharingService]
    ) -> [NSSharingService] {
        QuickShare.services(for: items, adding: proposedServices)
    }

    @objc private func closePin() {
        window?.close()
    }
}

enum Pin {
    static func show(_ image: NSImage) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main ?? NSScreen.screens[0]
        let visible = screen.visibleFrame

        let fit = min(1, visible.width * 0.6 / image.size.width, visible.height * 0.6 / image.size.height)
        let size = NSSize(width: image.size.width * fit, height: image.size.height * fit)
        let x = min(max(mouse.x - size.width / 2, visible.minX), visible.maxX - size.width)
        let y = min(max(mouse.y - size.height / 2, visible.minY), visible.maxY - size.height)

        let panel = PinPanel(
            contentRect: NSRect(origin: NSPoint(x: x, y: y), size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.level = .floating
        panel.hasShadow = true
        panel.isReleasedWhenClosed = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let view = PinView(frame: NSRect(origin: .zero, size: size))
        view.image = image
        view.imageScaling = .scaleAxesIndependently
        view.autoresizingMask = [.width, .height]
        view.wantsLayer = true
        view.layer?.borderWidth = 1
        view.layer?.borderColor = NSColor.black.withAlphaComponent(0.2).cgColor
        panel.contentView = view

        WindowKeeper.keep(panel)
        panel.orderFrontRegardless()
    }
}

// MARK: - History

/// Recent captures with their marks, so any of them opens again with everything still editable.
enum History {
    struct Record {
        let folder: URL

        var date: Date {
            History.nameFormatter.date(from: folder.lastPathComponent) ?? Date()
        }
    }

    private struct Info: Codable {
        var width: CGFloat
        var height: CGFloat
    }

    static let keep = 40

    fileprivate static let nameFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss-SSS"
        return formatter
    }()

    static var root: URL {
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return support.appendingPathComponent("Memento/History", isDirectory: true)
    }

    @discardableResult
    static func add(_ image: NSImage) -> Record? {
        let folder = root.appendingPathComponent(nameFormatter.string(from: Date()), isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try write(image, to: folder)
            try thumbnail(of: image)?.write(to: folder.appendingPathComponent("thumb.png"))
        } catch {
            return nil
        }
        prune()
        return Record(folder: folder)
    }

    static func save(_ record: Record, image: NSImage?, state: EditState, preview: NSImage) {
        let folder = record.folder
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if let image {
            try? write(image, to: folder)
        }
        if let data = try? JSONEncoder().encode(state) {
            try? data.write(to: folder.appendingPathComponent("state.json"))
        }
        try? thumbnail(of: preview)?.write(to: folder.appendingPathComponent("thumb.png"))
    }

    static func load(_ record: Record) -> (image: NSImage, state: EditState?)? {
        let folder = record.folder
        guard let image = NSImage(contentsOf: folder.appendingPathComponent("image.png")) else { return nil }
        if let size = size(of: record) {
            image.size = size
        }
        return (image, state(record))
    }

    static func state(_ record: Record) -> EditState? {
        (try? Data(contentsOf: record.folder.appendingPathComponent("state.json")))
            .flatMap { try? JSONDecoder().decode(EditState.self, from: $0) }
    }

    static func size(of record: Record) -> NSSize? {
        guard
            let data = try? Data(contentsOf: record.folder.appendingPathComponent("info.json")),
            let info = try? JSONDecoder().decode(Info.self, from: data)
        else { return nil }
        return NSSize(width: info.width, height: info.height)
    }

    static func recent(_ limit: Int = keep) -> [Record] {
        let folders = (try? FileManager.default.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        return folders
            .filter { nameFormatter.date(from: $0.lastPathComponent) != nil }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
            .prefix(limit)
            .map(Record.init)
    }

    static func thumbnail(_ record: Record) -> NSImage? {
        NSImage(contentsOf: record.folder.appendingPathComponent("thumb.png"))
    }

    static func clear() {
        try? FileManager.default.removeItem(at: root)
    }

    private static func write(_ image: NSImage, to folder: URL) throws {
        guard let png = image.pngData else { throw CocoaError(.fileWriteUnknown) }
        try png.write(to: folder.appendingPathComponent("image.png"))
        try JSONEncoder().encode(Info(width: image.size.width, height: image.size.height))
            .write(to: folder.appendingPathComponent("info.json"))
    }

    /// A small PNG; a tall scrolling capture shows its top.
    private static func thumbnail(of image: NSImage) -> Data? {
        guard var cg = image.cgImage else { return nil }
        let tallest = cg.width * 3 / 4
        if cg.height > tallest, let top = cg.cropping(to: CGRect(x: 0, y: 0, width: cg.width, height: tallest)) {
            cg = top
        }
        let fit = min(1, 480 / CGFloat(cg.width), 320 / CGFloat(cg.height))
        let width = max(1, Int(CGFloat(cg.width) * fit))
        let height = max(1, Int(CGFloat(cg.height) * fit))
        guard let context = bitmapContext(width: width, height: height, space: CGColorSpace(name: CGColorSpace.sRGB)) else { return nil }
        context.interpolationQuality = .high
        context.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let small = context.makeImage() else { return nil }
        return NSBitmapImageRep(cgImage: small).representation(using: .png, properties: [:])
    }

    private static func prune() {
        for record in recent(Int.max).dropFirst(keep) {
            try? FileManager.default.removeItem(at: record.folder)
        }
    }
}

/// Where every new screenshot goes: the clipboard, the history and a thumbnail in the corner.
enum Captured {
    static func deliver(_ image: NSImage) {
        Clipboard.copy(image)
        let record = History.add(image)
        QuickAccess.show(image, record: record)
    }
}

// MARK: - Quick access

final class QuickPanel: NSPanel {
    override var canBecomeKey: Bool { false }
}

/// Answers the first click, though the panel it sits in never becomes key.
final class FirstClickButton: NSButton {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}

/// The thumbnail left in the corner after a capture or a recording: click to edit or play, drag it into any
/// app, or use its buttons.
final class QuickCard: NSView, NSDraggingSource, NSSharingServicePickerDelegate {
    enum Content {
        case image(NSImage, History.Record?)
        case video(URL, duration: Double)
    }

    let content: Content
    var onClose: (() -> Void)?
    private let poster: NSImage?
    private let bar = HUD(frame: .zero, radius: 9)
    private let closeBadge = HUD(frame: NSRect(x: 0, y: 0, width: 24, height: 24), radius: 12)
    private var tracking: NSTrackingArea?
    private var downEvent: NSEvent?
    private var hideWork: DispatchWorkItem?
    private var closed = false

    private var isVideo: Bool {
        if case .video = content { return true }
        return false
    }

    init(content: Content, poster: NSImage?, size: NSSize) {
        self.content = content
        self.poster = poster
        super.init(frame: NSRect(origin: .zero, size: size))
        wantsLayer = true
        layer?.cornerRadius = 12
        layer?.masksToBounds = true
        layer?.borderWidth = 1
        layer?.borderColor = NSColor.white.withAlphaComponent(0.3).cgColor

        let buttons: [NSButton]
        switch content {
        case .image:
            buttons = [
                barButton("doc.on.doc", "Copy", #selector(copyContent)),
                barButton("square.and.arrow.down", "Save to Pictures/Memento", #selector(saveImage)),
                barButton("pin", "Pin on top", #selector(pinImage)),
                barButton("square.and.arrow.up", "Share", #selector(shareContent(_:))),
                barButton("pencil.tip", "Edit", #selector(open)),
            ]
        case .video:
            buttons = [
                barButton("doc.on.doc", "Copy the video file", #selector(copyContent)),
                barButton("folder", "Show in Finder", #selector(showInFinder)),
                barButton("square.and.arrow.up", "Share", #selector(shareContent(_:))),
                barButton("trash", "Move to Trash", #selector(trashVideo)),
            ]
        }
        let stack = NSStackView(views: buttons)
        stack.spacing = 2
        stack.edgeInsets = NSEdgeInsets(top: 3, left: 4, bottom: 3, right: 4)
        bar.frame = NSRect(origin: .zero, size: stack.fittingSize)
        stack.frame = bar.bounds
        bar.addSubview(stack)
        bar.setFrameOrigin(NSPoint(x: ((size.width - bar.frame.width) / 2).rounded(), y: 8))
        bar.alphaValue = 0
        addSubview(bar)

        let close = FirstClickButton(image: symbol("xmark", "Close", size: 11), target: self, action: #selector(dismiss))
        close.isBordered = false
        close.contentTintColor = .white
        close.toolTip = tr("Close")
        close.frame = closeBadge.bounds
        closeBadge.addSubview(close)
        closeBadge.setFrameOrigin(NSPoint(x: 7, y: size.height - 31))
        closeBadge.alphaValue = 0
        addSubview(closeBadge)

        scheduleHide(after: isVideo ? 20 : 10)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    private func barButton(_ name: String, _ tip: String, _ action: Selector) -> NSButton {
        let button = FirstClickButton(image: symbol(name, tip), target: self, action: action)
        button.isBordered = false
        button.contentTintColor = .white
        button.toolTip = tr(tip)
        button.widthAnchor.constraint(equalToConstant: 30).isActive = true
        button.heightAnchor.constraint(equalToConstant: 26).isActive = true
        return button
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.setFill()
        bounds.fill()
        if let poster, poster.size.width > 0, poster.size.height > 0 {
            // Fill the card; a tall picture shows its top.
            let scale = max(bounds.width / poster.size.width, bounds.height / poster.size.height)
            let drawn = NSSize(width: poster.size.width * scale, height: poster.size.height * scale)
            let origin = NSPoint(x: (bounds.width - drawn.width) / 2, y: bounds.height - drawn.height)
            poster.draw(in: NSRect(origin: origin, size: drawn))
        }
        guard case .video(_, let duration) = content else { return }
        let play = symbol("play.circle.fill", "Play", size: 40)
        let tinted = play.withSymbolConfiguration(.init(paletteColors: [.black.withAlphaComponent(0.55), .white])) ?? play
        tinted.draw(in: NSRect(x: bounds.midX - 22, y: bounds.midY - 22, width: 44, height: 44))
        let seconds = Int(duration.rounded())
        let label = String(format: "%d:%02d", seconds / 60, seconds % 60) as NSString
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .semibold),
            .foregroundColor: NSColor.white,
        ]
        let size = label.size(withAttributes: attributes)
        let pill = NSRect(x: bounds.maxX - size.width - 18, y: bounds.maxY - size.height - 14, width: size.width + 10, height: size.height + 4)
        NSColor.black.withAlphaComponent(0.6).setFill()
        NSBezierPath(roundedRect: pill, xRadius: pill.height / 2, yRadius: pill.height / 2).fill()
        label.draw(at: NSPoint(x: pill.minX + 5, y: pill.minY + 2), withAttributes: attributes)
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(rect: .zero, options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect], owner: self)
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with event: NSEvent) {
        hideWork?.cancel()
        bar.animator().alphaValue = 1
        closeBadge.animator().alphaValue = 1
    }

    override func mouseExited(with event: NSEvent) {
        bar.animator().alphaValue = 0
        closeBadge.animator().alphaValue = 0
        scheduleHide(after: isVideo ? 10 : 5)
    }

    private func scheduleHide(after seconds: Double) {
        hideWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.dismiss()
        }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    /// The file this card stands for: the video itself, or the picture written out as a PNG.
    private func file() -> URL? {
        switch content {
        case .image(let image, _): return Storage.shareFile(image)
        case .video(let url, _): return url
        }
    }

    override func mouseDown(with event: NSEvent) {
        downEvent = event
    }

    override func mouseDragged(with event: NSEvent) {
        guard let down = downEvent else { return }
        let dx = event.locationInWindow.x - down.locationInWindow.x
        let dy = event.locationInWindow.y - down.locationInWindow.y
        guard hypot(dx, dy) > 4 else { return }
        downEvent = nil
        guard let file = file() else { return }
        let item = NSDraggingItem(pasteboardWriter: file as NSURL)
        item.setDraggingFrame(bounds, contents: poster ?? NSImage(size: bounds.size))
        beginDraggingSession(with: [item], event: down, source: self)
    }

    override func mouseUp(with event: NSEvent) {
        guard downEvent != nil else { return }
        downEvent = nil
        open()
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        .copy
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        if operation != [] {
            dismiss()
        }
    }

    /// A picture opens in the editor, a video in the player.
    @objc private func open() {
        switch content {
        case .image(let image, let record):
            Editor(image: image, record: record, state: record.flatMap(History.state)).show()
        case .video(let url, _):
            NSWorkspace.shared.open(url)
        }
        dismiss()
    }

    @objc private func copyContent() {
        switch content {
        case .image(let image, _):
            Clipboard.copy(image)
            Toast.show("Copied")
        case .video(let url, _):
            Clipboard.copyFile(url)
            Toast.show("Video copied: paste it into Slack or Telegram", symbol: "film")
        }
        dismiss()
    }

    @objc private func saveImage() {
        guard case .image(let image, _) = content else { return }
        Storage.saveWithToast(image)
        dismiss()
    }

    @objc private func pinImage() {
        guard case .image(let image, _) = content else { return }
        Pin.show(image)
        dismiss()
    }

    @objc private func showInFinder() {
        guard case .video(let url, _) = content else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
        dismiss()
    }

    @objc private func trashVideo() {
        guard case .video(let url, _) = content else { return }
        do {
            try FileManager.default.trashItem(at: url, resultingItemURL: nil)
            Toast.show("Video moved to Trash", symbol: "trash")
        } catch {
            Toast.show("Could not move the video to Trash", symbol: "exclamationmark.triangle")
        }
        dismiss()
    }

    @objc private func shareContent(_ sender: NSButton) {
        hideWork?.cancel()
        guard let file = file() else { return }
        let picker = NSSharingServicePicker(items: [file])
        picker.delegate = self
        picker.show(relativeTo: sender.bounds, of: sender, preferredEdge: .maxY)
    }

    func sharingServicePicker(
        _ sharingServicePicker: NSSharingServicePicker,
        sharingServicesForItems items: [Any],
        proposedSharingServices proposedServices: [NSSharingService]
    ) -> [NSSharingService] {
        QuickShare.services(for: items, adding: proposedServices)
    }

    func sharingServicePicker(_ sharingServicePicker: NSSharingServicePicker, didChoose service: NSSharingService?) {
        if service != nil {
            dismiss()
        } else {
            scheduleHide(after: 5)
        }
    }

    @objc func dismiss() {
        guard !closed else { return }
        closed = true
        hideWork?.cancel()
        onClose?()
    }
}

enum QuickAccess {
    private static var panels: [NSPanel] = []

    static func show(_ image: NSImage, record: History.Record?) {
        let fit = min(260 / max(image.size.width, 1), 170 / max(image.size.height, 1))
        let size = NSSize(
            width: min(260, max(210, (image.size.width * fit).rounded())),
            height: min(170, max(120, (image.size.height * fit).rounded()))
        )
        present(QuickCard(content: .image(image, record), poster: image, size: size))
    }

    static func showVideo(_ url: URL, poster: NSImage?, duration: Double) {
        var size = NSSize(width: 260, height: 160)
        if let poster, poster.size.width > 0 {
            size.height = min(200, max(120, (260 * poster.size.height / poster.size.width).rounded()))
        }
        present(QuickCard(content: .video(url, duration: duration), poster: poster, size: size))
    }

    private static func present(_ card: QuickCard) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main ?? NSScreen.screens[0]
        let panel = QuickPanel(contentRect: NSRect(origin: .zero, size: card.frame.size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        card.onClose = { [weak panel] in
            guard let panel else { return }
            dismiss(panel)
        }
        panel.contentView = card
        panels.append(panel)
        if panels.count > 4, let oldest = panels.first {
            (oldest.contentView as? QuickCard)?.dismiss()
        }
        place(on: screen)
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        panel.animator().alphaValue = 1
    }

    private static func dismiss(_ panel: NSPanel) {
        guard let index = panels.firstIndex(of: panel) else { return }
        panels.remove(at: index)
        NSAnimationContext.runAnimationGroup({ _ in
            panel.animator().alphaValue = 0
        }, completionHandler: {
            panel.orderOut(nil)
        })
        place(on: nil)
    }

    /// The newest card sits in the bottom-left corner, older ones above it.
    private static func place(on screen: NSScreen?) {
        guard let target = screen ?? panels.last?.screen ?? NSScreen.main else { return }
        let visible = target.visibleFrame
        var y = visible.minY + 16
        for panel in panels.reversed() {
            let frame = NSRect(x: visible.minX + 16, y: y, width: panel.frame.width, height: panel.frame.height)
            panel.setFrame(frame, display: true, animate: panel.isVisible)
            y += frame.height + 10
        }
    }
}

// MARK: - Sensitive data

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


// MARK: - Editor

enum Tool: Int, Codable {
    case select, arrow, rect, text, highlight, counter, spotlight, blur, crop, measure, picker
}

enum TextStyle: Int, Codable {
    case plain, outline, box
}

struct Mark {
    var tool: Tool
    var start: CGPoint
    var end: CGPoint
    var color: NSColor
    var text = ""
    /// Line width and font scale, fixed when the mark is made so it looks the same on screen at any zoom.
    var size: CGFloat = 1
    /// For text, how it is drawn; for a blur, `.box` means a solid cover instead of pixels.
    var style: TextStyle = .plain
}

extension Mark: Codable {
    private enum Keys: String, CodingKey {
        case tool, start, end, color, text, size, style
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: Keys.self)
        let rgba = try values.decode([CGFloat].self, forKey: .color)
        let color = rgba.count == 4
            ? NSColor(srgbRed: rgba[0], green: rgba[1], blue: rgba[2], alpha: rgba[3])
            : NSColor.systemRed
        self.init(
            tool: try values.decode(Tool.self, forKey: .tool),
            start: try values.decode(CGPoint.self, forKey: .start),
            end: try values.decode(CGPoint.self, forKey: .end),
            color: color,
            text: try values.decodeIfPresent(String.self, forKey: .text) ?? "",
            size: try values.decodeIfPresent(CGFloat.self, forKey: .size) ?? 1,
            style: try values.decodeIfPresent(TextStyle.self, forKey: .style) ?? .plain
        )
    }

    func encode(to encoder: Encoder) throws {
        var values = encoder.container(keyedBy: Keys.self)
        let rgb = color.usingColorSpace(.sRGB) ?? NSColor.systemRed.usingColorSpace(.sRGB)!
        try values.encode(tool, forKey: .tool)
        try values.encode(start, forKey: .start)
        try values.encode(end, forKey: .end)
        try values.encode([rgb.redComponent, rgb.greenComponent, rgb.blueComponent, rgb.alphaComponent], forKey: .color)
        try values.encode(text, forKey: .text)
        try values.encode(size, forKey: .size)
        try values.encode(style, forKey: .style)
    }
}

func hexColor(_ value: UInt32) -> NSColor {
    NSColor(
        srgbRed: CGFloat((value >> 16) & 0xFF) / 255,
        green: CGFloat((value >> 8) & 0xFF) / 255,
        blue: CGFloat(value & 0xFF) / 255,
        alpha: 1
    )
}

/// A gradient around the picture, with padding, rounded corners and a shadow: a screenshot ready for slides.
struct Backdrop: Codable, Equatable {
    var gradient = 0
    /// Padding as a share of the picture's longer side.
    var padding: CGFloat = 0.08
    var ratio = 0

    static let gradients: [(NSColor, NSColor)] = [
        (hexColor(0x7F5AF0), hexColor(0xF25F9C)),
        (hexColor(0x3A7BD5), hexColor(0x00D2FF)),
        (hexColor(0xF7971E), hexColor(0xFF5E62)),
        (hexColor(0x11998E), hexColor(0x38EF7D)),
        (hexColor(0xFAD961), hexColor(0xF76B1C)),
        (hexColor(0x141E30), hexColor(0x243B55)),
        (hexColor(0x232526), hexColor(0x414345)),
        (hexColor(0xE0E5EC), hexColor(0xF8FAFC)),
    ]
    static let ratios: [CGFloat?] = [nil, 16.0 / 9.0, 4.0 / 3.0, 1]
    static let ratioNames = ["Auto", "16:9", "4:3", "1:1"]

    var colors: (NSColor, NSColor) {
        Backdrop.gradients[min(max(gradient, 0), Backdrop.gradients.count - 1)]
    }

    var aspect: CGFloat? {
        Backdrop.ratios.indices.contains(ratio) ? Backdrop.ratios[ratio] : nil
    }
}

/// Everything about an edit that can be saved and opened again later.
struct EditState: Codable {
    var marks: [Mark]
    var crop: CGRect
    var backdrop: Backdrop?
}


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

final class ColorDots: NSView {
    let colors: [NSColor]
    var onChange: ((NSColor) -> Void)?
    private(set) var selected = 0
    private let diameter: CGFloat = 16
    private let gap: CGFloat = 9

    init(colors: [NSColor]) {
        self.colors = colors
        super.init(frame: .zero)
        setFrameSize(intrinsicContentSize)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: CGFloat(colors.count) * (diameter + gap) + 6, height: 28)
    }

    private func dot(_ index: Int) -> NSRect {
        NSRect(x: 6 + CGFloat(index) * (diameter + gap), y: (bounds.height - diameter) / 2, width: diameter, height: diameter)
    }

    override func draw(_ dirtyRect: NSRect) {
        for (index, color) in colors.enumerated() {
            let rect = dot(index)
            color.setFill()
            let circle = NSBezierPath(ovalIn: rect)
            circle.fill()
            NSColor.separatorColor.setStroke()
            circle.lineWidth = 1
            circle.stroke()
            if index == selected {
                let ring = NSBezierPath(ovalIn: rect.insetBy(dx: -3.5, dy: -3.5))
                ring.lineWidth = 2
                NSColor.labelColor.setStroke()
                ring.stroke()
            }
        }
    }

    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        let index = Int((p.x - 6 + gap / 2) / (diameter + gap))
        select(index)
    }

    func select(_ index: Int) {
        guard colors.indices.contains(index) else { return }
        selected = index
        needsDisplay = true
        onChange?(colors[index])
    }

    /// Shows a colour as chosen without applying it, when a mark is selected.
    func show(_ color: NSColor) {
        guard let index = colors.firstIndex(where: { $0.isEqual(color) }) else { return }
        selected = index
        needsDisplay = true
    }
}

final class Canvas: NSView, NSTextFieldDelegate {
    private(set) var image: NSImage
    weak var editor: Editor?
    var tool: Tool = .arrow {
        didSet { window?.invalidateCursorRects(for: self) }
    }
    var color: NSColor = .systemRed
    /// Multiplier for new marks, set with the size buttons.
    var styleScale: CGFloat = 1
    var textStyle: TextStyle = .plain

    private var marks: [Mark] = []
    private var draft: Mark?
    private var selected: Int?
    /// The part of the picture that is kept, in picture points. Marks keep picture coordinates.
    private var crop: NSRect
    private(set) var backdrop: Backdrop?
    private var rendering = false
    /// Pixels per picture point.
    private var pixelFactor: CGFloat = 1
    /// Lines of text in the picture, in picture points, for the highlighter to snap to.
    private var textLines: [NSRect] = []
    /// Something changed since the window opened, so its history entry is written again.
    private(set) var changed = false
    private(set) var imageChanged = false

    private struct Snapshot {
        let image: NSImage
        let marks: [Mark]
        let crop: NSRect
        let backdrop: Backdrop?
    }

    private var history: [Snapshot] = []
    private var lastBackdropChange = Date.distantPast

    private enum Drag {
        case none
        case draw
        case pan
        case move(from: CGPoint, original: Mark)
        case handle(Int, original: Mark)
    }

    private var drag: Drag = .none
    private var dragRemembered = false
    private var pendingText: CGPoint?
    /// A step just placed: its caption field opens once the click is over.
    private var pendingCaption: Int?
    private var spaceHeld = false

    // The text being typed or edited.
    private var field: NSTextField?
    private var fieldSize: CGFloat = 1
    private var fieldStyle: TextStyle = .plain
    private var fieldIsEdit = false
    /// The box or step whose comment the field is editing; nil for a text mark.
    private var fieldBox: Int?
    private var fieldOldText = ""

    private let lineWidth: CGFloat = 4

    private var pixelatedCache: NSImage?

    private var pixelated: NSImage {
        if let pixelatedCache { return pixelatedCache }
        let made = Canvas.pixelate(image)
        pixelatedCache = made
        return made
    }

    private static func pixelate(_ image: NSImage) -> NSImage {
        guard let cg = image.cgImage, let filter = CIFilter(name: "CIPixellate") else { return image }
        let input = CIImage(cgImage: cg)
        filter.setValue(input, forKey: kCIInputImageKey)
        filter.setValue(12 * CGFloat(cg.width) / image.size.width, forKey: kCIInputScaleKey)
        guard
            let output = filter.outputImage?.cropped(to: input.extent),
            let result = CIContext().createCGImage(output, from: input.extent)
        else { return image }
        return NSImage(cgImage: result, size: image.size)
    }

    init(image: NSImage, state: EditState? = nil) {
        self.image = image
        let full = NSRect(origin: .zero, size: image.size)
        crop = full
        super.init(frame: full)
        if let state {
            marks = state.marks
            let kept = state.crop.intersection(full)
            if kept.width >= 1, kept.height >= 1 {
                crop = kept
            }
            backdrop = state.backdrop
        }
        pixelFactor = Canvas.factor(of: image)
        setFrameSize(placement.size)
        registerForDraggedTypes([.fileURL, .png, .tiff])
        findTextLines()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    var state: EditState {
        EditState(marks: marks, crop: crop, backdrop: backdrop)
    }

    override var acceptsFirstResponder: Bool { true }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private var board: BoardScrollView? {
        enclosingScrollView as? BoardScrollView
    }

    private var magnification: CGFloat {
        board?.magnification ?? 1
    }

    /// How big a new mark is in picture points: about 4 pt lines and 22 pt text on screen at the current zoom.
    private var markSize: CGFloat {
        min(max(1 / magnification, 0.5), 25) * styleScale
    }

    private static func factor(of image: NSImage) -> CGFloat {
        CGFloat(image.cgImage?.width ?? Int(image.size.width)) / max(image.size.width, 1)
    }

    // MARK: Layout

    /// The view's size and where the picture sits in it: larger than the picture when a background is on.
    private var placement: (size: NSSize, inset: CGPoint) {
        guard let backdrop else { return (crop.size, .zero) }
        let pad = (backdrop.padding * max(crop.width, crop.height)).rounded()
        var size = NSSize(width: crop.width + pad * 2, height: crop.height + pad * 2)
        if let aspect = backdrop.aspect {
            if size.width / size.height < aspect {
                size.width = (size.height * aspect).rounded()
            } else {
                size.height = (size.width / aspect).rounded()
            }
        }
        let inset = CGPoint(x: ((size.width - crop.width) / 2).rounded(), y: ((size.height - crop.height) / 2).rounded())
        return (size, inset)
    }

    /// Added to a picture point, gives the point in this view.
    private var offset: CGPoint {
        let inset = placement.inset
        return CGPoint(x: inset.x - crop.minX, y: inset.y - crop.minY)
    }

    private var cornerRadius: CGFloat {
        min(max(min(crop.width, crop.height) * 0.02, 6), 20)
    }

    private func relayout() {
        setFrameSize(placement.size)
        needsDisplay = true
        editor?.boardChanged()
    }

    // MARK: Cursor

    private var cursor: NSCursor {
        if spaceHeld { return .openHand }
        switch tool {
        case .select: return .arrow
        case .text: return .iBeam
        default: return .crosshair
        }
    }

    override func resetCursorRects() {
        addCursorRect(visibleRect, cursor: cursor)
    }

    // MARK: Drawing

    override func draw(_ dirtyRect: NSRect) {
        paint()
    }

    private func paint() {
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

    private func paint(_ mark: Mark, number: Int) {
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

    // MARK: Geometry

    private func rect(of mark: Mark) -> NSRect {
        NSRect(
            x: min(mark.start.x, mark.end.x),
            y: min(mark.start.y, mark.end.y),
            width: abs(mark.end.x - mark.start.x),
            height: abs(mark.end.y - mark.start.y)
        )
    }

    private func counterRect(_ mark: Mark) -> NSRect {
        let radius = 14 * mark.size
        return NSRect(x: mark.start.x - radius, y: mark.start.y - radius, width: radius * 2, height: radius * 2)
    }

    private func measureLabel(_ mark: Mark) -> String {
        let width = Int((abs(mark.end.x - mark.start.x) * pixelFactor).rounded())
        let height = Int((abs(mark.end.y - mark.start.y) * pixelFactor).rounded())
        if height == 0 { return "\(width) px" }
        if width == 0 { return "\(height) px" }
        return "\(width) × \(height)"
    }

    private func measureAttributes(_ mark: Mark) -> [NSAttributedString.Key: Any] {
        [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 13 * mark.size, weight: .semibold),
            .foregroundColor: contrast(to: mark.color),
        ]
    }

    private func measureLabelRect(_ mark: Mark) -> NSRect {
        let r = rect(of: mark)
        let text = (measureLabel(mark) as NSString).size(withAttributes: measureAttributes(mark))
        let size = NSSize(width: text.width + 14 * mark.size, height: text.height + 6 * mark.size)
        if r.width < 0.5 {
            return NSRect(x: r.maxX + 10 * mark.size, y: r.midY - size.height / 2, width: size.width, height: size.height)
        }
        if r.height < 0.5 {
            return NSRect(x: r.midX - size.width / 2, y: r.maxY + 10 * mark.size, width: size.width, height: size.height)
        }
        if r.width > size.width + 8 * mark.size, r.height > size.height + 8 * mark.size {
            return NSRect(x: r.midX - size.width / 2, y: r.midY - size.height / 2, width: size.width, height: size.height)
        }
        return NSRect(x: r.midX - size.width / 2, y: r.maxY + 6 * mark.size, width: size.width, height: size.height)
    }

    private func textFont(_ size: CGFloat) -> NSFont {
        NSFont.systemFont(ofSize: 22 * size, weight: .bold)
    }

    private func contrast(to color: NSColor) -> NSColor {
        let rgb = color.usingColorSpace(.sRGB) ?? color
        let luminance = 0.299 * rgb.redComponent + 0.587 * rgb.greenComponent + 0.114 * rgb.blueComponent
        return luminance > 0.6 ? .black : .white
    }

    private func textAttributes(_ color: NSColor, size: CGFloat, style: TextStyle) -> [NSAttributedString.Key: Any] {
        var attributes: [NSAttributedString.Key: Any] = [.font: textFont(size), .foregroundColor: color]
        switch style {
        case .plain:
            let shadow = NSShadow()
            shadow.shadowColor = NSColor.black.withAlphaComponent(0.45)
            shadow.shadowBlurRadius = 3 * size
            attributes[.shadow] = shadow
        case .outline:
            attributes[.strokeColor] = contrast(to: color)
            attributes[.strokeWidth] = -5.0
        case .box:
            attributes[.foregroundColor] = contrast(to: color)
        }
        return attributes
    }

    private func textBounds(_ mark: Mark) -> NSRect {
        let size = (mark.text as NSString).size(withAttributes: textAttributes(mark.color, size: mark.size, style: mark.style))
        let rect = NSRect(origin: mark.start, size: size)
        return mark.style == .box ? rect.insetBy(dx: -8 * mark.size, dy: -3 * mark.size) : rect
    }

    private func commentFont(_ size: CGFloat) -> NSFont {
        NSFont.systemFont(ofSize: 15 * size, weight: .semibold)
    }

    /// The plate with a box's comment: on the box's top-left corner, below the box when there is no room above,
    /// inside it when there is none below either.
    private func commentRect(_ mark: Mark, text: String? = nil) -> NSRect {
        let label = ((text ?? mark.text) as NSString).size(withAttributes: [.font: commentFont(mark.size)])
        let size = NSSize(width: ceil(label.width) + 16 * mark.size, height: ceil(label.height) + 6 * mark.size)
        if mark.tool == .counter {
            // A step's caption sits to the right of its circle, or to the left at the picture's edge.
            let circle = counterRect(mark)
            var x = circle.maxX + 4 * mark.size
            let left = circle.minX - 4 * mark.size - size.width
            if x + size.width > crop.maxX, left >= crop.minX {
                x = left
            }
            return NSRect(x: x, y: circle.midY - size.height / 2, width: size.width, height: size.height)
        }
        let r = rect(of: mark)
        let edge = lineWidth * mark.size / 2
        var origin = NSPoint(x: r.minX - edge, y: r.maxY + edge)
        if origin.y + size.height > crop.maxY {
            origin.y = r.minY - edge - size.height
            if origin.y < crop.minY {
                origin.y = r.maxY - edge - size.height
            }
        }
        origin.x = max(crop.minX, min(origin.x, crop.maxX - size.width))
        return NSRect(origin: origin, size: size)
    }

    private func paintComment(_ mark: Mark) {
        let plate = commentRect(mark)
        mark.color.setFill()
        NSBezierPath(roundedRect: plate, xRadius: 4 * mark.size, yRadius: 4 * mark.size).fill()
        let attributes: [NSAttributedString.Key: Any] = [.font: commentFont(mark.size), .foregroundColor: contrast(to: mark.color)]
        (mark.text as NSString).draw(at: NSPoint(x: plate.minX + 8 * mark.size, y: plate.minY + 3 * mark.size), withAttributes: attributes)
    }

    private func bounds(of mark: Mark) -> NSRect {
        switch mark.tool {
        case .text:
            return textBounds(mark)
        case .rect where !mark.text.isEmpty:
            return rect(of: mark).union(commentRect(mark))
        case .arrow:
            let pad = lineWidth * mark.size
            return rect(of: mark).insetBy(dx: -pad, dy: -pad)
        case .counter where !mark.text.isEmpty:
            return counterRect(mark).union(commentRect(mark))
        case .counter:
            return counterRect(mark)
        case .measure:
            return rect(of: mark).union(measureLabelRect(mark))
        default:
            return rect(of: mark)
        }
    }

    private func handles(of mark: Mark) -> [CGPoint] {
        switch mark.tool {
        case .arrow, .measure:
            return [mark.start, mark.end]
        case .rect, .blur, .highlight, .spotlight:
            let r = rect(of: mark)
            return [
                CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.minY),
                CGPoint(x: r.maxX, y: r.maxY), CGPoint(x: r.minX, y: r.maxY),
            ]
        default:
            return []
        }
    }

    private func distance(_ p: CGPoint, toSegment a: CGPoint, _ b: CGPoint) -> CGFloat {
        let dx = b.x - a.x
        let dy = b.y - a.y
        let lengthSquared = dx * dx + dy * dy
        guard lengthSquared > 0 else { return hypot(p.x - a.x, p.y - a.y) }
        let t = max(0, min(1, ((p.x - a.x) * dx + (p.y - a.y) * dy) / lengthSquared))
        return hypot(p.x - (a.x + t * dx), p.y - (a.y + t * dy))
    }

    /// The topmost mark under the point. Boxes are grabbed by their edge, so one can still draw inside them;
    /// with the Select tool any part counts.
    private func hitMark(_ p: CGPoint) -> Int? {
        let tolerance = 8 / magnification
        let anywhere = tool == .select
        func edge(_ r: NSRect) -> Bool {
            let outer = r.insetBy(dx: -tolerance, dy: -tolerance)
            let inner = r.insetBy(dx: tolerance, dy: tolerance)
            return outer.contains(p) && (anywhere || !inner.contains(p))
        }
        for index in marks.indices.reversed() {
            let mark = marks[index]
            switch mark.tool {
            case .arrow:
                if distance(p, toSegment: mark.start, mark.end) <= max(tolerance, lineWidth * mark.size) { return index }
            case .rect:
                if edge(rect(of: mark)) || (!mark.text.isEmpty && commentRect(mark).contains(p)) { return index }
            case .blur, .highlight, .spotlight:
                if edge(rect(of: mark)) { return index }
            case .text:
                if textBounds(mark).insetBy(dx: -4, dy: -4).contains(p) { return index }
            case .counter:
                if counterRect(mark).insetBy(dx: -tolerance / 2, dy: -tolerance / 2).contains(p) { return index }
                if !mark.text.isEmpty, commentRect(mark).contains(p) { return index }
            case .measure:
                let r = rect(of: mark)
                let onLine = (r.width < 0.5 || r.height < 0.5)
                    ? distance(p, toSegment: mark.start, mark.end) <= tolerance
                    : edge(r)
                if onLine || measureLabelRect(mark).contains(p) { return index }
            case .select, .crop, .picker:
                break
            }
        }
        return nil
    }

    private func hitHandle(_ p: CGPoint) -> Int? {
        guard let selected, marks.indices.contains(selected) else { return nil }
        let tolerance = 10 / magnification
        return handles(of: marks[selected]).firstIndex { hypot($0.x - p.x, $0.y - p.y) <= tolerance }
    }

    /// The mouse in picture points, kept inside the view.
    private func point(_ event: NSEvent) -> CGPoint {
        let p = convert(event.locationInWindow, from: nil)
        return CGPoint(x: min(max(p.x, 0), bounds.width) - offset.x, y: min(max(p.y, 0), bounds.height) - offset.y)
    }

    // MARK: Smart shapes

    /// How a mark being drawn ends up: a highlight sits on a line of text, a ruler snaps straight.
    private func adjusted(_ mark: Mark) -> Mark {
        switch mark.tool {
        case .highlight: return snapHighlight(mark)
        case .measure: return snapMeasure(mark)
        default: return mark
        }
    }

    /// A flat stroke becomes a band as tall as the line of text under it; a tall drag stays a free box.
    private func snapHighlight(_ mark: Mark) -> Mark {
        let r = rect(of: mark)
        guard r.height <= 14 / magnification else { return mark }
        let y = mark.start.y
        let line = textLines
            .filter { $0.minY - 2 <= y && y <= $0.maxY + 2 && $0.maxX >= r.minX && $0.minX <= r.maxX }
            .min { $0.height < $1.height }
        var result = mark
        if let line {
            let pad = line.height * 0.15
            result.start = CGPoint(x: r.minX, y: line.minY - pad)
            result.end = CGPoint(x: r.maxX, y: line.maxY + pad)
        } else {
            let half = 11 * mark.size
            result.start = CGPoint(x: r.minX, y: y - half)
            result.end = CGPoint(x: r.maxX, y: y + half)
        }
        return result
    }

    private func snapMeasure(_ mark: Mark) -> Mark {
        var result = mark
        let threshold = 8 / magnification
        if abs(mark.end.y - mark.start.y) < threshold {
            result.end.y = mark.start.y
        } else if abs(mark.end.x - mark.start.x) < threshold {
            result.end.x = mark.start.x
        }
        return result
    }

    private func findTextLines() {
        guard let cg = image.cgImage else { return }
        let size = image.size
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .fast
            request.usesLanguageCorrection = false
            try? VNImageRequestHandler(cgImage: cg).perform([request])
            let lines = (request.results ?? []).map { observation -> NSRect in
                let box = observation.boundingBox
                return NSRect(x: box.minX * size.width, y: box.minY * size.height, width: box.width * size.width, height: box.height * size.height)
            }
            DispatchQueue.main.async {
                self?.textLines = lines
            }
        }
    }

    // MARK: History

    private func remember() {
        history.append(Snapshot(image: image, marks: marks, crop: crop, backdrop: backdrop))
        changed = true
    }

    @objc func undo(_ sender: Any?) {
        // An open field goes first. The field that opened by itself on a box or step just placed takes the mark with it.
        if field != nil {
            let placed = fieldBox != nil && !fieldIsEdit
            discardText()
            guard placed else { return }
        }
        guard let last = history.popLast() else { return }
        selected = nil
        marks = last.marks
        let reshaped = last.image !== image || last.crop != crop || last.backdrop != backdrop
        if last.image !== image {
            adopt(last.image)
        }
        crop = last.crop
        backdrop = last.backdrop
        if reshaped {
            relayout()
        }
        needsDisplay = true
    }

    private func adopt(_ newImage: NSImage) {
        image = newImage
        imageChanged = true
        pixelatedCache = nil
        pixelFactor = Canvas.factor(of: newImage)
        textLines = []
        findTextLines()
    }

    // MARK: Mouse

    override func keyUp(with event: NSEvent) {
        if event.keyCode == UInt16(kVK_Space) {
            spaceHeld = false
            window?.invalidateCursorRects(for: self)
            return
        }
        super.keyUp(with: event)
    }

    override func mouseDown(with event: NSEvent) {
        if spaceHeld {
            drag = .pan
            board?.beginPan(event)
            return
        }
        commitText()
        cursor.set()
        let p = point(event)

        switch tool {
        case .crop:
            selected = nil
            draft = Mark(tool: .crop, start: p, end: p, color: color)
            drag = .draw
            return
        case .picker:
            pickColor(at: p)
            return
        default:
            break
        }
        if let handle = hitHandle(p), let selected {
            drag = .handle(handle, original: marks[selected])
            return
        }
        if let index = hitMark(p) {
            let mark = marks[index]
            if mark.tool == .text, event.clickCount >= 2 || tool == .text {
                editText(at: index)
                return
            }
            if mark.tool == .rect || mark.tool == .counter, event.clickCount >= 2 {
                let box = index
                DispatchQueue.main.async { [weak self] in
                    self?.beginComment(for: box, editing: true)
                }
                return
            }
            selected = index
            drag = .move(from: p, original: mark)
            editor?.reflect(mark)
            needsDisplay = true
            return
        }
        selected = nil
        needsDisplay = true
        switch tool {
        case .select:
            return
        case .text:
            pendingText = p
        case .counter:
            remember()
            marks.append(Mark(tool: .counter, start: p, end: p, color: color, size: markSize))
            pendingCaption = marks.count - 1
        default:
            draft = Mark(tool: tool, start: p, end: p, color: color, size: markSize)
            drag = .draw
        }
    }

    override func mouseDragged(with event: NSEvent) {
        switch drag {
        case .pan:
            board?.continuePan(event)
        case .draw:
            cursor.set()
            draft?.end = point(event)
            needsDisplay = true
        case .move(let from, let original):
            guard let selected else { return }
            rememberOnceWhileDragging()
            let p = point(event)
            var moved = original
            moved.start = CGPoint(x: original.start.x + p.x - from.x, y: original.start.y + p.y - from.y)
            moved.end = CGPoint(x: original.end.x + p.x - from.x, y: original.end.y + p.y - from.y)
            marks[selected] = moved
            needsDisplay = true
        case .handle(let handle, let original):
            guard let selected else { return }
            rememberOnceWhileDragging()
            marks[selected] = reshape(original, handle: handle, to: point(event))
            needsDisplay = true
        case .none:
            break
        }
    }

    private func rememberOnceWhileDragging() {
        guard !dragRemembered else { return }
        dragRemembered = true
        remember()
    }

    private func reshape(_ mark: Mark, handle: Int, to p: CGPoint) -> Mark {
        var result = mark
        switch mark.tool {
        case .arrow:
            if handle == 0 { result.start = p } else { result.end = p }
            return result
        case .measure:
            if handle == 0 {
                result.start = p
                return snapMeasure(Mark(tool: .measure, start: mark.end, end: p, color: mark.color, size: mark.size)).swapped
            }
            result.end = p
            return snapMeasure(result)
        default:
            let corners = handles(of: mark)
            result.start = corners[(handle + 2) % 4]
            result.end = p
            return result
        }
    }

    override func mouseUp(with event: NSEvent) {
        let finished = drag
        drag = .none
        dragRemembered = false
        if case .pan = finished {
            board?.endPan()
            return
        }
        if let step = pendingCaption {
            pendingCaption = nil
            DispatchQueue.main.async { [weak self] in
                self?.beginComment(for: step, editing: false)
            }
            return
        }
        // The field opens once the click is over, so activating the window cannot take its focus.
        if let p = pendingText {
            pendingText = nil
            DispatchQueue.main.async { [weak self] in
                self?.beginText(at: p)
            }
            return
        }
        guard case .draw = finished, let raw = draft else { return }
        draft = nil
        if raw.tool == .crop {
            applyCrop(rect(of: raw))
            return
        }
        let made = adjusted(raw)
        if hypot(raw.end.x - raw.start.x, raw.end.y - raw.start.y) > 4 / magnification {
            remember()
            marks.append(made)
            if made.tool == .rect {
                let box = marks.count - 1
                DispatchQueue.main.async { [weak self] in
                    self?.beginComment(for: box, editing: false)
                }
            }
        }
        needsDisplay = true
    }

    // MARK: Colour picker

    private func pickColor(at p: CGPoint) {
        guard let cg = image.cgImage else { return }
        let x = Int((p.x * CGFloat(cg.width) / image.size.width).rounded(.down))
        let y = Int((p.y * CGFloat(cg.height) / image.size.height).rounded(.down))
        guard
            (0..<cg.width).contains(x), (0..<cg.height).contains(y),
            let context = bitmapContext(width: 1, height: 1, space: CGColorSpace(name: CGColorSpace.sRGB)),
            let data = context.data
        else { return }
        context.draw(cg, in: CGRect(x: -x, y: -y, width: cg.width, height: cg.height))
        let bytes = data.bindMemory(to: UInt8.self, capacity: 4)
        let alpha = max(CGFloat(bytes[3]), 1) / 255
        let channels = (0..<3).map { min(255, Int((CGFloat(bytes[$0]) / alpha).rounded())) }
        let code = String(format: "#%02X%02X%02X", channels[0], channels[1], channels[2])
        Clipboard.copy(code)
        Toast.show(tr("Copied %@", code), symbol: "eyedropper")
    }

    // MARK: Changes from the toolbar

    func apply(color newColor: NSColor) {
        color = newColor
        keepingComment {
            if let selected, marks.indices.contains(selected) {
                remember()
                marks[selected].color = newColor
                needsDisplay = true
            }
        }
        if fieldBox == nil, let input = field {
            input.textColor = newColor
        }
    }

    func scale(by factor: CGFloat) {
        if let selected, marks.indices.contains(selected) {
            keepingComment {
                remember()
                marks[selected].size = min(max(marks[selected].size * factor, 0.3), 60)
                needsDisplay = true
            }
            return
        }
        styleScale = min(max(styleScale * factor, 0.4), 5)
        Toast.show(tr("Size %d%%", Int((styleScale * 100).rounded())), symbol: "textformat.size")
    }

    /// A change from the toolbar while a comment is typed: the comment goes into the undo step as typed so far,
    /// and its field opens again over the changed mark.
    private func keepingComment(_ change: () -> Void) {
        guard let box = fieldBox else {
            change()
            return
        }
        commitText()
        change()
        beginComment(for: box, editing: false)
    }

    func apply(textStyle style: TextStyle) {
        textStyle = style
        if let selected, marks.indices.contains(selected), marks[selected].tool == .text {
            remember()
            marks[selected].style = style
            needsDisplay = true
        }
    }

    func deselect() {
        selected = nil
        needsDisplay = true
    }

    func setBackdrop(_ newBackdrop: Backdrop?) {
        guard newBackdrop != backdrop else { return }
        commitText()
        // A slider sends many changes in a row: one undo step for them all.
        if Date().timeIntervalSince(lastBackdropChange) > 0.8 {
            remember()
        }
        lastBackdropChange = Date()
        changed = true
        backdrop = newBackdrop
        relayout()
    }

    /// Covers emails, card numbers, IP addresses, phone numbers and keys found by text recognition.
    func hideSensitive() {
        commitText()
        guard let cg = image.cgImage else { return }
        let size = image.size
        let area = crop
        Toast.show("Looking for sensitive data…", symbol: "eye.slash")
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let boxes = Redactor.boxes(in: cg)
                .map { NSRect(x: $0.minX * size.width, y: $0.minY * size.height, width: $0.width * size.width, height: $0.height * size.height).insetBy(dx: -2, dy: -2) }
                .filter { $0.intersects(area) }
            DispatchQueue.main.async {
                guard let self else { return }
                guard !boxes.isEmpty else {
                    Toast.show("No sensitive data found", symbol: "eye.slash")
                    return
                }
                self.remember()
                for box in boxes {
                    self.marks.append(Mark(tool: .blur, start: box.origin, end: CGPoint(x: box.maxX, y: box.maxY), color: self.color, style: .box))
                }
                self.needsDisplay = true
                Toast.show(boxes.count == 1 ? tr("Hid 1 item") : tr("Hid %d items", boxes.count), symbol: "eye.slash")
            }
        }
    }

    // MARK: Combine

    /// Puts another picture below or to the right of the kept part; marks stay editable.
    func append(_ other: NSImage, below: Bool) {
        commitText()
        let base = crop.size
        let size = below
            ? NSSize(width: max(base.width, other.size.width), height: base.height + other.size.height)
            : NSSize(width: base.width + other.size.width, height: max(base.height, other.size.height))
        let width = Int((size.width * pixelFactor).rounded())
        let height = Int((size.height * pixelFactor).rounded())
        guard
            width > 0, height > 0, width * height < 300_000_000,
            let context = bitmapContext(width: width, height: height, space: image.cgImage?.colorSpace)
        else {
            Toast.show("The picture would be too big", symbol: "exclamationmark.triangle")
            return
        }
        context.scaleBy(x: pixelFactor, y: pixelFactor)
        let baseOrigin = below ? CGPoint(x: 0, y: other.size.height) : CGPoint(x: 0, y: size.height - base.height)
        let otherOrigin = below ? CGPoint.zero : CGPoint(x: base.width, y: size.height - other.size.height)

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(rect: NSRect(origin: baseOrigin, size: base)).addClip()
        image.draw(in: NSRect(x: baseOrigin.x - crop.minX, y: baseOrigin.y - crop.minY, width: image.size.width, height: image.size.height))
        NSGraphicsContext.restoreGraphicsState()
        other.draw(in: NSRect(origin: otherOrigin, size: other.size))
        NSGraphicsContext.restoreGraphicsState()
        guard let output = context.makeImage() else { return }

        remember()
        let dx = baseOrigin.x - crop.minX
        let dy = baseOrigin.y - crop.minY
        for index in marks.indices {
            marks[index].start.x += dx
            marks[index].start.y += dy
            marks[index].end.x += dx
            marks[index].end.y += dy
        }
        selected = nil
        adopt(NSImage(cgImage: output, size: size))
        crop = NSRect(origin: .zero, size: size)
        relayout()
    }

    @objc func paste(_ sender: Any?) {
        guard let pasted = NSImage(pasteboard: .general) else {
            Toast.show("No picture on the clipboard", symbol: "doc.on.clipboard")
            return
        }
        append(pasted, below: true)
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        NSImage.canInit(with: sender.draggingPasteboard) ? .copy : []
    }

    /// A picture dropped on the right edge goes to the right; anywhere else, below.
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        guard let dropped = NSImage(pasteboard: sender.draggingPasteboard) else { return false }
        let p = convert(sender.draggingLocation, from: nil)
        append(dropped, below: p.x < bounds.width * 0.75)
        return true
    }

    // MARK: Crop

    private func applyCrop(_ wanted: NSRect) {
        // Snap to whole pixels so the copy stays sharp.
        let factor = pixelFactor
        let pixels = NSRect(
            x: (wanted.minX * factor).rounded(),
            y: (wanted.minY * factor).rounded(),
            width: (wanted.width * factor).rounded(),
            height: (wanted.height * factor).rounded()
        )
        let kept = NSRect(
            x: pixels.minX / factor,
            y: pixels.minY / factor,
            width: pixels.width / factor,
            height: pixels.height / factor
        ).intersection(crop)
        guard kept.width >= 8, kept.height >= 8 else {
            needsDisplay = true
            return
        }
        remember()
        crop = kept
        relayout()
        editor?.select(.arrow)
    }

    // MARK: Text

    private func editText(at index: Int) {
        let mark = marks[index]
        remember()
        marks.remove(at: index)
        selected = nil
        needsDisplay = true
        DispatchQueue.main.async { [weak self] in
            self?.beginText(at: mark.start, editing: mark)
        }
    }

    /// The text is typed straight onto the picture; only a thin outline shows the edit.
    private func beginText(at p: CGPoint, editing existing: Mark? = nil) {
        commitText()
        fieldIsEdit = existing != nil
        fieldSize = existing?.size ?? markSize
        fieldStyle = existing?.style ?? textStyle
        let textColor = existing?.color ?? color

        let input = NSTextField(string: existing?.text ?? "")
        input.font = textFont(fieldSize)
        input.textColor = textColor
        input.isBordered = false
        input.isBezeled = false
        input.drawsBackground = false
        input.focusRingType = .none
        input.placeholderAttributedString = NSAttributedString(
            string: tr("Type…"),
            attributes: [.font: textFont(fieldSize), .foregroundColor: textColor.withAlphaComponent(0.45)]
        )
        input.delegate = self
        input.wantsLayer = true
        input.layer?.borderWidth = 1
        input.layer?.cornerRadius = 4
        input.layer?.borderColor = NSColor.controlAccentColor.cgColor
        addSubview(input)
        field = input
        fitField()

        let local = CGPoint(x: p.x + offset.x, y: p.y + offset.y)
        if existing != nil {
            // Put the text exactly where it was drawn.
            let title = input.cell?.titleRect(forBounds: input.bounds) ?? input.bounds
            let lineHeight = NSLayoutManager().defaultLineHeight(for: textFont(fieldSize))
            let top = local.y + title.minY + lineHeight
            input.setFrameOrigin(NSPoint(x: local.x - title.minX, y: top - input.frame.height))
        } else {
            input.setFrameOrigin(NSPoint(x: local.x - 4, y: local.y - input.frame.height / 2))
        }
        focusField()
        (input.currentEditor() as? NSTextView)?.selectAll(nil)
    }

    private func fitField() {
        guard let input = field else { return }
        if let box = fieldBox, marks.indices.contains(box) {
            let shown = input.stringValue.isEmpty ? tr("Comment…") : input.stringValue
            let plate = commentRect(marks[box], text: shown)
            let room = 8 * fieldSize
            var frame = NSRect(x: plate.minX + offset.x, y: plate.minY + offset.y, width: plate.width + room, height: plate.height)
            // Left of a step's circle the room for the cursor grows to the left, off the circle.
            if marks[box].tool == .counter, plate.maxX <= counterRect(marks[box]).minX {
                frame.origin.x -= room
            }
            input.frame = frame
            return
        }
        let text = input.stringValue.isEmpty ? tr("Type…") : input.stringValue
        let size = (text as NSString).size(withAttributes: [.font: textFont(fieldSize)])
        input.setFrameSize(NSSize(width: ceil(size.width) + 24, height: ceil(size.height) + 4))
    }

    private func focusField() {
        guard let input = field else { return }
        window?.makeKeyAndOrderFront(nil)
        window?.makeFirstResponder(input)
        (input.currentEditor() as? NSTextView)?.insertionPointColor = input.textColor ?? color
    }

    func controlTextDidChange(_ obj: Notification) {
        fitField()
    }

    func controlTextDidEndEditing(_ obj: Notification) {
        commitText()
    }

    /// A comment field that opened by itself after drawing, with nothing typed yet: Return, Esc and ⌘C keep
    /// their usual meaning.
    private var fieldIsUntouched: Bool {
        fieldBox != nil && !fieldIsEdit && field?.stringValue.isEmpty == true
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        let untouched = fieldIsUntouched
        if commandSelector == #selector(NSResponder.cancelOperation(_:)) {
            discardText()
            if untouched {
                selected = nil
                cancelOperation(nil)
            }
            return true
        }
        if untouched, commandSelector == #selector(NSResponder.insertNewline(_:)) {
            discardText()
            editor?.copyAndClose()
            return true
        }
        return false
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let command = event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command
        if fieldIsUntouched, command, event.keyCode == UInt16(kVK_ANSI_C) {
            discardText()
            editor?.copyImage()
            return true
        }
        return super.performKeyEquivalent(with: event)
    }

    /// A comment typed onto a box's corner plate or next to a step, right after it is placed or on a double click.
    private func beginComment(for index: Int, editing: Bool) {
        commitText()
        guard marks.indices.contains(index), [.rect, .counter].contains(marks[index].tool) else { return }
        let mark = marks[index]
        if editing {
            remember()
        }
        fieldIsEdit = editing
        fieldBox = index
        fieldOldText = mark.text
        fieldSize = mark.size
        marks[index].text = ""
        selected = index

        let ink = contrast(to: mark.color)
        let input = NSTextField(string: mark.text)
        input.font = commentFont(mark.size)
        input.textColor = ink
        input.isBordered = false
        input.isBezeled = false
        input.drawsBackground = true
        input.backgroundColor = mark.color
        input.focusRingType = .none
        input.placeholderAttributedString = NSAttributedString(
            string: tr("Comment…"),
            attributes: [.font: commentFont(mark.size), .foregroundColor: ink.withAlphaComponent(0.6)]
        )
        input.delegate = self
        input.wantsLayer = true
        input.layer?.cornerRadius = 4 * mark.size
        input.layer?.masksToBounds = true
        addSubview(input)
        field = input
        fitField()
        focusField()
        if editing {
            (input.currentEditor() as? NSTextView)?.selectAll(nil)
        } else {
            (input.currentEditor() as? NSTextView)?.moveToEndOfDocument(nil)
        }
        needsDisplay = true
    }

    func commitText() {
        guard let input = field else { return }
        field = nil
        let text = input.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if let box = fieldBox {
            fieldBox = nil
            input.removeFromSuperview()
            if marks.indices.contains(box) {
                marks[box].text = text
            }
            if fieldIsEdit, text == fieldOldText {
                _ = history.popLast()
            }
            fieldIsEdit = false
            window?.makeFirstResponder(self)
            needsDisplay = true
            return
        }
        let textColor = input.textColor ?? color
        let origin = typedOrigin(input)
        input.removeFromSuperview()
        if !text.isEmpty {
            if !fieldIsEdit {
                remember()
            }
            marks.append(Mark(tool: .text, start: origin, end: origin, color: textColor, text: text, size: fieldSize, style: fieldStyle))
            selected = marks.count - 1
        }
        fieldIsEdit = false
        window?.makeFirstResponder(self)
        needsDisplay = true
    }

    /// Where the field shows its text, in picture points, so the text stays put once drawn into the picture.
    private func typedOrigin(_ input: NSTextField) -> CGPoint {
        let title = input.cell?.titleRect(forBounds: input.bounds) ?? input.bounds
        let lineHeight = NSLayoutManager().defaultLineHeight(for: textFont(fieldSize))
        return CGPoint(
            x: input.frame.minX + title.minX - offset.x,
            y: input.frame.maxY - title.minY - lineHeight - offset.y
        )
    }

    /// Esc while typing drops the change: a new text disappears, an edited one comes back as it was.
    private func discardText() {
        guard let input = field else { return }
        field = nil
        input.removeFromSuperview()
        if let box = fieldBox {
            fieldBox = nil
            if marks.indices.contains(box) {
                marks[box].text = fieldOldText
            }
            if fieldIsEdit {
                _ = history.popLast()
            }
            fieldIsEdit = false
            window?.makeFirstResponder(self)
            needsDisplay = true
            return
        }
        if fieldIsEdit, let previous = history.popLast() {
            marks = previous.marks
        }
        fieldIsEdit = false
        window?.makeFirstResponder(self)
        needsDisplay = true
    }

    // MARK: Output

    var isTyping: Bool {
        field != nil
    }

    var typedText: String? {
        field?.stringValue
    }

    func rendered() -> NSImage {
        commitText()
        return drawn()
    }

    /// The picture with what is being typed drawn in, leaving the field open.
    func preview() -> NSImage {
        guard let input = field else { return drawn() }
        let kept = marks
        defer { marks = kept }
        let text = input.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if let box = fieldBox, marks.indices.contains(box) {
            marks[box].text = text
        } else if fieldBox == nil, !text.isEmpty {
            let origin = typedOrigin(input)
            marks.append(Mark(tool: .text, start: origin, end: origin, color: input.textColor ?? color, text: text, size: fieldSize, style: fieldStyle))
        }
        return drawn()
    }

    private func drawn() -> NSImage {
        let width = Int((bounds.width * pixelFactor).rounded())
        let height = Int((bounds.height * pixelFactor).rounded())
        guard width > 0, height > 0, let context = bitmapContext(width: width, height: height, space: image.cgImage?.colorSpace) else {
            return image
        }
        context.scaleBy(x: pixelFactor, y: pixelFactor)
        rendering = true
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        paint()
        NSGraphicsContext.restoreGraphicsState()
        rendering = false
        guard let output = context.makeImage() else { return image }
        return NSImage(cgImage: output, size: bounds.size)
    }

    // MARK: Keys

    private static let toolKeys: [String: Tool] = [
        "v": .select, "a": .arrow, "r": .rect, "t": .text, "h": .highlight, "n": .counter,
        "s": .spotlight, "b": .blur, "c": .crop, "m": .measure, "i": .picker,
    ]

    override func keyDown(with event: NSEvent) {
        // Typing while a text field is open always goes into it, never to the shortcuts.
        if let input = field {
            focusField()
            input.currentEditor()?.interpretKeyEvents([event])
            return
        }
        if event.keyCode == UInt16(kVK_Space) {
            if !spaceHeld {
                spaceHeld = true
                window?.invalidateCursorRects(for: self)
            }
            return
        }
        if let selected, marks.indices.contains(selected) {
            switch Int(event.keyCode) {
            case kVK_Delete, kVK_ForwardDelete:
                remember()
                marks.remove(at: selected)
                self.selected = nil
                needsDisplay = true
                return
            case kVK_LeftArrow, kVK_RightArrow, kVK_UpArrow, kVK_DownArrow:
                nudge(selected, event)
                return
            default:
                break
            }
        }
        if event.keyCode == UInt16(kVK_Return) || event.keyCode == UInt16(kVK_ANSI_KeypadEnter) {
            editor?.copyAndClose()
            return
        }
        let plain = event.modifierFlags.intersection(.deviceIndependentFlagsMask).isEmpty
        let key = event.charactersIgnoringModifiers?.lowercased() ?? ""
        if plain, let tool = Canvas.toolKeys[key] {
            editor?.select(tool)
            return
        }
        if plain, let digit = Int(key), digit >= 1 {
            editor?.selectColor(digit - 1)
            return
        }
        super.keyDown(with: event)
    }

    private func nudge(_ index: Int, _ event: NSEvent) {
        let step = (event.modifierFlags.contains(.shift) ? 10 : 1) / magnification
        var dx: CGFloat = 0
        var dy: CGFloat = 0
        switch Int(event.keyCode) {
        case kVK_LeftArrow: dx = -step
        case kVK_RightArrow: dx = step
        case kVK_UpArrow: dy = step
        default: dy = -step
        }
        remember()
        marks[index].start.x += dx
        marks[index].start.y += dy
        marks[index].end.x += dx
        marks[index].end.y += dy
        needsDisplay = true
    }

    override func cancelOperation(_ sender: Any?) {
        if field != nil {
            discardText()
            return
        }
        if selected != nil {
            deselect()
            return
        }
        window?.close()
    }

    @objc func copy(_ sender: Any?) {
        editor?.copyImage()
    }

    @objc func saveDocument(_ sender: Any?) {
        editor?.save()
    }

    @objc func zoomToFit(_ sender: Any?) {
        editor?.zoomToFit()
    }

    @objc func zoomActualSize(_ sender: Any?) {
        board?.setMagnification(1, centeredAt: NSPoint(x: frame.midX, y: frame.midY))
    }

    @objc func zoomIn(_ sender: Any?) {
        board?.zoom(by: 1.25)
    }

    @objc func zoomOut(_ sender: Any?) {
        board?.zoom(by: 0.8)
    }
}

extension Mark {
    /// The same mark drawn from the other end.
    var swapped: Mark {
        var result = self
        result.start = end
        result.end = start
        return result
    }
}


extension NSToolbarItem.Identifier {
    static let tools = Self("tools")
    static let colors = Self("colors")
    static let style = Self("style")
    static let undo = Self("undo")
    static let combine = Self("combine")
    static let backdrop = Self("backdrop")
    static let redact = Self("redact")
    static let recognize = Self("recognize")
    static let pin = Self("pin")
    static let save = Self("save")
    static let share = Self("share")
    static let copy = Self("copy")
}

final class Editor: NSObject, NSToolbarDelegate, NSSharingServicePickerToolbarItemDelegate {
    private static var open = Set<Editor>()
    private static let palette: [NSColor] = [.systemRed, .systemOrange, .systemYellow, .systemGreen, .systemBlue, .black, .white]
    private let window: NSWindow
    private let canvas: Canvas
    private let record: History.Record?
    private let scroll = BoardScrollView()
    private let board = Board(frame: .zero)
    private let tools: NSSegmentedControl
    private let dots = ColorDots(colors: Editor.palette)
    private let sizes = NSSegmentedControl(
        images: [symbol("textformat.size.smaller", "Smaller"), symbol("textformat.size.larger", "Larger")],
        trackingMode: .momentary,
        target: nil,
        action: nil
    )
    private let textStyles = NSSegmentedControl(
        images: [symbol("character", "Plain text"), symbol("a.square", "Outlined text"), symbol("a.square.fill", "Text on a plate")],
        trackingMode: .selectOne,
        target: nil,
        action: nil
    )
    private var backdropItem: NSToolbarItem?
    private var shareCache: (key: Data, file: URL)?
    private let shareFolder = UUID().uuidString

    private static let toolList: [(Tool, String, String)] = [
        (.select, "cursorarrow", "Select and move (V)"),
        (.arrow, "arrow.up.right", "Arrow (A)"),
        (.rect, "rectangle", "Box with a comment (R): type right after drawing, double-click to edit"),
        (.text, "textformat", "Text (T). Double-click a text to edit it"),
        (.highlight, "highlighter", "Highlighter (H): a stroke along a line of text fits the line"),
        (.counter, "1.circle", "Numbered steps (N): click to place 1, 2, 3…, then type a caption if you like"),
        (.spotlight, "flashlight.on.fill", "Spotlight (S): dims everything else"),
        (.blur, "square.grid.3x3.fill", "Blur (B)"),
        (.crop, "crop", "Crop (C)"),
        (.measure, "ruler", "Measure in pixels (M)"),
        (.picker, "eyedropper", "Pick a colour (I): copies its hex code"),
    ]

    /// Opens a picture. A capture from the history comes with its record and saved marks; anything else
    /// gets a new history entry.
    init(image: NSImage, record: History.Record? = nil, state: EditState? = nil) {
        canvas = Canvas(image: image, state: state)
        self.record = record ?? History.add(image)

        let size = canvas.frame.size
        let visible = (NSScreen.main ?? NSScreen.screens[0]).visibleFrame
        let maxWidth = visible.width * 0.9
        let maxHeight = visible.height * 0.85 - 60
        let fit = min(1, (maxWidth - 48) / size.width, (maxHeight - 48) / size.height)
        let width = min(maxWidth, max(1080, size.width * fit + 48))
        let height = max(360, size.height * fit + 48)

        window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: width, height: height),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        tools = NSSegmentedControl(
            images: Editor.toolList.map { symbol($0.1, $0.2) },
            trackingMode: .selectOne,
            target: nil,
            action: nil
        )

        super.init()

        canvas.editor = self
        window.title = "Memento"
        window.titleVisibility = .hidden
        window.toolbarStyle = .unified
        window.isReleasedWhenClosed = false
        window.minSize = NSSize(width: min(1080, maxWidth), height: 360)

        tools.target = self
        tools.action = #selector(toolChanged)
        tools.selectedSegment = Tool.arrow.rawValue
        for (index, entry) in Editor.toolList.enumerated() {
            tools.setToolTip(tr(entry.2), forSegment: index)
        }
        dots.onChange = { [weak self] color in
            guard let self else { return }
            self.canvas.apply(color: color)
            self.window.makeFirstResponder(self.canvas)
        }
        sizes.target = self
        sizes.action = #selector(sizeChanged)
        sizes.setToolTip(tr("Smaller: the selected mark, or the next ones"), forSegment: 0)
        sizes.setToolTip(tr("Larger: the selected mark, or the next ones"), forSegment: 1)
        textStyles.target = self
        textStyles.action = #selector(textStyleChanged)
        textStyles.selectedSegment = TextStyle.plain.rawValue
        textStyles.setToolTip(tr("Plain text"), forSegment: 0)
        textStyles.setToolTip(tr("Outlined text"), forSegment: 1)
        textStyles.setToolTip(tr("Text on a coloured plate"), forSegment: 2)

        let toolbar = NSToolbar(identifier: "MementoEditor")
        toolbar.delegate = self
        toolbar.displayMode = .iconOnly
        toolbar.allowsUserCustomization = false
        window.toolbar = toolbar

        board.wantsLayer = true
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.35)
        shadow.shadowBlurRadius = 18
        shadow.shadowOffset = NSSize(width: 0, height: -4)
        canvas.wantsLayer = true
        canvas.shadow = shadow
        board.addSubview(canvas)
        layoutBoard()

        scroll.frame = NSRect(x: 0, y: 0, width: width, height: height)
        scroll.autoresizingMask = [.width, .height]
        scroll.contentView = CenteringClipView()
        scroll.documentView = board
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = true
        scroll.autohidesScrollers = true
        scroll.allowsMagnification = true
        scroll.minMagnification = 0.02
        scroll.maxMagnification = 8
        scroll.backgroundColor = .underPageBackgroundColor
        window.contentView = scroll
        window.center()
    }

    /// Room around the picture, so it can be dragged about like on a whiteboard.
    private func layoutBoard() {
        let size = canvas.frame.size
        let pad = max(400, max(size.width, size.height) * 0.6)
        board.setFrameSize(NSSize(width: size.width + pad * 2, height: size.height + pad * 2))
        canvas.setFrameOrigin(NSPoint(x: pad, y: pad))
        board.needsDisplay = true
        window.invalidateCursorRects(for: board)
    }

    /// The picture changed size: crop, background or another screenshot added.
    func boardChanged() {
        layoutBoard()
        zoomToFit()
    }

    // MARK: Toolbar

    func toolbarDefaultItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        [.tools, .colors, .style, .undo, .flexibleSpace, .combine, .backdrop, .redact, .recognize, .pin, .save, .share, .copy]
    }

    func toolbarAllowedItemIdentifiers(_ toolbar: NSToolbar) -> [NSToolbarItem.Identifier] {
        toolbarDefaultItemIdentifiers(toolbar)
    }

    func toolbar(
        _ toolbar: NSToolbar,
        itemForItemIdentifier itemIdentifier: NSToolbarItem.Identifier,
        willBeInsertedIntoToolbar flag: Bool
    ) -> NSToolbarItem? {
        let item = makeItem(itemIdentifier)
        // A narrow window hides the rarely used buttons first; Save, Copy and Share always stay.
        switch itemIdentifier {
        case .save, .copy, .share:
            item?.visibilityPriority = .user
        case .tools, .colors, .undo:
            item?.visibilityPriority = .high
        case .combine, .recognize, .pin, .style:
            item?.visibilityPriority = .low
        default:
            break
        }
        return item
    }

    private func makeItem(_ itemIdentifier: NSToolbarItem.Identifier) -> NSToolbarItem? {
        switch itemIdentifier {
        case .share:
            let share = NSSharingServicePickerToolbarItem(itemIdentifier: itemIdentifier)
            share.delegate = self
            share.label = tr("Share")
            share.toolTip = tr("Share to Slack, Telegram, Messages, AirDrop…")
            return share
        case .combine:
            let menu = NSMenu()
            menu.add("Capture and Add Below", "rectangle.bottomhalf.inset.filled", #selector(captureBelow), target: self)
            menu.add("Capture and Add on the Right", "rectangle.righthalf.inset.filled", #selector(captureRight), target: self)
            menu.addItem(.separator())
            menu.add("Paste Below (⌘V)", "doc.on.clipboard", #selector(pasteBelow), target: self)
            menu.add("Paste on the Right", "doc.on.clipboard", #selector(pasteRight), target: self)
            return menuItem(itemIdentifier, "rectangle.stack.badge.plus", "Combine with another screenshot. You can also drop a picture onto this one", menu)
        case .recognize:
            let menu = NSMenu()
            menu.add("Copy Text", "text.viewfinder", #selector(recognize), target: self)
            menu.add("Read QR Code", "qrcode.viewfinder", #selector(readCode), target: self)
            return menuItem(itemIdentifier, "text.viewfinder", "Copy text or read a QR code", menu)
        default:
            break
        }
        let item = NSToolbarItem(itemIdentifier: itemIdentifier)
        switch itemIdentifier {
        case .tools:
            item.view = tools
            item.label = tr("Tools")
        case .colors:
            item.view = dots
            item.label = tr("Color")
        case .style:
            let group = NSStackView(views: [sizes, textStyles])
            group.spacing = 8
            item.view = group
            item.label = tr("Style")
        case .undo:
            button(item, "arrow.uturn.backward", "Undo (⌘Z)", #selector(undoMark))
        case .backdrop:
            button(item, "photo.artframe", "Background, padding and shape for slides and posts", #selector(showBackdrop))
            backdropItem = item
        case .redact:
            button(item, "eye.slash", "Hide emails, card numbers, IP addresses, phones and keys", #selector(hideSensitive))
        case .pin:
            button(item, "pin", "Pin on top of all windows", #selector(pin))
        case .save:
            button(item, "square.and.arrow.down", "Save to Pictures/Memento (⌘S)", #selector(save))
        case .copy:
            button(item, "doc.on.doc", "Copy and close (Return). ⌘C copies and keeps the window", #selector(copyAndClose))
            item.title = tr("Copy")
            item.style = .prominent
        default:
            return nil
        }
        return item
    }

    private func button(_ item: NSToolbarItem, _ name: String, _ tip: String, _ action: Selector) {
        item.image = symbol(name, tip, size: 14)
        item.label = tr(tip)
        item.toolTip = tr(tip)
        item.isBordered = true
        item.target = self
        item.action = action
    }

    private func menuItem(_ identifier: NSToolbarItem.Identifier, _ name: String, _ tip: String, _ menu: NSMenu) -> NSToolbarItem {
        let item = NSMenuToolbarItem(itemIdentifier: identifier)
        item.image = symbol(name, tip, size: 14)
        item.label = tr(tip)
        item.toolTip = tr(tip)
        item.menu = menu
        item.showsIndicator = true
        return item
    }

    func sharingServicePicker(
        _ sharingServicePicker: NSSharingServicePicker,
        sharingServicesForItems items: [Any],
        proposedSharingServices proposedServices: [NSSharingService]
    ) -> [NSSharingService] {
        QuickShare.services(for: items, adding: proposedServices)
    }

    /// AppKit asks for these each time it checks the toolbar, after almost every event. So the picture is drawn
    /// and written only when it changed, and not after each key typed into a text or comment: the click on Share
    /// draws what is typed so far, and the field stays open.
    func items(for pickerToolbarItem: NSSharingServicePickerToolbarItem) -> [Any] {
        let key = ((try? JSONEncoder().encode(canvas.state)) ?? Data())
            + Data(String(describing: ObjectIdentifier(canvas.image)).utf8)
            + Data((canvas.typedText ?? "").utf8)
        if let cache = shareCache, FileManager.default.fileExists(atPath: cache.file.path) {
            let typing = canvas.isTyping && [.keyDown, .keyUp, .flagsChanged].contains(NSApp.currentEvent?.type)
            if cache.key == key || typing {
                return [cache.file]
            }
        }
        guard let file = Storage.shareFile(canvas.preview(), in: shareFolder) else { return [] }
        shareCache = (key, file)
        return [file]
    }

    // MARK: Actions

    func show() {
        Editor.open.insert(self)
        WindowKeeper.keep(window) { [weak self] in
            guard let self else { return }
            self.saveHistory()
            Editor.open.remove(self)
        }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        window.layoutIfNeeded()
        zoomToFit()
        window.makeFirstResponder(canvas)
    }

    /// Writes the marks into the history, so the capture opens again as it was left.
    func saveHistory() {
        canvas.commitText()
        guard let record, canvas.changed else { return }
        History.save(record, image: canvas.imageChanged ? canvas.image : nil, state: canvas.state, preview: canvas.rendered())
    }

    static func saveAll() {
        open.forEach { $0.saveHistory() }
    }

    func zoomToFit() {
        scroll.fit(canvas.frame.insetBy(dx: -24, dy: -24))
    }

    func select(_ tool: Tool) {
        tools.selectedSegment = tool.rawValue
        toolChanged()
    }

    func selectColor(_ index: Int) {
        dots.select(index)
    }

    /// Shows the selected mark's colour and text style in the toolbar.
    func reflect(_ mark: Mark) {
        dots.show(mark.color)
        if mark.tool == .text {
            textStyles.selectedSegment = mark.style.rawValue
        }
    }

    @objc private func sizeChanged() {
        canvas.scale(by: sizes.selectedSegment == 0 ? 0.8 : 1.25)
        window.makeFirstResponder(canvas)
    }

    @objc private func textStyleChanged() {
        canvas.apply(textStyle: TextStyle(rawValue: textStyles.selectedSegment) ?? .plain)
        window.makeFirstResponder(canvas)
    }

    @objc private func toolChanged() {
        canvas.commitText()
        canvas.tool = Tool(rawValue: tools.selectedSegment) ?? .arrow
        window.invalidateCursorRects(for: canvas)
        window.makeFirstResponder(canvas)
    }

    @objc private func undoMark() {
        canvas.undo(nil)
    }

    @objc private func showBackdrop() {
        guard let backdropItem else { return }
        let popover = NSPopover()
        popover.behavior = .transient
        popover.contentViewController = BackdropController(current: canvas.backdrop) { [weak self] backdrop in
            self?.canvas.setBackdrop(backdrop)
        }
        popover.show(relativeTo: backdropItem)
    }

    @objc private func hideSensitive() {
        canvas.hideSensitive()
    }

    @objc private func captureBelow() {
        captureAndAdd(below: true)
    }

    @objc private func captureRight() {
        captureAndAdd(below: false)
    }

    private func captureAndAdd(below: Bool) {
        Capture.area { [weak self] image in
            guard let self else { return }
            self.window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            guard let image else { return }
            self.canvas.append(image, below: below)
        }
    }

    @objc private func pasteBelow() {
        canvas.paste(nil)
    }

    @objc private func pasteRight() {
        guard let pasted = NSImage(pasteboard: .general) else {
            Toast.show("No picture on the clipboard", symbol: "doc.on.clipboard")
            return
        }
        canvas.append(pasted, below: false)
    }

    @objc private func recognize() {
        OCR.copyText(from: canvas.rendered())
    }

    @objc private func readCode() {
        Codes.copy(from: canvas.rendered())
    }

    @objc private func pin() {
        Pin.show(canvas.rendered())
        window.close()
    }

    @objc func save() {
        Storage.saveWithToast(canvas.rendered())
    }

    @objc func copyImage() {
        Clipboard.copy(canvas.rendered())
        Toast.show("Copied")
    }

    @objc func copyAndClose() {
        Clipboard.copy(canvas.rendered())
        Toast.show("Copied")
        window.close()
    }
}

// MARK: - Background panel

final class GradientSwatches: NSView {
    /// 0 is no background, then the gradients in order.
    var selected = 0 {
        didSet { needsDisplay = true }
    }
    var onChange: ((Int) -> Void)?
    private let side: CGFloat = 24
    private let gap: CGFloat = 8

    private var count: Int {
        Backdrop.gradients.count + 1
    }

    override var intrinsicContentSize: NSSize {
        NSSize(width: CGFloat(count) * (side + gap) - gap + 8, height: side + 8)
    }

    private func cell(_ index: Int) -> NSRect {
        NSRect(x: 4 + CGFloat(index) * (side + gap), y: 4, width: side, height: side)
    }

    override func draw(_ dirtyRect: NSRect) {
        for index in 0..<count {
            let rect = cell(index)
            let shape = NSBezierPath(roundedRect: rect, xRadius: 6, yRadius: 6)
            if index == 0 {
                NSColor.controlBackgroundColor.setFill()
                shape.fill()
                let slash = NSBezierPath()
                slash.move(to: NSPoint(x: rect.minX + 6, y: rect.minY + 6))
                slash.line(to: NSPoint(x: rect.maxX - 6, y: rect.maxY - 6))
                slash.lineWidth = 1.5
                NSColor.systemRed.setStroke()
                slash.stroke()
            } else {
                let colors = Backdrop.gradients[index - 1]
                NSGradient(starting: colors.0, ending: colors.1)?.draw(in: shape, angle: -45)
            }
            shape.lineWidth = 1
            NSColor.separatorColor.setStroke()
            shape.stroke()
            if index == selected {
                let ring = NSBezierPath(roundedRect: rect.insetBy(dx: -3, dy: -3), xRadius: 8, yRadius: 8)
                ring.lineWidth = 2
                NSColor.controlAccentColor.setStroke()
                ring.stroke()
            }
        }
    }

    override func mouseDown(with event: NSEvent) {
        let p = convert(event.locationInWindow, from: nil)
        let index = Int((p.x - 4 + gap / 2) / (side + gap))
        guard (0..<count).contains(index) else { return }
        selected = index
        onChange?(index)
    }
}

final class BackdropController: NSViewController {
    private let onChange: (Backdrop?) -> Void
    private var settings: Backdrop
    private var enabled: Bool
    private let swatches = GradientSwatches()
    private let padding = NSSlider(value: 0.08, minValue: 0, maxValue: 0.25, target: nil, action: nil)
    private let ratio = NSSegmentedControl(labels: Backdrop.ratioNames.map { tr($0) }, trackingMode: .selectOne, target: nil, action: nil)

    init(current: Backdrop?, onChange: @escaping (Backdrop?) -> Void) {
        settings = current ?? Backdrop()
        enabled = current != nil
        self.onChange = onChange
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func loadView() {
        swatches.selected = enabled ? settings.gradient + 1 : 0
        swatches.onChange = { [weak self] index in
            self?.pick(index)
        }
        padding.doubleValue = Double(settings.padding)
        padding.isContinuous = true
        padding.target = self
        padding.action = #selector(changed)
        ratio.selectedSegment = settings.ratio
        ratio.target = self
        ratio.action = #selector(changed)

        let grid = NSGridView(views: [
            [label("Background"), swatches],
            [label("Padding"), padding],
            [label("Shape"), ratio],
        ])
        grid.rowSpacing = 14
        grid.columnSpacing = 12
        grid.yPlacement = .center
        grid.column(at: 0).xPlacement = .trailing
        grid.translatesAutoresizingMaskIntoConstraints = false
        padding.widthAnchor.constraint(greaterThanOrEqualToConstant: 220).isActive = true

        let container = NSView()
        container.addSubview(grid)
        NSLayoutConstraint.activate([
            grid.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: 16),
            grid.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -16),
            grid.topAnchor.constraint(equalTo: container.topAnchor, constant: 16),
            grid.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -16),
        ])
        view = container
        preferredContentSize = container.fittingSize
    }

    private func label(_ text: String) -> NSTextField {
        let field = NSTextField(labelWithString: tr(text))
        field.textColor = .secondaryLabelColor
        return field
    }

    private func pick(_ index: Int) {
        enabled = index > 0
        if index > 0 {
            settings.gradient = index - 1
        }
        publish()
    }

    /// Moving the padding or the shape turns the background on.
    @objc private func changed() {
        settings.padding = CGFloat(padding.doubleValue)
        settings.ratio = max(0, ratio.selectedSegment)
        if !enabled {
            enabled = true
            swatches.selected = settings.gradient + 1
        }
        publish()
    }

    private func publish() {
        onChange(enabled ? settings : nil)
    }
}


// MARK: - Area selection (for scrolling capture)

final class OverlayWindow: NSWindow {
    override var canBecomeKey: Bool { true }
}

final class SelectionView: NSView {
    var onFinish: ((NSRect?) -> Void)?
    var hintText = ""
    private var start: NSPoint?
    private var current: NSPoint?

    private var selection: NSRect? {
        guard let start, let current else { return nil }
        return NSRect(
            x: min(start.x, current.x),
            y: min(start.y, current.y),
            width: abs(current.x - start.x),
            height: abs(current.y - start.y)
        )
    }

    override var acceptsFirstResponder: Bool { true }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .crosshair)
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.35).setFill()
        bounds.fill()

        guard let rect = selection else {
            hint(hintText)
            return
        }
        NSColor.clear.setFill()
        rect.fill(using: .copy)
        NSColor.white.setStroke()
        let border = NSBezierPath(rect: rect.insetBy(dx: -0.5, dy: -0.5))
        border.lineWidth = 1
        border.stroke()

        let size = "\(Int(rect.width)) × \(Int(rect.height))" as NSString
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 11, weight: .semibold),
            .foregroundColor: NSColor.white,
        ]
        size.draw(at: NSPoint(x: rect.minX, y: rect.minY - 16), withAttributes: attributes)
    }

    private func hint(_ text: String) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 15, weight: .semibold),
            .foregroundColor: NSColor.white,
        ]
        let string = text as NSString
        let size = string.size(withAttributes: attributes)
        let pill = NSRect(x: bounds.midX - size.width / 2 - 18, y: bounds.midY - 20, width: size.width + 36, height: 40)
        NSColor.black.withAlphaComponent(0.55).setFill()
        NSBezierPath(roundedRect: pill, xRadius: 20, yRadius: 20).fill()
        string.draw(at: NSPoint(x: pill.minX + 18, y: pill.midY - size.height / 2), withAttributes: attributes)
    }

    override func mouseDown(with event: NSEvent) {
        start = convert(event.locationInWindow, from: nil)
        current = start
        needsDisplay = true
    }

    override func mouseDragged(with event: NSEvent) {
        current = convert(event.locationInWindow, from: nil)
        needsDisplay = true
    }

    override func mouseUp(with event: NSEvent) {
        guard let rect = selection, rect.width > 30, rect.height > 30, let window else {
            start = nil
            current = nil
            needsDisplay = true
            return
        }
        onFinish?(window.convertToScreen(convert(rect, to: nil)))
    }

    override func cancelOperation(_ sender: Any?) {
        onFinish?(nil)
    }
}

enum Selection {
    private static var windows: [NSWindow] = []

    static func pick(hint: String, _ completion: @escaping (NSRect, NSScreen) -> Void, cancelled: @escaping () -> Void) {
        guard windows.isEmpty else { return }
        for screen in NSScreen.screens {
            let window = OverlayWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
            window.setFrame(screen.frame, display: false)
            window.level = .screenSaver
            window.isOpaque = false
            window.backgroundColor = .clear
            window.hasShadow = false
            window.isReleasedWhenClosed = false
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

            let view = SelectionView(frame: NSRect(origin: .zero, size: screen.frame.size))
            view.hintText = hint
            view.onFinish = { rect in
                finish()
                guard let rect else {
                    cancelled()
                    return
                }
                let rounded = NSRect(x: rect.minX.rounded(), y: rect.minY.rounded(), width: rect.width.rounded(), height: rect.height.rounded())
                completion(rounded, screen)
            }
            window.contentView = view
            windows.append(window)
            window.orderFrontRegardless()
        }
        NSApp.activate(ignoringOtherApps: true)
        let mouse = NSEvent.mouseLocation
        let key = windows.first { $0.frame.contains(mouse) } ?? windows.first
        key?.makeKey()
        key?.makeFirstResponder(key?.contentView)
    }

    private static func finish() {
        windows.forEach { $0.orderOut(nil) }
        windows.removeAll()
    }
}

// MARK: - Scrolling capture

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

final class DashedBorder: NSView {
    override func draw(_ dirtyRect: NSRect) {
        let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 1.5, dy: 1.5), xRadius: 4, yRadius: 4)
        path.lineWidth = 2
        path.setLineDash([7, 4], count: 2, phase: 0)
        NSColor.controlAccentColor.setStroke()
        path.stroke()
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

final class ScrollSession: NSObject {
    private static var current: ScrollSession?
    /// Sideways: frames are turned a quarter for the stitcher and the result turned back.
    private let horizontal: Bool

    // Made once the border and the controls are on screen: a filter leaves out only the windows that
    // existed when it was made.
    private var filter: SCContentFilter?
    private let displayID: CGDirectDisplayID
    private let config: SCStreamConfiguration
    private let scale: CGFloat
    // The area in points from the display's top-left corner. The whole display is captured and the area
    // is cut out here: sourceRect alone came back slightly larger than asked on scaled displays.
    private let area: CGRect
    private let displayWidth: CGFloat
    private let stitcher = Stitcher()
    private let queue = DispatchQueue(label: "memento.stitch", qos: .userInitiated)
    private let border: NSPanel
    private let controls: NSPanel
    private let status = NSTextField(labelWithString: "Scroll down slowly")
    private var timer: Timer?
    private var busy = false
    private var done = false

    // Auto-scroll: scroll events are posted at the centre of the area until the page stops moving.
    private let auto: Bool
    private let center: CGPoint
    private var stepPoints: CGFloat
    private var lastStep: CGFloat = 0
    private var direction: CGFloat = 1
    private var movedOnce = false
    private var stillCount = 0
    private var lostCount = 0
    // Its own event source with no suppression: by default every posted event freezes the user's
    // mouse and keyboard for a quarter of a second.
    private let eventSource: CGEventSource? = {
        let source = CGEventSource(stateID: .privateState)
        source?.localEventsSuppressionInterval = 0
        return source
    }()

    static func toggle(horizontal: Bool) {
        if let current {
            current.finish()
            return
        }
        let previous = NSWorkspace.shared.frontmostApplication
        let hint = tr(horizontal ? "Drag over the area you will scroll sideways  ·  Esc cancels" : "Drag over the area you will scroll  ·  Esc cancels")
        Selection.pick(hint: hint, { rect, screen in
            previous?.activate()
            guard let session = ScrollSession(rect: rect, screen: screen, horizontal: horizontal) else {
                Toast.show("Could not start scrolling capture", symbol: "exclamationmark.triangle")
                return
            }
            current = session
            session.begin()
        }, cancelled: {
            previous?.activate()
        })
    }

    private init?(rect: NSRect, screen: NSScreen, horizontal: Bool) {
        let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
        guard let id = number?.uint32Value else { return nil }
        self.horizontal = horizontal
        displayID = id
        scale = screen.backingScaleFactor
        config = SCStreamConfiguration()
        area = CGRect(
            x: rect.minX - screen.frame.minX,
            y: screen.frame.maxY - rect.maxY,
            width: rect.width,
            height: rect.height
        )
        displayWidth = screen.frame.width
        config.width = Int(screen.frame.width * scale)
        config.height = Int(screen.frame.height * scale)
        config.showsCursor = false
        config.captureResolution = .best

        auto = CGPreflightPostEventAccess() || CGRequestPostEventAccess()
        // Near the left edge (line numbers in an editor), so no hover popup opens over the content.
        center = CGPoint(x: rect.minX + 6, y: (NSScreen.screens.first?.frame.maxY ?? 0) - rect.midY)
        stepPoints = max(40, (horizontal ? rect.width : rect.height) * 0.6)

        border = NSPanel(contentRect: rect.insetBy(dx: -6, dy: -6), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        controls = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        super.init()

        border.isOpaque = false
        border.backgroundColor = .clear
        border.ignoresMouseEvents = true
        border.hasShadow = false
        border.level = .statusBar
        border.isReleasedWhenClosed = false
        border.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        border.contentView = DashedBorder()

        buildControls(below: rect, on: screen)
    }

    private func buildControls(below rect: NSRect, on screen: NSScreen) {
        let icon = NSImageView(image: symbol(horizontal ? "arrow.right.circle.fill" : "arrow.down.circle.fill", "Scroll", size: 16))
        status.stringValue = tr(horizontal ? "Scroll right slowly" : "Scroll down slowly")
        icon.contentTintColor = .controlAccentColor
        status.font = .monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        status.textColor = .white
        status.lineBreakMode = .byTruncatingTail

        let cancel = NSButton(title: tr("Cancel"), target: self, action: #selector(cancel))
        cancel.controlSize = .large
        let finish = NSButton(title: tr("Done"), target: self, action: #selector(finish))
        finish.controlSize = .large
        finish.bezelColor = .controlAccentColor

        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        let stack = NSStackView(views: [icon, status, spacer, cancel, finish])
        stack.spacing = 10
        stack.edgeInsets = NSEdgeInsets(top: 0, left: 16, bottom: 0, right: 10)

        let size = NSSize(width: 420, height: 52)
        let visible = screen.visibleFrame
        let x = min(max(rect.midX - size.width / 2, visible.minX + 8), visible.maxX - size.width - 8)
        var y = rect.minY - size.height - 14
        if y < visible.minY {
            y = rect.maxY + 14
        }
        if y + size.height > visible.maxY {
            y = rect.minY + 14
        }

        let background = HUD(frame: NSRect(origin: .zero, size: size), radius: 16)
        stack.frame = background.bounds
        background.addSubview(stack)

        controls.setFrame(NSRect(origin: NSPoint(x: x, y: y), size: size), display: false)
        controls.contentView = background
        controls.isOpaque = false
        controls.backgroundColor = .clear
        controls.hasShadow = true
        controls.level = .statusBar
        controls.isReleasedWhenClosed = false
        controls.isMovableByWindowBackground = true
        controls.becomesKeyOnlyIfNeeded = true
        controls.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    }

    private func begin() {
        border.orderFrontRegardless()
        controls.orderFrontRegardless()
        status.stringValue = tr("Getting ready…")
        SCShareableContent.getExcludingDesktopWindows(false, onScreenWindowsOnly: false) { [weak self] content, _ in
            DispatchQueue.main.async {
                guard let self, !self.done else { return }
                guard let content, let display = content.displays.first(where: { $0.displayID == self.displayID }) else {
                    Toast.show("Allow Screen Recording for Memento in System Settings", symbol: "lock")
                    self.cancel()
                    return
                }
                let me = ProcessInfo.processInfo.processIdentifier
                self.filter = SCContentFilter(
                    display: display,
                    excludingApplications: content.applications.filter { $0.processID == me },
                    exceptingWindows: []
                )
                self.start()
            }
        }
    }

    private static let escapeHotKey: UInt32 = 90

    private func start() {
        // Esc anywhere stops scrolling and keeps what has been captured.
        HotKeys.register(id: ScrollSession.escapeHotKey, keyCode: kVK_Escape, modifiers: 0) { [weak self] in
            self?.finish()
        }
        if auto {
            status.stringValue = tr("Scrolling…  Esc stops")
            grab { [weak self] step in self?.advance(after: step) }
            return
        }
        Toast.show("Allow Accessibility for Memento to scroll automatically", symbol: "hand.raised")
        timer = Timer.scheduledTimer(withTimeInterval: 0.08, repeats: true) { [weak self] _ in
            self?.tick()
        }
        tick()
    }

    private func tick() {
        guard !busy, !done else { return }
        busy = true
        grab { [weak self] _ in self?.busy = false }
    }

    private func grab(_ then: @escaping (Stitcher.Step) -> Void) {
        guard let filter, !done else { return }
        SCScreenshotManager.captureImage(contentFilter: filter, configuration: config) { [weak self] screenshot, error in
            guard let self else { return }
            let frame = screenshot.flatMap(self.cut)
            guard let image = self.horizontal ? frame.flatMap({ rotated($0, clockwise: true) }) : frame else {
                DispatchQueue.main.async {
                    let message = error == nil ? "Could not capture this area" : "Allow Screen Recording for Memento in System Settings"
                    Toast.show(message, symbol: "exclamationmark.triangle")
                    self.cancel()
                }
                return
            }
            self.queue.async {
                let step = self.stitcher.add(image)
                let height = self.stitcher.pixelHeight
                DispatchQueue.main.async {
                    self.report(step, height: height)
                    then(step)
                }
            }
        }
    }

    private func cut(_ screenshot: CGImage) -> CGImage? {
        let factor = CGFloat(screenshot.width) / displayWidth
        let crop = CGRect(
            x: area.minX * factor,
            y: area.minY * factor,
            width: area.width * factor,
            height: area.height * factor
        ).integral
        return screenshot.cropping(to: crop)
    }

    private func advance(after step: Stitcher.Step) {
        guard !done else { return }
        switch step {
        case .full:
            finish()
            return
        case .first:
            break
        case .moved:
            movedOnce = true
            stillCount = 0
            lostCount = 0
        case .still:
            stillCount += 1
            if stillCount >= 3 {
                finish()
                return
            }
            // Nothing moved on the first tries: this app scrolls the other way round.
            if !movedOnce, stillCount == 2 {
                direction = -direction
            }
        case .lost:
            lostCount += 1
            if lostCount > 4 {
                if !movedOnce {
                    Toast.show("Could not follow this page: try scrolling by hand", symbol: "exclamationmark.triangle")
                }
                finish()
                return
            }
            scroll(by: -lastStep)
            stepPoints = max(40, stepPoints / 2)
            lastStep = 0
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
                self?.grab { self?.advance(after: $0) }
            }
            return
        }
        lastStep = stepPoints * direction
        scroll(by: lastStep)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
            self?.grab { self?.advance(after: $0) }
        }
    }

    /// Positive points scroll the content down, as a wheel would.
    private func scroll(by points: CGFloat) {
        var remaining = Int(points.rounded())
        while remaining != 0 {
            let chunk = remaining > 0 ? min(remaining, 40) : max(remaining, -40)
            let event = CGEvent(
                scrollWheelEvent2Source: eventSource,
                units: .pixel,
                wheelCount: 2,
                wheel1: horizontal ? 0 : Int32(-chunk),
                wheel2: horizontal ? Int32(-chunk) : 0,
                wheel3: 0
            )
            event?.location = center
            event?.post(tap: .cghidEventTap)
            remaining -= chunk
        }
    }

    private func report(_ step: Stitcher.Step, height: Int) {
        guard !done else { return }
        switch step {
        case .lost:
            status.stringValue = tr(auto ? "Catching up…" : (horizontal ? "Too fast: scroll back a bit" : "Too fast: scroll back up a bit"))
        case .full:
            status.stringValue = tr(horizontal ? "Maximum width reached" : "Maximum height reached")
        case .first, .moved, .still:
            let manual = horizontal ? "Scroll right slowly…  Esc stops" : "Scroll down slowly…  Esc stops"
            status.stringValue = tr(auto ? "Scrolling…  Esc stops" : manual)
        }
    }

    @objc private func finish() {
        guard !done else { return }
        done = true
        timer?.invalidate()
        status.stringValue = tr("Stitching…")
        queue.async {
            var composed = self.stitcher.composedImage()
            if self.horizontal {
                composed = composed.flatMap { rotated($0, clockwise: false) }
            }
            DispatchQueue.main.async {
                self.close()
                guard let composed else { return }
                let size = NSSize(width: CGFloat(composed.width) / self.scale, height: CGFloat(composed.height) / self.scale)
                Captured.deliver(NSImage(cgImage: composed, size: size))
            }
        }
    }

    @objc private func cancel() {
        done = true
        timer?.invalidate()
        close()
    }

    private func close() {
        HotKeys.unregister(id: ScrollSession.escapeHotKey)
        border.orderOut(nil)
        controls.orderOut(nil)
        if ScrollSession.current === self {
            ScrollSession.current = nil
        }
    }
}

// MARK: - Screen recording

enum Permission {
    static func request(_ type: AVMediaType, _ done: @escaping (Bool) -> Void) {
        switch AVCaptureDevice.authorizationStatus(for: type) {
        case .authorized:
            done(true)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: type) { granted in
                DispatchQueue.main.async { done(granted) }
            }
        default:
            done(false)
        }
    }
}

final class BubbleView: NSView {
    var onDoubleClick: (() -> Void)?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        if event.clickCount == 2 {
            onDoubleClick?()
            return
        }
        window?.performDrag(with: event)
    }
}

/// The camera and microphone chosen for recordings, remembered between them. A device that is gone falls
/// back to the system default.
enum Devices {
    static var cameras: [AVCaptureDevice] {
        AVCaptureDevice.DiscoverySession(deviceTypes: [.builtInWideAngleCamera, .external, .continuityCamera], mediaType: .video, position: .unspecified).devices
    }

    static var microphones: [AVCaptureDevice] {
        AVCaptureDevice.DiscoverySession(deviceTypes: [.microphone, .external], mediaType: .audio, position: .unspecified).devices
    }

    static var camera: AVCaptureDevice? {
        chosen(from: cameras, key: "camera") ?? AVCaptureDevice.default(for: .video)
    }

    static var microphone: AVCaptureDevice? {
        chosen(from: microphones, key: "microphone") ?? AVCaptureDevice.default(for: .audio)
    }

    static func choose(_ device: AVCaptureDevice) {
        UserDefaults.standard.set(device.uniqueID, forKey: device.hasMediaType(.video) ? "camera" : "microphone")
    }

    private static func chosen(from devices: [AVCaptureDevice], key: String) -> AVCaptureDevice? {
        guard let id = UserDefaults.standard.string(forKey: key) else { return nil }
        return devices.first { $0.uniqueID == id }
    }
}

/// Your camera in a round bubble over the screen. It is an ordinary window, so it is recorded with the screen.
final class CameraBubble {
    let panel: NSPanel
    private let session = AVCaptureSession()
    private let view: BubbleView
    private var sizeIndex = 1
    private static let sizes: [CGFloat] = [150, 220, 320]

    init?(near rect: NSRect) {
        guard
            let device = Devices.camera,
            let input = try? AVCaptureDeviceInput(device: device),
            session.canAddInput(input)
        else { return nil }
        session.beginConfiguration()
        session.sessionPreset = .high
        session.addInput(input)
        session.commitConfiguration()

        let side = CameraBubble.sizes[1]
        let frame = NSRect(x: rect.minX + 24, y: rect.minY + 24, width: side, height: side)
        let bubblePanel = NSPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        bubblePanel.isOpaque = false
        bubblePanel.backgroundColor = .clear
        bubblePanel.hasShadow = true
        bubblePanel.level = .statusBar
        bubblePanel.isReleasedWhenClosed = false
        bubblePanel.hidesOnDeactivate = false
        bubblePanel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]

        let bubbleView = BubbleView(frame: NSRect(origin: .zero, size: frame.size))
        bubbleView.autoresizingMask = [.width, .height]
        bubbleView.wantsLayer = true
        if let layer = bubbleView.layer {
            layer.cornerRadius = side / 2
            layer.masksToBounds = true
            layer.borderWidth = 3
            layer.borderColor = NSColor.white.withAlphaComponent(0.9).cgColor
            layer.backgroundColor = NSColor.black.cgColor
            let preview = AVCaptureVideoPreviewLayer(session: session)
            preview.videoGravity = .resizeAspectFill
            preview.frame = bubbleView.bounds
            preview.autoresizingMask = [.layerWidthSizable, .layerHeightSizable]
            // Like a mirror, as people expect to see themselves.
            if let connection = preview.connection, connection.isVideoMirroringSupported {
                connection.automaticallyAdjustsVideoMirroring = false
                connection.isVideoMirrored = true
            }
            layer.addSublayer(preview)
        }
        bubbleView.toolTip = tr("Double-click to change size, drag to move")
        bubblePanel.contentView = bubbleView
        panel = bubblePanel
        view = bubbleView
        view.onDoubleClick = { [weak self] in
            self?.cycleSize()
        }
    }

    func show() {
        panel.orderFrontRegardless()
        let session = self.session
        DispatchQueue.global(qos: .userInitiated).async {
            session.startRunning()
        }
    }

    func close() {
        panel.orderOut(nil)
        let session = self.session
        DispatchQueue.global(qos: .utility).async {
            session.stopRunning()
        }
    }

    private func cycleSize() {
        sizeIndex = (sizeIndex + 1) % CameraBubble.sizes.count
        let side = CameraBubble.sizes[sizeIndex]
        let old = panel.frame
        let frame = NSRect(x: old.midX - side / 2, y: old.midY - side / 2, width: side, height: side)
        view.layer?.cornerRadius = side / 2
        panel.setFrame(frame, display: true, animate: true)
    }
}

/// A round switch for a recording source: white when on, dim and struck through when off.
final class SourceToggle: NSButton {
    private let onSymbol: String
    private let offSymbol: String
    private let tip: String

    var isOn = true {
        didSet { refresh() }
    }

    init(on: String, off: String, tip: String) {
        onSymbol = on
        offSymbol = off
        self.tip = tip
        super.init(frame: NSRect(x: 0, y: 0, width: 38, height: 38))
        isBordered = false
        title = ""
        imagePosition = .imageOnly
        wantsLayer = true
        layer?.cornerRadius = 19
        translatesAutoresizingMaskIntoConstraints = false
        widthAnchor.constraint(equalToConstant: 38).isActive = true
        heightAnchor.constraint(equalToConstant: 38).isActive = true
        refresh()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    // The size set by constraints is the whole round shape.
    override var alignmentRectInsets: NSEdgeInsets { NSEdgeInsetsZero }

    override var isEnabled: Bool {
        didSet { alphaValue = isEnabled ? 1 : 0.5 }
    }

    private func refresh() {
        image = symbol(isOn ? onSymbol : offSymbol, tip, size: 15)
        contentTintColor = isOn ? .black : NSColor.white.withAlphaComponent(0.75)
        layer?.backgroundColor = (isOn ? NSColor.white : NSColor.white.withAlphaComponent(0.14)).cgColor
        toolTip = tr(isOn ? "%@: on" : "%@: off", tr(tip))
        setAccessibilityLabel(toolTip)
    }
}

/// A filled capsule button for dark panels.
final class CapsuleButton: NSButton {
    init(title: String, symbol name: String?, fill: NSColor, target: AnyObject?, action: Selector) {
        super.init(frame: .zero)
        self.target = target
        self.action = action
        isBordered = false
        wantsLayer = true
        layer?.backgroundColor = fill.cgColor
        layer?.cornerRadius = 18
        contentTintColor = .white
        if let name {
            image = symbol(name, title.isEmpty ? name : title, size: 13)
            imagePosition = title.isEmpty ? .imageOnly : .imageLeading
            imageHugsTitle = true
        }
        attributedTitle = NSAttributedString(string: title.isEmpty ? "" : " " + title, attributes: [
            .foregroundColor: NSColor.white,
            .font: NSFont.systemFont(ofSize: 13, weight: .semibold),
        ])
        translatesAutoresizingMaskIntoConstraints = false
        heightAnchor.constraint(equalToConstant: 36).isActive = true
        widthAnchor.constraint(equalToConstant: max(36, ceil(intrinsicContentSize.width) + (title.isEmpty ? 0 : 30))).isActive = true
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override var alignmentRectInsets: NSEdgeInsets { NSEdgeInsetsZero }

    override var isEnabled: Bool {
        didSet { alphaValue = isEnabled ? 1 : 0.5 }
    }
}

/// Records the screen or an area to an MP4, with the camera bubble, the microphone and the system sound.
final class Recorder: NSObject, SCStreamDelegate, SCStreamOutput, SCRecordingOutputDelegate {
    private(set) static var current: Recorder?
    /// Tells the menu bar icon and menu to follow the recording.
    static var onChange: (() -> Void)?

    private enum Phase {
        case setup, countdown, recording, finishing
    }

    private var phase = Phase.setup
    private let screen: NSScreen
    private let area: NSRect?
    private let displayID: CGDirectDisplayID
    private let url: URL
    private var camera: CameraBubble?
    private let controls = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
    private var border: NSPanel?
    private let cameraToggle = SourceToggle(on: "video.fill", off: "video.slash.fill", tip: "Camera")
    private let microphoneToggle = SourceToggle(on: "mic.fill", off: "mic.slash.fill", tip: "Microphone")
    private let soundToggle = SourceToggle(on: "speaker.wave.2.fill", off: "speaker.slash.fill", tip: "System sound")
    private var devicesButton: NSButton?
    private let status = NSTextField(labelWithString: "")
    private let timeLabel = NSTextField(labelWithString: "0:00")
    private var setupRow = NSStackView()
    private var recordingRow = NSStackView()
    private var stream: SCStream?
    private var recording: SCRecordingOutput?
    private var started: Date?
    private var ticker: Timer?
    private var finished = false
    private var discarding = false
    private let queue = DispatchQueue(label: "memento.record")

    static var isRecording: Bool {
        current?.phase == .recording
    }

    static func toggle(area: Bool) {
        if let current {
            current.stopOrCancel()
            return
        }
        guard area else {
            let mouse = NSEvent.mouseLocation
            let screen = NSScreen.screens.first { $0.frame.contains(mouse) } ?? NSScreen.main ?? NSScreen.screens[0]
            begin(area: nil, screen: screen)
            return
        }
        let previous = NSWorkspace.shared.frontmostApplication
        Selection.pick(hint: tr("Drag over the area to record  ·  Esc cancels"), { rect, screen in
            previous?.activate()
            begin(area: rect, screen: screen)
        }, cancelled: {
            previous?.activate()
        })
    }

    private static func begin(area: NSRect?, screen: NSScreen) {
        guard let recorder = Recorder(area: area, screen: screen) else {
            Toast.show("Could not start recording", symbol: "exclamationmark.triangle")
            return
        }
        current = recorder
        recorder.showSetup()
        onChange?()
    }

    private init?(area: NSRect?, screen: NSScreen) {
        let number = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber
        guard let id = number?.uint32Value else { return nil }
        displayID = id
        self.screen = screen
        self.area = area
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        url = Storage.videoFolder.appendingPathComponent("Memento \(formatter.string(from: Date())).mp4")
        super.init()
        if let area {
            let frame = NSPanel(contentRect: area.insetBy(dx: -6, dy: -6), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
            frame.isOpaque = false
            frame.backgroundColor = .clear
            frame.ignoresMouseEvents = true
            frame.hasShadow = false
            frame.level = .statusBar
            frame.isReleasedWhenClosed = false
            frame.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            frame.contentView = DashedBorder()
            border = frame
        }
        buildControls()
    }

    // MARK: Controls

    private func buildControls() {
        soundToggle.isOn = false
        for toggle in [cameraToggle, microphoneToggle, soundToggle] {
            toggle.target = self
            toggle.action = #selector(sourceTapped(_:))
        }

        status.font = .systemFont(ofSize: 13, weight: .medium)
        status.textColor = .white
        status.lineBreakMode = .byTruncatingTail
        status.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)

        let devices = CapsuleButton(title: "", symbol: "chevron.down", fill: NSColor.white.withAlphaComponent(0.14), target: self, action: #selector(devicesTapped(_:)))
        devices.toolTip = tr("Choose camera and microphone")
        devices.setAccessibilityLabel(devices.toolTip)
        devicesButton = devices
        let cancel = CapsuleButton(title: tr("Cancel"), symbol: nil, fill: NSColor.white.withAlphaComponent(0.14), target: self, action: #selector(cancelTapped))
        let start = CapsuleButton(title: tr("Start Recording"), symbol: "record.circle", fill: .systemRed, target: self, action: #selector(startTapped))
        start.keyEquivalent = "\r"
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        setupRow = NSStackView(views: [cameraToggle, microphoneToggle, soundToggle, devices, status, spacer, cancel, start])
        setupRow.setCustomSpacing(4, after: soundToggle)
        setupRow.setCustomSpacing(16, after: devices)

        let dot = NSImageView(image: symbol("record.circle.fill", "Recording", size: 17))
        dot.contentTintColor = .systemRed
        timeLabel.font = .monospacedDigitSystemFont(ofSize: 15, weight: .semibold)
        timeLabel.textColor = .white
        let discard = CapsuleButton(title: "", symbol: "trash", fill: NSColor.white.withAlphaComponent(0.14), target: self, action: #selector(discardTapped))
        discard.toolTip = tr("Discard the recording")
        discard.setAccessibilityLabel(discard.toolTip)
        let stop = CapsuleButton(title: tr("Stop"), symbol: "stop.fill", fill: .systemRed, target: self, action: #selector(stopTapped))
        let gap = NSView()
        gap.setContentHuggingPriority(.defaultLow, for: .horizontal)
        recordingRow = NSStackView(views: [dot, timeLabel, gap, discard, stop])
        recordingRow.isHidden = true

        // Room for the countdown text between the switches and the buttons.
        let width = max(420, ceil(setupRow.fittingSize.width) + 24 + 110)
        let size = NSSize(width: width, height: 60)
        let background = HUD(frame: NSRect(origin: .zero, size: size), radius: 30)
        for row in [setupRow, recordingRow] {
            row.orientation = .horizontal
            row.alignment = .centerY
            row.spacing = 8
            row.translatesAutoresizingMaskIntoConstraints = false
            background.addSubview(row)
            NSLayoutConstraint.activate([
                row.leadingAnchor.constraint(equalTo: background.leadingAnchor, constant: 12),
                row.trailingAnchor.constraint(equalTo: background.trailingAnchor, constant: -12),
                row.centerYAnchor.constraint(equalTo: background.centerYAnchor),
            ])
        }
        recordingRow.edgeInsets = NSEdgeInsets(top: 0, left: 6, bottom: 0, right: 0)

        let visible = screen.visibleFrame
        var origin = NSPoint(x: visible.midX - size.width / 2, y: visible.minY + 28)
        if let area {
            origin.x = min(max(area.midX - size.width / 2, visible.minX + 8), visible.maxX - size.width - 8)
            origin.y = area.minY - size.height - 16
            if origin.y < visible.minY { origin.y = area.maxY + 16 }
            if origin.y + size.height > visible.maxY { origin.y = area.minY + 16 }
        }
        controls.setFrame(NSRect(origin: origin, size: size), display: false)
        controls.contentView = background
        controls.isOpaque = false
        controls.backgroundColor = .clear
        controls.hasShadow = true
        controls.level = .statusBar
        controls.isReleasedWhenClosed = false
        controls.isMovableByWindowBackground = true
        controls.becomesKeyOnlyIfNeeded = true
        controls.hidesOnDeactivate = false
        controls.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
    }

    private func showSetup() {
        border?.orderFrontRegardless()
        controls.orderFrontRegardless()
        sourcesChanged()
    }

    @objc private func devicesTapped(_ sender: NSButton) {
        guard phase == .setup else { return }
        let menu = NSMenu()
        for (title, devices, current) in [
            (tr("Camera"), Devices.cameras, Devices.camera),
            (tr("Microphone"), Devices.microphones, Devices.microphone),
        ] {
            if !menu.items.isEmpty {
                menu.addItem(.separator())
            }
            menu.addItem(.sectionHeader(title: title))
            if devices.isEmpty {
                let none = menu.addItem(withTitle: tr("None found"), action: nil, keyEquivalent: "")
                none.isEnabled = false
            }
            for device in devices {
                let item = menu.addItem(withTitle: device.localizedName, action: #selector(deviceChosen(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = device
                item.state = device.uniqueID == current?.uniqueID ? .on : .off
            }
        }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: sender.bounds.height + 6), in: sender)
    }

    @objc private func deviceChosen(_ sender: NSMenuItem) {
        guard phase == .setup, let device = sender.representedObject as? AVCaptureDevice else { return }
        let inUse = device.uniqueID == (device.hasMediaType(.video) ? Devices.camera : Devices.microphone)?.uniqueID
        Devices.choose(device)
        if device.hasMediaType(.video) {
            // Show the new camera in the bubble straight away; the one in use keeps its bubble where it is.
            if !inUse {
                camera?.close()
                camera = nil
            }
            cameraToggle.isOn = true
        } else {
            microphoneToggle.isOn = true
        }
        sourcesChanged()
    }

    @objc private func sourceTapped(_ sender: SourceToggle) {
        sender.isOn.toggle()
        sourcesChanged()
    }

    @objc private func sourcesChanged() {
        guard phase == .setup else { return }
        if cameraToggle.isOn {
            showCamera()
        } else {
            camera?.close()
            camera = nil
        }
    }

    private func showCamera() {
        guard camera == nil else { return }
        Permission.request(.video) { [weak self] granted in
            guard let self, self.phase == .setup, self.camera == nil else { return }
            guard granted else {
                Toast.show("Allow Camera for Memento in System Settings", symbol: "video.slash")
                self.cameraToggle.isOn = false
                return
            }
            guard let bubble = CameraBubble(near: self.area ?? self.screen.visibleFrame) else {
                Toast.show("No camera found", symbol: "video.slash")
                self.cameraToggle.isOn = false
                return
            }
            self.camera = bubble
            bubble.show()
        }
    }

    @objc private func startTapped() {
        guard phase == .setup else { return }
        phase = .countdown
        for toggle in [cameraToggle, microphoneToggle, soundToggle] {
            toggle.isEnabled = false
        }
        devicesButton?.isEnabled = false
        let go = { [weak self] in
            self?.countdown(3)
        }
        guard microphoneToggle.isOn else {
            go()
            return
        }
        Permission.request(.audio) { [weak self] granted in
            if !granted {
                Toast.show("Allow Microphone for Memento in System Settings", symbol: "mic.slash")
                self?.microphoneToggle.isOn = false
            }
            go()
        }
    }

    private func countdown(_ left: Int) {
        guard phase == .countdown else { return }
        guard left > 0 else {
            Toast.hide()
            status.stringValue = ""
            beginCapture()
            return
        }
        status.stringValue = tr("Starting in %d…", left)
        Toast.show("\(left)", symbol: "record.circle")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            self?.countdown(left - 1)
        }
    }

    // MARK: Capture

    private func beginCapture() {
        SCShareableContent.getExcludingDesktopWindows(false, onScreenWindowsOnly: true) { [weak self] content, _ in
            DispatchQueue.main.async {
                guard let self, self.phase == .countdown else { return }
                guard let content, let display = content.displays.first(where: { $0.displayID == self.displayID }) else {
                    Toast.show("Allow Screen Recording for Memento in System Settings", symbol: "lock")
                    self.close()
                    return
                }
                do {
                    try self.startStream(content: content, display: display)
                } catch {
                    Toast.show(tr("Could not start recording: %@", error.localizedDescription), symbol: "exclamationmark.triangle")
                    self.close()
                }
            }
        }
    }

    private func startStream(content: SCShareableContent, display: SCDisplay) throws {
        try FileManager.default.createDirectory(at: Storage.videoFolder, withIntermediateDirectories: true)
        // Memento's own windows stay out of the video, except the camera bubble.
        let me = ProcessInfo.processInfo.processIdentifier
        let bubbleID = camera.map { CGWindowID($0.panel.windowNumber) }
        let filter = SCContentFilter(
            display: display,
            excludingApplications: content.applications.filter { $0.processID == me },
            exceptingWindows: content.windows.filter { $0.windowID == bubbleID }
        )

        let config = SCStreamConfiguration()
        var points = screen.frame.size
        if let area {
            config.sourceRect = CGRect(
                x: area.minX - screen.frame.minX,
                y: screen.frame.maxY - area.maxY,
                width: area.width,
                height: area.height
            )
            points = area.size
        }
        // Sharp but light: the longer side at most 2560 pixels, even sizes for the encoder.
        let scale = screen.backingScaleFactor
        let fit = min(1, 2560 / (max(points.width, points.height) * scale))
        config.width = max(2, Int(points.width * scale * fit) / 2 * 2)
        config.height = max(2, Int(points.height * scale * fit) / 2 * 2)
        config.minimumFrameInterval = CMTime(value: 1, timescale: 30)
        config.showsCursor = true
        config.showMouseClicks = true
        config.capturesAudio = soundToggle.isOn
        config.excludesCurrentProcessAudio = true
        let microphone = microphoneToggle.isOn ? Devices.microphone : nil
        config.captureMicrophone = microphone != nil
        config.microphoneCaptureDeviceID = microphone?.uniqueID

        let stream = SCStream(filter: filter, configuration: config, delegate: self)
        try stream.addStreamOutput(self, type: .screen, sampleHandlerQueue: queue)
        if config.capturesAudio {
            try stream.addStreamOutput(self, type: .audio, sampleHandlerQueue: queue)
        }
        if config.captureMicrophone {
            try stream.addStreamOutput(self, type: .microphone, sampleHandlerQueue: queue)
        }
        let recordingConfig = SCRecordingOutputConfiguration()
        recordingConfig.outputURL = url
        recordingConfig.outputFileType = .mp4
        recordingConfig.videoCodecType = .h264
        let output = SCRecordingOutput(configuration: recordingConfig, delegate: self)
        try stream.addRecordingOutput(output)
        self.stream = stream
        recording = output

        stream.startCapture { [weak self] error in
            DispatchQueue.main.async {
                guard let self else { return }
                if let error {
                    Toast.show(tr("Could not start recording: %@", error.localizedDescription), symbol: "exclamationmark.triangle")
                    self.close()
                    return
                }
                self.recordingStarted()
            }
        }
    }

    private func recordingStarted() {
        guard phase == .countdown else { return }
        phase = .recording
        started = Date()
        setupRow.isHidden = true
        recordingRow.isHidden = false
        ticker = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            self?.tick()
        }
        tick()
        Recorder.onChange?()
    }

    private func tick() {
        guard let started else { return }
        let seconds = Int(Date().timeIntervalSince(started))
        timeLabel.stringValue = String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    func stopOrCancel() {
        switch phase {
        case .setup, .countdown:
            close()
        case .recording:
            stop()
        case .finishing:
            break
        }
    }

    @objc private func stopTapped() {
        stop()
    }

    @objc private func cancelTapped() {
        close()
    }

    @objc private func discardTapped() {
        discarding = true
        if phase == .recording {
            stop()
        } else {
            close()
        }
    }

    private func stop() {
        guard phase == .recording, let stream else { return }
        phase = .finishing
        ticker?.invalidate()
        timeLabel.stringValue = tr("Saving video…")
        stream.stopCapture { [weak self] _ in
            // The recording output reports the finished file; this is the fallback if it stays silent.
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                self?.finish()
            }
        }
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        close()
        if discarding {
            try? FileManager.default.removeItem(at: url)
            Toast.show("Recording discarded", symbol: "trash")
            return
        }
        let size = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? 0
        guard size > 0 else {
            Toast.show("Could not save the recording", symbol: "exclamationmark.triangle")
            return
        }
        let file = url
        VideoPoster.make(file) { poster, duration in
            QuickAccess.showVideo(file, poster: poster, duration: duration)
        }
    }

    private func close() {
        ticker?.invalidate()
        controls.orderOut(nil)
        border?.orderOut(nil)
        camera?.close()
        camera = nil
        if phase == .setup || phase == .countdown {
            phase = .finishing
        }
        if Recorder.current === self {
            Recorder.current = nil
        }
        Recorder.onChange?()
    }

    // MARK: Stream callbacks

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {}

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        DispatchQueue.main.async {
            guard self.phase == .recording else { return }
            Toast.show(tr("Recording stopped: %@", error.localizedDescription), symbol: "exclamationmark.triangle")
            self.phase = .finishing
            self.ticker?.invalidate()
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                self.finish()
            }
        }
    }

    func recordingOutputDidFinishRecording(_ recordingOutput: SCRecordingOutput) {
        DispatchQueue.main.async {
            self.finish()
        }
    }

    func recordingOutput(_ recordingOutput: SCRecordingOutput, didFailWithError error: Error) {
        DispatchQueue.main.async {
            Toast.show(tr("Recording failed: %@", error.localizedDescription), symbol: "exclamationmark.triangle")
            if self.phase == .recording {
                self.stop()
            }
        }
    }
}

enum VideoPoster {
    /// The first frame and the length of a video, for its thumbnail.
    static func make(_ url: URL, _ done: @escaping (NSImage?, Double) -> Void) {
        let asset = AVURLAsset(url: url)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 640, height: 640)
        Task {
            let duration = (try? await asset.load(.duration)).map { CMTimeGetSeconds($0) } ?? 0
            let at = CMTime(seconds: min(0.5, duration / 2), preferredTimescale: 600)
            let frame = try? await generator.image(at: at).image
            await MainActor.run {
                done(frame.map { NSImage(cgImage: $0, size: NSSize(width: $0.width, height: $0.height)) }, duration.isFinite ? duration : 0)
            }
        }
    }
}


// MARK: - Global hotkeys

enum HotKeys {
    private static var actions: [UInt32: () -> Void] = [:]
    private static var refs: [UInt32: EventHotKeyRef] = [:]

    static func install() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var id = EventHotKeyID()
            GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &id
            )
            DispatchQueue.main.async { HotKeys.actions[id.id]?() }
            return noErr
        }, 1, &spec, nil, nil)
    }

    @discardableResult
    static func register(id: UInt32, keyCode: Int, modifiers: Int = cmdKey | shiftKey, action: @escaping () -> Void) -> Bool {
        actions[id] = action
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            UInt32(keyCode),
            UInt32(modifiers),
            EventHotKeyID(signature: OSType(0x4D45_4D4F), id: id),
            GetApplicationEventTarget(),
            0,
            &ref
        )
        if let ref { refs[id] = ref }
        return status == noErr
    }

    static func unregister(id: UInt32) {
        if let ref = refs.removeValue(forKey: id) {
            UnregisterEventHotKey(ref)
        }
        actions[id] = nil
    }
}

// MARK: - App

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private var statusItem: NSStatusItem?
    // Made anew with the menu: an item or a submenu cannot sit in two menus at once.
    private var loginItem = NSMenuItem()
    private var recentMenu = NSMenu()
    private var capturing = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        Storage.clearShareFiles()
        buildMainMenu()

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = Icons.menuBar
        item.button?.toolTip = "Memento"
        statusItem = item
        buildStatusMenu()
        Recorder.onChange = { [weak self] in
            self?.recordingChanged()
        }

        HotKeys.install()
        let taken = [
            HotKeys.register(id: 1, keyCode: kVK_ANSI_2, action: captureArea) ? nil : "⇧⌘2",
            HotKeys.register(id: 2, keyCode: kVK_ANSI_7, action: captureText) ? nil : "⇧⌘7",
            HotKeys.register(id: 3, keyCode: kVK_ANSI_8, action: capturePin) ? nil : "⇧⌘8",
            HotKeys.register(id: 4, keyCode: kVK_ANSI_9, action: captureScrolling) ? nil : "⇧⌘9",
            HotKeys.register(id: 5, keyCode: kVK_ANSI_1, action: captureCode) ? nil : "⇧⌘1",
            HotKeys.register(id: 6, keyCode: kVK_ANSI_6, action: captureWindow) ? nil : "⇧⌘6",
            HotKeys.register(id: 7, keyCode: kVK_ANSI_0, action: captureScreen) ? nil : "⇧⌘0",
            HotKeys.register(id: 8, keyCode: kVK_ANSI_9, modifiers: cmdKey | shiftKey | optionKey, action: captureScrollingSideways) ? nil : "⌥⇧⌘9",
            HotKeys.register(id: 9, keyCode: kVK_ANSI_0, modifiers: cmdKey | shiftKey | optionKey, action: recordScreen) ? nil : "⌥⇧⌘0",
            HotKeys.register(id: 10, keyCode: kVK_ANSI_2, modifiers: cmdKey | shiftKey | optionKey, action: recordArea) ? nil : "⌥⇧⌘2",
        ].compactMap { $0 }
        if !taken.isEmpty {
            Toast.show(tr("Shortcut taken by another app: %@", taken.joined(separator: ", ")), symbol: "keyboard")
        }
        if !UserDefaults.standard.bool(forKey: "welcomed") {
            UserDefaults.standard.set(true, forKey: "welcomed")
            Toast.show(tr("Memento lives in the menu bar. ⇧⌘2 captures an area"), symbol: "menubar.arrow.up.rectangle")
        }
    }

    /// Opening the app again from Applications, Launchpad or Spotlight shows its menu.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            statusItem?.button?.performClick(nil)
        }
        return false
    }

    /// Built again when the language changes.
    private func buildStatusMenu() {
        let menu = NSMenu()
        menu.delegate = self
        if Recorder.current != nil {
            let stop = NSMenuItem(title: tr("Stop Recording"), action: #selector(stopRecording), keyEquivalent: "")
            stop.setSymbol("stop.circle.fill")
            stop.target = self
            menu.addItem(stop)
            menu.addItem(.separator())
        }
        menu.addItem(entry("Capture Area", "crop", #selector(captureArea), "2"))
        menu.addItem(entry("Capture Window", "macwindow", #selector(captureWindow), "6"))
        menu.addItem(entry("Capture Screen", "display", #selector(captureScreen), "0"))
        menu.addItem(entry("Scrolling Capture", "arrow.down.to.line.compact", #selector(captureScrolling), "9"))
        let sideways = entry("Scrolling Capture Sideways", "arrow.right.to.line.compact", #selector(captureScrollingSideways), "9")
        sideways.keyEquivalentModifierMask = [.command, .shift, .option]
        menu.addItem(sideways)
        let timer = NSMenuItem(title: tr("Capture with Timer"), action: nil, keyEquivalent: "")
        timer.setSymbol("timer")
        let timerMenu = NSMenu()
        for seconds in [3, 5, 10] {
            let choice = timerMenu.add(Localization.seconds(seconds), "timer", #selector(captureTimed(_:)), target: self)
            choice.tag = seconds
        }
        timer.submenu = timerMenu
        menu.addItem(timer)
        menu.addItem(.separator())
        for (title, icon, action, key) in [
            ("Record Screen", "record.circle", #selector(recordScreen), "0"),
            ("Record Area", "rectangle.dashed.badge.record", #selector(recordArea), "2"),
        ] {
            let record = entry(title, icon, action, key)
            record.keyEquivalentModifierMask = [.command, .shift, .option]
            menu.addItem(record)
        }
        menu.addItem(.separator())
        menu.addItem(entry("Capture Text", "text.viewfinder", #selector(captureText), "7"))
        menu.addItem(entry("Capture and Pin", "pin", #selector(capturePin), "8"))
        menu.addItem(entry("Read QR Code", "qrcode.viewfinder", #selector(captureCode), "1"))
        menu.addItem(.separator())
        let recent = NSMenuItem(title: tr("Recent Captures"), action: nil, keyEquivalent: "")
        recent.setSymbol("clock.arrow.circlepath")
        recentMenu = NSMenu()
        recentMenu.delegate = self
        recent.submenu = recentMenu
        menu.addItem(recent)
        menu.addItem(entry("Open Screenshots Folder", "folder", #selector(openFolder), ""))
        loginItem = NSMenuItem(title: tr("Launch at Login"), action: #selector(toggleLogin), keyEquivalent: "")
        loginItem.target = self
        loginItem.setSymbol("power")
        menu.addItem(loginItem)
        let language = NSMenuItem(title: tr("Language"), action: nil, keyEquivalent: "")
        language.setSymbol("globe")
        let languages = NSMenu()
        for (choice, title) in [(Language.system, tr("Same as System")), (.english, "English"), (.ukrainian, "Українська")] {
            let option = languages.addItem(withTitle: title, action: #selector(chooseLanguage(_:)), keyEquivalent: "")
            option.target = self
            option.representedObject = choice.rawValue
            option.state = Localization.choice == choice ? .on : .off
        }
        language.submenu = languages
        menu.addItem(language)
        menu.addItem(.separator())
        let quit = menu.addItem(withTitle: tr("Quit Memento"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        quit.setSymbol("xmark.circle")
        statusItem?.menu = menu
    }

    @objc private func chooseLanguage(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String, let choice = Language(rawValue: raw) else { return }
        Localization.choice = choice
        buildStatusMenu()
        Toast.show(tr("Language: %@", Localization.isUkrainian ? "Українська" : "English"), symbol: "globe")
    }

    func applicationWillTerminate(_ notification: Notification) {
        Editor.saveAll()
    }

    private func entry(_ title: String, _ icon: String, _ action: Selector, _ key: String) -> NSMenuItem {
        let item = NSMenuItem(title: tr(title), action: action, keyEquivalent: key)
        item.keyEquivalentModifierMask = [.command, .shift]
        item.setSymbol(icon)
        item.target = self
        return item
    }

    private func buildMainMenu() {
        let main = NSMenu()

        let appMenu = NSMenu()
        appMenu.add("Quit Memento", "xmark.circle", #selector(NSApplication.terminate(_:)), key: "q")
        let appItem = NSMenuItem()
        appItem.submenu = appMenu
        main.addItem(appItem)

        let fileMenu = NSMenu(title: "File")
        fileMenu.add("Save", "square.and.arrow.down", #selector(Canvas.saveDocument(_:)), key: "s")
        fileMenu.add("Close", "xmark", #selector(NSWindow.performClose(_:)), key: "w")
        let fileItem = NSMenuItem()
        fileItem.submenu = fileMenu
        main.addItem(fileItem)

        let editMenu = NSMenu(title: "Edit")
        editMenu.add("Undo", "arrow.uturn.backward", #selector(Canvas.undo(_:)), key: "z")
        editMenu.add("Cut", "scissors", #selector(NSText.cut(_:)), key: "x")
        editMenu.add("Copy", "doc.on.doc", #selector(NSText.copy(_:)), key: "c")
        editMenu.add("Paste", "doc.on.clipboard", #selector(NSText.paste(_:)), key: "v")
        editMenu.add("Select All", "checklist", #selector(NSText.selectAll(_:)), key: "a")
        let editItem = NSMenuItem()
        editItem.submenu = editMenu
        main.addItem(editItem)

        let viewMenu = NSMenu(title: "View")
        viewMenu.add("Zoom to Fit", "arrow.up.left.and.arrow.down.right", #selector(Canvas.zoomToFit(_:)), key: "0")
        viewMenu.add("Actual Size", "1.magnifyingglass", #selector(Canvas.zoomActualSize(_:)), key: "1")
        viewMenu.add("Zoom In", "plus.magnifyingglass", #selector(Canvas.zoomIn(_:)), key: "=")
        viewMenu.add("Zoom Out", "minus.magnifyingglass", #selector(Canvas.zoomOut(_:)), key: "-")
        let viewItem = NSMenuItem()
        viewItem.submenu = viewMenu
        main.addItem(viewItem)

        NSApp.mainMenu = main
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        if menu === recentMenu {
            rebuildRecent()
            return
        }
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }

    private func rebuildRecent() {
        recentMenu.removeAllItems()
        let records = History.recent(12)
        guard !records.isEmpty else {
            let empty = recentMenu.addItem(withTitle: tr("No captures yet"), action: nil, keyEquivalent: "")
            empty.isEnabled = false
            return
        }
        let formatter = DateFormatter()
        formatter.doesRelativeDateFormatting = true
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        formatter.locale = Localization.locale
        for record in records {
            var title = formatter.string(from: record.date)
            if let size = History.size(of: record) {
                title += "  ·  \(Int(size.width)) × \(Int(size.height))"
            }
            let item = NSMenuItem(title: title, action: #selector(openRecent(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = record.folder
            if let thumb = History.thumbnail(record), thumb.size.width > 0, thumb.size.height > 0 {
                let fit = min(80 / thumb.size.width, 40 / thumb.size.height)
                thumb.size = NSSize(width: (thumb.size.width * fit).rounded(), height: (thumb.size.height * fit).rounded())
                item.image = thumb
                if #available(macOS 27.0, *) {
                    item.preferredImageVisibility = .visible
                }
            }
            recentMenu.addItem(item)
        }
        recentMenu.addItem(.separator())
        recentMenu.add("Clear History", "trash", #selector(clearHistory), target: self)
    }

    @objc private func openRecent(_ sender: NSMenuItem) {
        guard let folder = sender.representedObject as? URL else { return }
        let record = History.Record(folder: folder)
        guard let loaded = History.load(record) else {
            Toast.show("This capture is gone", symbol: "exclamationmark.triangle")
            return
        }
        Editor(image: loaded.image, record: record, state: loaded.state).show()
    }

    @objc private func clearHistory() {
        History.clear()
        Toast.show("History cleared", symbol: "trash")
    }

    // MARK: Captures

    private func capture(_ how: (@escaping (NSImage?) -> Void) -> Void, then: @escaping (NSImage) -> Void) {
        guard !capturing else { return }
        capturing = true
        how { [weak self] image in
            self?.capturing = false
            if let image { then(image) }
        }
    }

    @objc private func captureArea() {
        capture(Capture.area, then: Captured.deliver)
    }

    @objc private func captureWindow() {
        capture(Capture.window, then: Captured.deliver)
    }

    @objc private func captureScreen() {
        capture(Capture.screen, then: Captured.deliver)
    }

    @objc private func captureScrolling() {
        ScrollSession.toggle(horizontal: false)
    }

    @objc private func recordScreen() {
        Recorder.toggle(area: false)
    }

    @objc private func recordArea() {
        Recorder.toggle(area: true)
    }

    @objc private func stopRecording() {
        Recorder.current?.stopOrCancel()
    }

    /// A red dot in the menu bar while recording, and Stop at the top of the menu.
    private func recordingChanged() {
        if Recorder.isRecording {
            let dot = NSImage(systemSymbolName: "record.circle.fill", accessibilityDescription: tr("Recording"))?
                .withSymbolConfiguration(.init(pointSize: 15, weight: .medium).applying(.init(paletteColors: [.white, .systemRed])))
            dot?.isTemplate = false
            statusItem?.button?.image = dot
        } else {
            statusItem?.button?.image = Icons.menuBar
        }
        buildStatusMenu()
    }

    @objc private func captureScrollingSideways() {
        ScrollSession.toggle(horizontal: true)
    }

    /// Pick the area first, then there is time to open a menu or hover over something before the shot.
    @objc private func captureTimed(_ sender: NSMenuItem) {
        let seconds = max(1, sender.tag)
        let previous = NSWorkspace.shared.frontmostApplication
        Selection.pick(hint: tr("Drag over the area: it is captured %d seconds later  ·  Esc cancels", seconds), { [weak self] rect, _ in
            previous?.activate()
            self?.countdown(seconds) {
                Capture.rect(rect) { image in
                    if let image { Captured.deliver(image) }
                }
            }
        }, cancelled: {
            previous?.activate()
        })
    }

    private func countdown(_ left: Int, then: @escaping () -> Void) {
        guard left > 0 else {
            Toast.hide()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: then)
            return
        }
        Toast.show("\(left)", symbol: "timer")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            self?.countdown(left - 1, then: then)
        }
    }

    @objc private func captureCode() {
        capture(Capture.area) { Codes.copy(from: $0) }
    }

    @objc private func captureText() {
        capture(Capture.area) { OCR.copyText(from: $0) }
    }

    @objc private func capturePin() {
        capture(Capture.area) { image in
            History.add(image)
            Pin.show(image)
        }
    }

    @objc private func openFolder() {
        try? FileManager.default.createDirectory(at: Storage.folder, withIntermediateDirectories: true)
        NSWorkspace.shared.open(Storage.folder)
    }

    @objc private func toggleLogin() {
        let service = SMAppService.mainApp
        do {
            if service.status == .enabled {
                try service.unregister()
            } else {
                try service.register()
            }
        } catch {
            Toast.show("Could not change Launch at Login", symbol: "exclamationmark.triangle")
        }
    }
}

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
