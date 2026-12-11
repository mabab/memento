import AppKit
import CryptoKit
import Network
import os

/// Signing in to a cloud service in the browser, with PKCE: the browser comes back to a one-off listener on
/// this Mac's loopback interface, which takes the code and closes.
enum OAuth {
    static let port: UInt16 = 53135
    static let path = "/memento"

    struct Grant {
        let code: String
        let verifier: String
        let redirect: String
    }

    struct Failure: LocalizedError {
        let errorDescription: String?
    }

    private static var receiver: LoopbackReceiver?

    /// Opens the sign-in page and waits for the browser to come back with a code.
    /// `authorize` builds the page's address from the redirect, the PKCE challenge and the state.
    static func signIn(
        redirectHost: String,
        authorize: (_ redirect: String, _ challenge: String, _ state: String) -> URL?
    ) async throws -> Grant {
        let verifier = randomString(64)
        let challenge = Data(SHA256.hash(data: Data(verifier.utf8))).base64URL
        let state = randomString(32)
        let redirect = "http://\(redirectHost):\(port)\(path)"
        guard let url = authorize(redirect, challenge, state) else {
            throw Failure(errorDescription: tr("Could not open the sign-in page"))
        }
        receiver?.stop()
        let listener = LoopbackReceiver(port: port, path: path, state: state)
        receiver = listener
        defer { if receiver === listener { receiver = nil } }
        let code = try await listener.waitForCode {
            NSWorkspace.shared.open(url)
        }
        return Grant(code: code, verifier: verifier, redirect: redirect)
    }

    /// Stops waiting for the browser; signIn then throws CancellationError.
    static func cancel() {
        receiver?.stop()
    }

    private static func randomString(_ length: Int) -> String {
        let characters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        var generator = SystemRandomNumberGenerator()
        return String((0..<length).map { _ in characters.randomElement(using: &generator)! })
    }

    /// A form POST to a token endpoint; the JSON answer.
    static func token(_ endpoint: String, _ fields: [String: String]) async throws -> [String: Any] {
        guard let url = URL(string: endpoint) else { throw Failure(errorDescription: endpoint) }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data(Web.form(fields).utf8)
        return try await Web.json(request)
    }
}

/// Accepts one browser request on the loopback interface, checks its path and state, and answers with a page
/// that says to go back to Memento. Gives up after five minutes.
final class LoopbackReceiver: @unchecked Sendable {
    private let port: UInt16
    private let path: String
    private let state: String
    private let queue = DispatchQueue(label: "memento.oauth")
    private var listener: NWListener?
    private var continuation: CheckedContinuation<String, Error>?

    init(port: UInt16, path: String, state: String) {
        self.port = port
        self.path = path
        self.state = state
    }

    func waitForCode(then open: @escaping () -> Void) async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            queue.async { [self] in
                self.continuation = continuation
                do {
                    let parameters = NWParameters.tcp
                    parameters.requiredInterfaceType = .loopback
                    parameters.allowLocalEndpointReuse = true
                    let listener = try NWListener(using: parameters, on: NWEndpoint.Port(rawValue: self.port)!)
                    self.listener = listener
                    listener.newConnectionHandler = { [weak self] connection in
                        self?.serve(connection)
                    }
                    listener.stateUpdateHandler = { [weak self] state in
                        switch state {
                        case .ready:
                            DispatchQueue.main.async(execute: open)
                        case .failed:
                            self?.finish(.failure(OAuth.Failure(errorDescription: tr("Port %d is busy; close the app that uses it and try again", Int(self?.port ?? 0)))))
                        default:
                            break
                        }
                    }
                    listener.start(queue: self.queue)
                    self.queue.asyncAfter(deadline: .now() + 300) { [weak self] in
                        self?.finish(.failure(OAuth.Failure(errorDescription: tr("Signing in took too long"))))
                    }
                } catch {
                    self.finish(.failure(error))
                }
            }
        }
    }

    func stop() {
        queue.async {
            self.finish(.failure(CancellationError()))
        }
    }

    private func serve(_ connection: NWConnection) {
        connection.start(queue: queue)
        connection.receive(minimumIncompleteLength: 1, maximumLength: 16 * 1024) { [weak self] data, _, _, _ in
            guard let self else { return }
            let request = data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
            let target = request.split(separator: " ", maxSplits: 2).dropFirst().first.map(String.init) ?? ""
            let components = URLComponents(string: "http://localhost" + target)
            let items = components?.queryItems ?? []
            func value(_ name: String) -> String? { items.first { $0.name == name }?.value }

            // Browsers also ask for /favicon.ico; only the redirect counts.
            guard components?.path == self.path else {
                self.respond(connection, status: "404 Not Found", text: "")
                return
            }
            if let code = value("code"), value("state") == self.state {
                self.respond(connection, status: "200 OK", text: tr("Memento is connected. You can close this tab."))
                self.finish(.success(code))
            } else {
                let reason = value("error_description") ?? value("error") ?? tr("The answer did not match the sign-in request")
                self.respond(connection, status: "400 Bad Request", text: reason)
                self.finish(.failure(OAuth.Failure(errorDescription: reason)))
            }
        }
    }

    private func respond(_ connection: NWConnection, status: String, text: String) {
        let escaped = text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
        let body = "<!doctype html><meta charset=utf-8><title>Memento</title><body style=\"font: 17px -apple-system; margin: 80px; text-align: center\">\(escaped)</body>"
        let head = "HTTP/1.1 \(status)\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: \(Data(body.utf8).count)\r\nConnection: close\r\n\r\n"
        connection.send(content: Data((head + body).utf8), completion: .contentProcessed { _ in
            connection.cancel()
        })
    }

    private func finish(_ result: Result<String, Error>) {
        guard let continuation else { return }
        self.continuation = nil
        // Give the answer page a moment to go out before the listener closes.
        queue.asyncAfter(deadline: .now() + 1) { [listener] in
            listener?.cancel()
        }
        continuation.resume(with: result)
    }
}

