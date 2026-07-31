import CryptoKit
import Foundation
import Network

struct LastFMError: LocalizedError {
    let code: Int?
    let message: String
    var errorDescription: String? {
        message
    }
}

/// Docs: https://www.last.fm/api/scrobbling
final class LastFMClient {
    private let apiKey: String
    private let apiSecret: String
    private let baseURL: URL
    private let userAgent: String
    private let session: URLSession

    init(
        apiKey: String,
        apiSecret: String,
        userAgent: String = "ScrobbleKit/1.0",
        useAlternateHost: Bool = false
    ) {
        self.apiKey = apiKey
        self.apiSecret = apiSecret
        self.userAgent = userAgent

        // Primary endpoint
        let primaryEndpoint = "ws.audioscrobbler.com"
        // Alternate endpoint that points to the same API
        let alternateEndpoint = "post.audioscrobbler.com"

        let endpointToUse = useAlternateHost ? alternateEndpoint : primaryEndpoint
        var components = URLComponents()
        components.scheme = "https"
        components.host = endpointToUse
        components.path = "/2.0/"
        baseURL = components.url!

        // Allow cellular / Wi-Fi
        // Use system resolver with reasonable timeouts
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 15
        config.timeoutIntervalForResource = 30
        config.waitsForConnectivity = true
        session = URLSession(configuration: config)
    }

    // MARK: - Request signing

    private func signature(for params: [String: String]) -> String {
        let signable = params.filter { $0.key != "format" && $0.key != "callback" }
        let base = signable.keys.sorted().reduce(into: "") { partial, key in
            partial += key + signable[key]!
        } + apiSecret
        let digest = Insecure.MD5.hash(data: Data(base.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    // MARK: - Auth flow

    func getToken() async throws -> String {
        var params = [
            "method": "auth.getToken",
            "api_key": apiKey,
            "format": "json",
        ]
        params["api_sig"] = signature(for: params)

        var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false)!
        components.queryItems = params.map { URLQueryItem(name: $0.key, value: $0.value) }

        var request = URLRequest(url: components.url!)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")

        let (data, _) = try await session.data(for: request)
        let json = try Self.parseLastFMResponse(data: data)

        guard let token = json["token"] as? String else {
            throw LastFMError(code: nil, message: "Last.fm did not return a token.")
        }
        return token
    }

    func authURL(for token: String? = nil, callbackURL: URL? = nil) -> URL {
        var components = URLComponents(string: "https://www.last.fm/api/auth/")!
        components.queryItems = [URLQueryItem(name: "api_key", value: apiKey)]
        if let token {
            components.queryItems?.append(URLQueryItem(name: "token", value: token))
        }
        if let callbackURL {
            components.queryItems?.append(URLQueryItem(name: "cb", value: callbackURL.absoluteString))
        }
        return components.url!
    }

    func getSession(token: String) async throws -> (sessionKey: String, username: String) {
        var params = [
            "method": "auth.getSession",
            "api_key": apiKey,
            "token": token,
            "format": "json",
        ]
        let response = try await get(params: &params, signed: true)
        guard let session = response["session"] as? [String: Any],
              let key = session["key"] as? String,
              let name = session["name"] as? String
        else {
            throw LastFMError(code: nil, message: "Last.fm did not return a session.")
        }
        return (key, name)
    }

    // MARK: - Scrobbling

    func updateNowPlaying(
        artist: String,
        track: String,
        album: String?,
        durationSeconds: Int?,
        sessionKey: String
    ) async throws {
        var params: [String: String] = [
            "method": "track.updateNowPlaying",
            "api_key": apiKey,
            "sk": sessionKey,
            "artist": artist,
            "track": track,
            "format": "json",
        ]
        if let album, !album.isEmpty {
            params["album"] = album
        }
        if let durationSeconds {
            params["duration"] = String(durationSeconds)
        }

        _ = try await post(params: &params)
    }

    func scrobble(
        artist: String,
        track: String,
        album: String?,
        timestamp: Int,
        durationSeconds: Int?,
        sessionKey: String
    ) async throws {
        var params: [String: String] = [
            "method": "track.scrobble",
            "api_key": apiKey,
            "sk": sessionKey,
            "artist": artist,
            "track": track,
            "timestamp": String(timestamp),
            "format": "json",
        ]
        if let album, !album.isEmpty {
            params["album"] = album
        }
        if let durationSeconds {
            params["duration"] = String(durationSeconds)
        }

        _ = try await post(params: &params)
    }

    // MARK: - Networking

    private func get(params: inout [String: String], signed: Bool) async throws -> [String: Any] {
        if signed {
            params["api_sig"] = signature(for: params)
        }

        var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false)!
        components.queryItems = params.map { URLQueryItem(name: $0.key, value: $0.value) }

        var request = URLRequest(url: components.url!)
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")

        let (data, _) = try await session.data(for: request)
        return try Self.parseLastFMResponse(data: data)
    }

    private func post(params: inout [String: String]) async throws -> [String: Any] {
        params["api_sig"] = signature(for: params)

        var request = URLRequest(url: baseURL)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")

        let body = params
            .map { "\($0.key)=\($0.value.addingPercentEncoding(withAllowedCharacters: .urlFormValueAllowed) ?? "")" }
            .joined(separator: "&")
        request.httpBody = Data(body.utf8)

        let (data, _) = try await session.data(for: request)
        return try Self.parseLastFMResponse(data: data)
    }

    private static func parseLastFMResponse(data: Data) throws -> [String: Any] {
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]

        if let error = json["error"] as? Int {
            let message = json["message"] as? String ?? "Unknown Last.fm error"
            throw LastFMError(code: error, message: "Last.fm error \(error): \(message)")
        }

        return json
    }
}

private extension CharacterSet {
    static let urlFormValueAllowed: CharacterSet = {
        var set = CharacterSet.alphanumerics
        set.insert(charactersIn: "-._~")
        return set
    }()
}
