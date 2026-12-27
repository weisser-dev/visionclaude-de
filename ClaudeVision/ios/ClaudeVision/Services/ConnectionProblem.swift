import Foundation

/// Why the app cannot reach the channel server, in words the user can act on.
enum ConnectionProblem: Error, Equatable {
    case tokenMissing
    case tokenRejected
    case wrongServer(host: String)
    case serverDown(code: Int)
    case hostNotFound(host: String)
    case refused(host: String, port: Int)
    case timeout(host: String)
    case offline
    case insecure(host: String)
    case other(String)

    init(statusCode: Int, config: ClaudeConfig) {
        switch statusCode {
        case 401, 403: self = config.channelToken.isEmpty ? .tokenMissing : .tokenRejected
        case 500...599: self = .serverDown(code: statusCode)
        default: self = .wrongServer(host: config.gatewayHost)
        }
    }

    init(error: Error, config: ClaudeConfig) {
        if let problem = error as? ConnectionProblem { self = problem; return }
        guard let urlError = error as? URLError else {
            self = error is DecodingError ? .wrongServer(host: config.gatewayHost) : .other(error.localizedDescription)
            return
        }
        switch urlError.code {
        case .cannotFindHost, .dnsLookupFailed: self = .hostNotFound(host: config.gatewayHost)
        case .cannotConnectToHost: self = .refused(host: config.gatewayHost, port: config.gatewayPort)
        case .timedOut: self = .timeout(host: config.gatewayHost)
        case .notConnectedToInternet, .dataNotAllowed: self = .offline
        case .secureConnectionFailed, .serverCertificateUntrusted, .serverCertificateHasBadDate,
             .serverCertificateNotYetValid, .serverCertificateHasUnknownRoot, .appTransportSecurityRequiresSecureConnection:
            self = .insecure(host: config.gatewayHost)
        case .badServerResponse: self = .wrongServer(host: config.gatewayHost)
        default: self = .other(urlError.localizedDescription)
        }
    }

    /// Trying again cannot help until the user changes a setting.
    var needsNewSettings: Bool {
        switch self {
        case .tokenMissing, .tokenRejected, .wrongServer, .insecure: return true
        default: return false
        }
    }

    var message: String {
        switch self {
        case .tokenMissing:
            return String(localized: "The channel token is missing. Enter it in Settings.")
        case .tokenRejected:
            return String(localized: "The server rejected the channel token. Check it in Settings.")
        case .wrongServer(let host):
            return String(localized: "\(host) answers, but it is not a VisionClaude server. Check host and port.")
        case .serverDown(let code):
            return String(localized: "The VisionClaude server is not running (error \(code)).")
        case .hostNotFound(let host):
            return String(localized: "\(host) was not found. Check the host name and your Wi-Fi or VPN.")
        case .refused(let host, let port):
            return String(localized: "\(host) refuses connections on port \(String(port)). Is the server running?")
        case .timeout(let host):
            return String(localized: "\(host) does not answer. Are you in your home network or VPN?")
        case .offline:
            return String(localized: "Your iPhone is offline.")
        case .insecure(let host):
            return String(localized: "No secure connection to \(host). Port 443 needs a valid certificate.")
        case .other(let text):
            return String(localized: "Connection failed: \(text)")
        }
    }
}
