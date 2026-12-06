import Foundation

struct RoomConfig: Codable, Equatable, Sendable {
    var roomCode: String
    var displayName: String
    var serverURL: String
    var backgroundKeeperEnabled: Bool

    static let defaultServerURL = "https://ntfy.sh"

    static var empty: RoomConfig {
        RoomConfig(
            roomCode: "",
            displayName: "Sayang",
            serverURL: defaultServerURL,
            backgroundKeeperEnabled: true
        )
    }

    var sanitizedCode: String {
        Self.normalizeCode(roomCode)
    }

    var isValid: Bool {
        sanitizedCode.count >= 6 && sanitizedServerURL != nil
    }

    var pokeTopic: String {
        "colekapp-\(sanitizedCode)-poke"
    }

    var statusTopic: String {
        "colekapp-\(sanitizedCode)-status"
    }

    var sanitizedServerURL: URL? {
        let trimmed = serverURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return URL(string: Self.defaultServerURL) }
        let normalized = trimmed.hasSuffix("/") ? String(trimmed.dropLast()) : trimmed
        guard let url = URL(string: normalized),
              let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http",
              url.host != nil else {
            return nil
        }
        return url
    }

    var pokeWebSocketURL: URL? {
        guard let base = sanitizedServerURL else { return nil }
        var components = URLComponents(url: base, resolvingAgainstBaseURL: false)
        components?.scheme = (base.scheme?.lowercased() == "http") ? "ws" : "wss"
        components?.path = "/\(pokeTopic)/ws"
        components?.queryItems = [URLQueryItem(name: "since", value: "10m")]
        return components?.url
    }

    func publishURL(for topic: String) -> URL? {
        sanitizedServerURL?.appendingPathComponent(topic)
    }

    static func normalizeCode(_ raw: String) -> String {
        let lower = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let scalars = lower.unicodeScalars.filter { allowed.contains($0) }
        return String(String.UnicodeScalarView(scalars))
    }

    static func generateRandomCode(length: Int = 10) -> String {
        let chars = Array("abcdefghjkmnpqrstuvwxyz23456789")
        let token = (0..<length).compactMap { _ in chars.randomElement() }
        return "colek-\(String(token))"
    }
}
