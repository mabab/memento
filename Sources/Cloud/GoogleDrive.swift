import Foundation
import UniformTypeIdentifiers

/// Uploads into a "Memento" folder in the user's Google Drive and makes a link anyone can open.
/// Each user creates their own Desktop OAuth client and pastes its ID and secret. The drive.file scope lets
/// Memento see only the files it made itself.
final class GoogleDrive: CloudService {
    static let shared = GoogleDrive()

    let provider = CloudProvider.googleDrive
    private var accessToken: (value: String, expires: Date)?
    private let folderName = "Memento"

    var clientID: String? {
        get { Keychain.get("google.clientID") }
        set { Keychain.set(newValue?.trimmingCharacters(in: .whitespacesAndNewlines), for: "google.clientID") }
    }

    var clientSecret: String? {
        get { Keychain.get("google.clientSecret") }
        set { Keychain.set(newValue?.trimmingCharacters(in: .whitespacesAndNewlines), for: "google.clientSecret") }
    }

    var isConnected: Bool {
        Keychain.get("google.refreshToken") != nil
    }

    func connect() async throws {
        guard let clientID, !clientID.isEmpty, let clientSecret, !clientSecret.isEmpty else {
            throw OAuth.Failure(errorDescription: tr("Paste the Client ID and the Client secret first"))
        }
        let grant = try await OAuth.signIn(redirectHost: "127.0.0.1") { redirect, challenge, state in
            var page = URLComponents(string: "https://accounts.google.com/o/oauth2/v2/auth")
            page?.queryItems = [
                URLQueryItem(name: "client_id", value: clientID),
                URLQueryItem(name: "response_type", value: "code"),
                URLQueryItem(name: "redirect_uri", value: redirect),
                URLQueryItem(name: "scope", value: "https://www.googleapis.com/auth/drive.file"),
                URLQueryItem(name: "code_challenge", value: challenge),
                URLQueryItem(name: "code_challenge_method", value: "S256"),
                URLQueryItem(name: "access_type", value: "offline"),
                URLQueryItem(name: "prompt", value: "consent"),
                URLQueryItem(name: "state", value: state),
            ]
            return page?.url
        }
        let answer = try await OAuth.token("https://oauth2.googleapis.com/token", [
            "code": grant.code,
            "grant_type": "authorization_code",
            "code_verifier": grant.verifier,
            "client_id": clientID,
            "client_secret": clientSecret,
            "redirect_uri": grant.redirect,
        ])
        guard let refresh = answer["refresh_token"] as? String else {
            throw OAuth.Failure(errorDescription: tr("Google did not allow offline access"))
        }
        Keychain.set(refresh, for: "google.refreshToken")
        remember(answer)
    }

    func disconnect() {
        Keychain.set(nil, for: "google.refreshToken")
        accessToken = nil
    }

    func upload(_ file: URL, organizationOnly: Bool) async throws -> CloudUpload {
        let token = try await currentToken()
        let audience: [String: Any] = organizationOnly
            ? ["role": "reader", "type": "domain", "domain": try await organization(token: token), "allowFileDiscovery": false]
            : ["role": "reader", "type": "anyone"]
        let folder = try await folderID(token: token)

        var start = request("https://www.googleapis.com/upload/drive/v3/files?uploadType=resumable&fields=id,webViewLink", token: token)
        start.httpMethod = "POST"
        start.setValue("application/json; charset=UTF-8", forHTTPHeaderField: "Content-Type")
        let type = UTType(filenameExtension: file.pathExtension)?.preferredMIMEType ?? "application/octet-stream"
        start.setValue(type, forHTTPHeaderField: "X-Upload-Content-Type")
        start.httpBody = try JSONSerialization.data(withJSONObject: ["name": file.lastPathComponent, "parents": [folder]])
        let (data, response) = try await URLSession.shared.data(for: start)
        _ = try Web.check(data, response)
        guard let session = (response as? HTTPURLResponse)?.value(forHTTPHeaderField: "Location").flatMap(URL.init) else {
            throw OAuth.Failure(errorDescription: tr("Google Drive did not start the upload"))
        }

        var put = URLRequest(url: session)
        put.httpMethod = "PUT"
        put.setValue(type, forHTTPHeaderField: "Content-Type")
        let uploaded = try await Web.upload(put, file: file)
        guard let id = uploaded["id"] as? String, Self.isFileID(id) else {
            throw OAuth.Failure(errorDescription: tr("Google Drive did not make a link"))
        }

        var share = request("https://www.googleapis.com/drive/v3/files/\(id)/permissions", token: token)
        share.httpMethod = "POST"
        share.setValue("application/json", forHTTPHeaderField: "Content-Type")
        share.httpBody = try JSONSerialization.data(withJSONObject: audience)
        _ = try await Web.json(share)

        let link = (uploaded["webViewLink"] as? String).flatMap(URL.init)
        return CloudUpload(link: link ?? URL(string: "https://drive.google.com/file/d/\(id)/view")!, id: id)
    }

