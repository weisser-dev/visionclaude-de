import Foundation

struct ClaudeConfig: Codable {
    var gatewayHost: String = "your.local.server"
    var gatewayPort: Int = 18790
    var videoFrameInterval: TimeInterval = 1.0
    var videoJPEGQuality: Double = 0.85
    var speechPauseThreshold: TimeInterval = 1.5
    var elevenLabsAPIKey: String = ""
    var elevenLabsVoiceId: String = "21m00Tcm4TlvDq8ikWAM" // Rachel (default)
    var channelToken: String = ""
    /// Conversation language (BCP-47, e.g. "de-DE"). Optional so configs saved by older
    /// versions still decode; nil means "follow the device language".
    var language: String?

    static let supportedLanguages: [(code: String, name: String)] = [
        ("de-DE", "Deutsch"),
        ("en-US", "English"),
    ]

    /// The language actually used for speech recognition, TTS and Claude's replies.
    var languageCode: String {
        if let language, Self.supportedLanguages.contains(where: { $0.code == language }) {
            return language
        }
        let preferred = Locale.preferredLanguages.first ?? "en"
        return preferred.hasPrefix("de") ? "de-DE" : "en-US"
    }

    /// Port 443 means the server sits behind a TLS reverse proxy (e.g. Caddy): use https/wss.
    var useTLS: Bool { gatewayPort == 443 }

    var baseURL: URL {
        var comps = URLComponents()
        comps.scheme = useTLS ? "https" : "http"
        comps.host = gatewayHost
        if !useTLS { comps.port = gatewayPort }
        return comps.url!
    }

    var wsURL: URL {
        var comps = URLComponents()
        comps.scheme = useTLS ? "wss" : "ws"
        comps.host = gatewayHost
        if !useTLS { comps.port = gatewayPort }
        comps.path = "/ws"
        if !channelToken.isEmpty {
            comps.queryItems = [URLQueryItem(name: "token", value: channelToken)]
        }
        return comps.url!
    }

    var chatURL: URL { baseURL.appendingPathComponent("chat") }
    var healthURL: URL { baseURL.appendingPathComponent("health") }
    var toolsURL: URL { baseURL.appendingPathComponent("tools") }

    // MARK: - Persistence

    private static let storageKey = "ClaudeConfig"

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }

    static func load() -> ClaudeConfig {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              var config = try? JSONDecoder().decode(ClaudeConfig.self, from: data) else {
            return ClaudeConfig()
        }
        // The original app shipped with its author's machine as default host
        if config.gatewayHost == "MR-DULA-SOLUTIONS.local" { config.gatewayHost = ClaudeConfig().gatewayHost }
        return config
    }
}