/// Small helpers for JSON over HTTPS.
enum Web {
    private static let log = Logger(subsystem: "local.memento.screenshot", category: "cloud")

    static func json(_ request: URLRequest) async throws -> [String: Any] {
        let (data, response) = try await URLSession.shared.data(for: request)
        return try check(data, response)
    }

    static func upload(_ request: URLRequest, file: URL) async throws -> [String: Any] {
        let (data, response) = try await URLSession.shared.upload(for: request, fromFile: file)
        return try check(data, response)
    }

    static func upload(_ request: URLRequest, data body: Data) async throws -> [String: Any] {
        let (data, response) = try await URLSession.shared.upload(for: request, from: body)
        return try check(data, response)
    }

    /// The JSON body of a successful answer; for an error, the service's own message.
    static func check(_ data: Data, _ response: URLResponse) throws -> [String: Any] {
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        guard (200..<300).contains(status) else {
            let text = String(data: data, encoding: .utf8) ?? ""
            let endpoint = response.url.map { ($0.host ?? "") + $0.path } ?? ""
            log.error("\(endpoint, privacy: .public) answered \(status): \(text.prefix(1000), privacy: .public)")
            throw ServiceError(status: status, body: object, text: text)
        }
        return object
    }

    /// JSON for an HTTP header, which must be plain ASCII: other characters are written as \u escapes,
    /// in UTF-16 as JSON wants, so characters beyond the first plane become surrogate pairs.
    static func asciiJSON(_ object: Any) -> String {
        let data = (try? JSONSerialization.data(withJSONObject: object, options: [.withoutEscapingSlashes])) ?? Data()
        let text = String(data: data, encoding: .utf8) ?? "{}"
        return text.utf16.map { $0 < 0x80 ? String(UnicodeScalar(UInt8($0))) : String(format: "\\u%04x", $0) }.joined()
    }

    /// A form body, every value escaped except letters, digits and -._~
    static func form(_ fields: [String: String]) -> String {
        var allowed = CharacterSet.alphanumerics.intersection(CharacterSet(charactersIn: "\u{0}"..."\u{7F}"))
        allowed.insert(charactersIn: "-._~")
        func escape(_ text: String) -> String {
            text.addingPercentEncoding(withAllowedCharacters: allowed) ?? ""
        }
        return fields.map { "\(escape($0.key))=\(escape($0.value))" }.sorted().joined(separator: "&")
    }
}

struct ServiceError: LocalizedError {
    let status: Int
    let body: [String: Any]
    let text: String

    var errorDescription: String? {
        if let summary = body["error_summary"] as? String { return summary }
        if let error = body["error"] as? [String: Any], let message = error["message"] as? String { return message }
        if let description = body["error_description"] as? String { return description }
        if let error = body["error"] as? String { return error }
        let plain = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return plain.isEmpty ? "HTTP \(status)" : "HTTP \(status): \(plain)"
    }
}

extension Data {
    var base64URL: String {
        base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
    }
}
