import AppKit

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
        "Record Window": "Записати вікно",
        "Click the window to record  ·  Esc cancels": "Клацніть вікно для запису  ·  Esc скасовує",
        "The window is no longer open": "Вікно вже закрите",
        "Camera": "Камера",
        "Microphone": "Мікрофон",
        "System sound": "Звук системи",
        "Start Recording": "Почати запис",
        "None found": "Не знайдено",
        "Camera, microphone and background": "Камера, мікрофон і фон",
        "As it is": "Як є",
        "Blur": "Розмиття",
        "Replace": "Замінити",
        "Choose a Picture…": "Вибрати зображення…",
        "A picture to show behind you in the camera bubble": "Зображення, яке буде позаду вас у кружечку камери",
        "Violet": "Фіалковий",
        "Blue": "Блакитний",
        "Sunset": "Захід сонця",
        "Green": "Зелений",
        "Orange": "Помаранчевий",
        "Night": "Ніч",
        "Graphite": "Графіт",
        "Light": "Світлий",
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
