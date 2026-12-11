import Foundation

/// Uploads into the app's own folder in the user's Dropbox (Apps/<app name>) and makes a link anyone can open.
/// Each user registers their own Dropbox app and pastes its App key; PKCE needs no app secret.
final class Dropbox: CloudService {
    static let shared = Dropbox()

    let provider = CloudProvider.dropbox
    private var accessToken: (value: String, expires: Date)?
    /// Uploads above this size go in parts; Dropbox takes at most 150 MB in one request.
    private let chunk = 64 * 1024 * 1024

    var appKey: String? {
        get { Keychain.get("dropbox.appKey") }
        set { Keychain.set(newValue?.trimmingCharacters(in: .whitespacesAndNewlines), for: "dropbox.appKey") }
    }

    var isConnected: Bool {
        Keychain.get("dropbox.refreshToken") != nil
    }

    func connect() async throws {
        guard let appKey, !appKey.isEmpty else { throw OAuth.Failure(errorDescription: tr("Paste the App key first")) }
        let grant = try await OAuth.signIn(redirectHost: "localhost") { redirect, challenge, state in
            var page = URLComponents(string: "https://www.dropbox.com/oauth2/authorize")
            page?.queryItems = [
                URLQueryItem(name: "client_id", value: appKey),
                URLQueryItem(name: "response_type", value: "code"),
                URLQueryItem(name: "redirect_uri", value: redirect),
                URLQueryItem(name: "code_challenge", value: challenge),
                URLQueryItem(name: "code_challenge_method", value: "S256"),
                URLQueryItem(name: "token_access_type", value: "offline"),
                URLQueryItem(name: "state", value: state),
            ]
            return page?.url
        }
        let answer = try await OAuth.token("https://api.dropboxapi.com/oauth2/token", [
            "code": grant.code,
            "grant_type": "authorization_code",
            "code_verifier": grant.verifier,
            "client_id": appKey,
            "redirect_uri": grant.redirect,
        ])
        guard let refresh = answer["refresh_token"] as? String else {
            throw OAuth.Failure(errorDescription: tr("Dropbox did not allow offline access"))
        }
        Keychain.set(refresh, for: "dropbox.refreshToken")
        remember(answer)
    }

    func disconnect() {
        Keychain.set(nil, for: "dropbox.refreshToken")
        accessToken = nil
    }

    func upload(_ file: URL, organizationOnly: Bool) async throws -> CloudUpload {
        let token = try await currentToken()
        let size = (try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        let path = "/" + file.lastPathComponent
        let metadata = size > chunk
            ? try await uploadInParts(file, to: path, size: size, token: token)
            : try await uploadWhole(file, to: path, token: token)
        let stored = metadata["path_lower"] as? String ?? path
        let link = try await sharedLink(stored, teamOnly: organizationOnly, token: token)
        return CloudUpload(link: link, id: metadata["id"] as? String ?? stored)
    }

    func delete(_ id: String) async throws {
        let token = try await currentToken()
        _ = try await rpc("files/delete_v2", ["path": id], token: token)
    }

    private func uploadWhole(_ file: URL, to path: String, token: String) async throws -> [String: Any] {
        var request = content("files/upload", token: token)
        request.setValue(Web.asciiJSON(["path": path, "mode": "add", "autorename": true]), forHTTPHeaderField: "Dropbox-API-Arg")
        return try await Web.upload(request, file: file)
    }

    private func uploadInParts(_ file: URL, to path: String, size: Int, token: String) async throws -> [String: Any] {
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        var request = content("files/upload_session/start", token: token)
        request.setValue(Web.asciiJSON(["close": false]), forHTTPHeaderField: "Dropbox-API-Arg")
        let first = try handle.read(upToCount: chunk) ?? Data()
        let started = try await Web.upload(request, data: first)
        guard let session = started["session_id"] as? String else { throw OAuth.Failure(errorDescription: tr("Dropbox did not start the upload")) }
        var offset = first.count
        while offset < size {
            let part = try handle.read(upToCount: chunk) ?? Data()
            if part.isEmpty { break }
            if offset + part.count >= size {
                var finish = content("files/upload_session/finish", token: token)
                finish.setValue(Web.asciiJSON([
                    "cursor": ["session_id": session, "offset": offset],
                    "commit": ["path": path, "mode": "add", "autorename": true],
                ]), forHTTPHeaderField: "Dropbox-API-Arg")
                return try await Web.upload(finish, data: part)
            }
            var append = content("files/upload_session/append_v2", token: token)
            append.setValue(Web.asciiJSON(["cursor": ["session_id": session, "offset": offset], "close": false]), forHTTPHeaderField: "Dropbox-API-Arg")
            _ = try await Web.upload(append, data: part)
            offset += part.count
        }
        var finish = content("files/upload_session/finish", token: token)
        finish.setValue(Web.asciiJSON([
            "cursor": ["session_id": session, "offset": offset],
            "commit": ["path": path, "mode": "add", "autorename": true],
        ]), forHTTPHeaderField: "Dropbox-API-Arg")
        return try await Web.upload(finish, data: Data())
    }

    /// A new link, or the one the file already has. A team-only link needs a Dropbox team plan and a sign-in.
    private func sharedLink(_ path: String, teamOnly: Bool, token: String) async throws -> URL {
        var request: [String: Any] = ["path": path]
        if teamOnly {
            request["settings"] = ["audience": [".tag": "team"], "access": [".tag": "viewer"]]
        }
        do {
            let answer = try await rpc("sharing/create_shared_link_with_settings", request, token: token)
            if let url = (answer["url"] as? String).flatMap(URL.init) { return url }
        } catch let error as ServiceError where error.text.contains("shared_link_already_exists") {
            let answer = try await rpc("sharing/list_shared_links", ["path": path, "direct_only": true], token: token)
            if !teamOnly, let links = answer["links"] as? [[String: Any]], let url = (links.first?["url"] as? String).flatMap(URL.init) {
                return url
            }
        } catch let error as ServiceError where teamOnly && error.text.contains("settings_error") {
            throw OAuth.Failure(errorDescription: tr("Dropbox makes links for the team only on team plans"))
        }
        throw OAuth.Failure(errorDescription: tr("Dropbox did not make a link"))
    }

    private func content(_ endpoint: String, token: String) -> URLRequest {
        var request = URLRequest(url: URL(string: "https://content.dropboxapi.com/2/" + endpoint)!)
        request.httpMethod = "POST"
        request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        request.setValue("application/octet-stream", forHTTPHeaderField: "Content-Type")
        return request
    }

    private func rpc(_ endpoint: String, _ body: [String: Any], token: String) async throws -> [String: Any] {
        var request = URLRequest(url: URL(string: "https://api.dropboxapi.com/2/" + endpoint)!)
        request.httpMethod = "POST"
        request.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        return try await Web.json(request)
    }

    /// A short-lived access token, renewed from the stored refresh token a minute before it runs out.
    private func currentToken() async throws -> String {
        if let accessToken, accessToken.expires > Date().addingTimeInterval(60) {
            return accessToken.value
        }
        guard let appKey, let refresh = Keychain.get("dropbox.refreshToken") else {
            throw CloudLinks.NotConnected()
        }
        let answer = try await OAuth.token("https://api.dropboxapi.com/oauth2/token", [
            "grant_type": "refresh_token",
            "refresh_token": refresh,
            "client_id": appKey,
        ])
        guard let value = remember(answer) else { throw OAuth.Failure(errorDescription: tr("Dropbox did not renew the sign-in")) }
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