    /// Deleted for good, not moved to the bin, so the link stops working at once.
    func delete(_ id: String) async throws {
        let token = try await currentToken()
        guard Self.isFileID(id) else { return }
        var request = request("https://www.googleapis.com/drive/v3/files/\(id)", token: token)
        request.httpMethod = "DELETE"
        _ = try await Web.json(request)
    }

    /// A Drive file ID goes into request paths, so it may hold only the characters Drive uses for them.
    private static func isFileID(_ id: String) -> Bool {
        !id.isEmpty && id.unicodeScalars.allSatisfy { CharacterSet.alphanumerics.contains($0) && $0.isASCII || $0 == "-" || $0 == "_" }
    }

    /// The Google Workspace domain of the signed-in account; a personal Gmail account has none.
    private func organization(token: String) async throws -> String {
        let about = try await Web.json(request("https://www.googleapis.com/drive/v3/about?fields=user(emailAddress)", token: token))
        let email = (about["user"] as? [String: Any])?["emailAddress"] as? String ?? ""
        let domain = email.split(separator: "@").last.map { String($0).lowercased() } ?? ""
        guard !domain.isEmpty, !["gmail.com", "googlemail.com"].contains(domain) else {
            throw OAuth.Failure(errorDescription: tr("Links for the organization only need a Google Workspace account"))
        }
        return domain
    }

    /// The Memento folder, made on first use. Looked up each time, so a folder the user deleted is made again.
    private func folderID(token: String) async throws -> String {
        var search = URLComponents(string: "https://www.googleapis.com/drive/v3/files")!
        search.queryItems = [
            URLQueryItem(name: "q", value: "name = '\(folderName)' and mimeType = 'application/vnd.google-apps.folder' and 'root' in parents and trashed = false"),
            URLQueryItem(name: "fields", value: "files(id)"),
            URLQueryItem(name: "spaces", value: "drive"),
        ]
        let found = try await Web.json(request(search.url!.absoluteString, token: token))
        if let files = found["files"] as? [[String: Any]], let id = files.first?["id"] as? String {
            return id
        }
        var create = request("https://www.googleapis.com/drive/v3/files?fields=id", token: token)
        create.httpMethod = "POST"
        create.setValue("application/json", forHTTPHeaderField: "Content-Type")
        create.httpBody = try JSONSerialization.data(withJSONObject: ["name": folderName, "mimeType": "application/vnd.google-apps.folder"])
        let made = try await Web.json(create)
        guard let id = made["id"] as? String else {
            throw OAuth.Failure(errorDescription: tr("Google Drive did not make the Memento folder"))
        }
        return id
    }

    private func request(_ address: String, token: String) -> URLRequest {
        var request = URLRequest(url: URL(string: address)!)
        request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        return request
    }

    private func currentToken() async throws -> String {
        if let accessToken, accessToken.expires > Date().addingTimeInterval(60) {
            return accessToken.value
        }
        guard let clientID, let clientSecret, let refresh = Keychain.get("google.refreshToken") else {
            throw CloudLinks.NotConnected()
        }
        let answer = try await OAuth.token("https://oauth2.googleapis.com/token", [
            "grant_type": "refresh_token",
            "refresh_token": refresh,
            "client_id": clientID,
            "client_secret": clientSecret,
        ])
        guard let value = remember(answer) else { throw OAuth.Failure(errorDescription: tr("Google did not renew the sign-in")) }
        return value
    }

    @discardableResult
    private func remember(_ answer: [String: Any]) -> String? {
        guard let value = answer["access_token"] as? String else { return nil }
        let seconds = answer["expires_in"] as? Double ?? 3600
        accessToken = (value, Date().addingTimeInterval(seconds))
        return value
    }
}
