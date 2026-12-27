import Foundation
import AVFoundation

/// Bridges the iOS app to either:
/// - Channel mode (WebSocket → Claude Code session, uses ALL your MCP tools + skills)
/// - Gateway mode (REST → standalone gateway server, uses Claude API)
///
/// Channel mode is the default and preferred mode.
class ClaudeBridge: NSObject, ObservableObject, URLSessionWebSocketDelegate {
    @Published var isConnected: Bool = false
    /// True from the first attempt until the connection stands or the app gives up.
    @Published var isConnecting: Bool = false
    @Published var mode: ConnectionMode = .channel

    enum ConnectionMode: String {
        case channel  // WebSocket → Claude Code session
        case gateway  // REST → gateway server (fallback)
    }

    // Callbacks
    var onReply: ((String, String?) -> Void)?    // (text, audioURL?)
    var onStatus: ((String) -> Void)?
    var onThinking: ((String) -> Void)?
    var onDisconnect: (() -> Void)?
    var onProblem: ((ConnectionProblem, _ willRetry: Bool) -> Void)?

    private var webSocket: URLSessionWebSocketTask?
    private var urlSession: URLSession?
    private var config: ClaudeConfig
    private var conversationId: String?
    private var reconnectAttempts = 0
    private let maxReconnectAttempts = 5
    private var isManualDisconnect = false
    private var pingTimer: Timer?
    private var reconnectWorkItem: DispatchWorkItem?

    init(config: ClaudeConfig) {
        self.config = config
        super.init()
    }

    func updateConfig(_ config: ClaudeConfig) {
        self.config = config
    }

    // MARK: - Channel Mode (WebSocket)

    func connectWebSocket() {
        isManualDisconnect = false
        reconnectAttempts = 0
        isConnecting = true
        openWebSocket()
    }

    /// Opens a socket, first closing any previous one so only one connection exists.
    private func openWebSocket() {
        reconnectWorkItem?.cancel()
        reconnectWorkItem = nil
        tearDownSocket()

        let wsURL = config.wsURL
        print("[Bridge] Connecting WebSocket to \(wsURL)")

        let session = URLSession(configuration: .default, delegate: self, delegateQueue: .main)
        self.urlSession = session
        var request = URLRequest(url: wsURL)
        if !config.channelToken.isEmpty {
            request.setValue("Bearer \(config.channelToken)", forHTTPHeaderField: "Authorization")
        }
        let task = session.webSocketTask(with: request)
        self.webSocket = task
        task.resume()
        receiveMessage()
    }

    func disconnect() {
        isManualDisconnect = true
        reconnectWorkItem?.cancel()
        reconnectWorkItem = nil
        tearDownSocket()
        isConnected = false
        isConnecting = false
        onDisconnect?()
    }

    private func tearDownSocket() {
        pingTimer?.invalidate()
        pingTimer = nil
        webSocket?.cancel(with: .goingAway, reason: nil)
        webSocket = nil
        // URLSession retains its delegate until invalidated; without this every
        // reconnect leaked a session whose socket stayed open on the server
        urlSession?.invalidateAndCancel()
        urlSession = nil
    }

    private func receiveMessage() {
        guard let task = webSocket else { return }
        task.receive { [weak self] result in
            guard let self else { return }
            // Ignore callbacks from sockets we've already replaced or closed
            guard task === self.webSocket else { return }
            switch result {
            case .success(let message):
                switch message {
                case .string(let text):
                    self.handleWebSocketMessage(text)
                case .data(let data):
                    if let text = String(data: data, encoding: .utf8) {
                        self.handleWebSocketMessage(text)
                    }
                @unknown default:
                    break
                }
                self.receiveMessage() // Keep listening
            case .failure(let error):
                print("[Bridge] WebSocket receive error: \(error)")
                DispatchQueue.main.async {
                    self.connectionLost(self.problem(for: task, error: error))
                }
            }
        }
    }

    private func handleWebSocketMessage(_ text: String) {
        guard let data = text.data(using: .utf8),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let type = json["type"] as? String else { return }

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            switch type {
            case "status":
                let status = json["status"] as? String ?? ""
                print("[Bridge] Status: \(status)")
                if status == "connected" {
                    self.isConnected = true
                    self.isConnecting = false
                    self.reconnectAttempts = 0
                    self.startPingTimer()
                }
                self.onStatus?(status)

            case "reply":
                let replyText = json["text"] as? String ?? ""
                let audioUrl = json["audio_url"] as? String
                let fullAudioUrl: String?
                if let audioPath = audioUrl {
                    fullAudioUrl = self.config.baseURL.absoluteString + audioPath
                } else {
                    fullAudioUrl = nil
                }
                print("[Bridge] Reply: \(replyText.prefix(80))...")
                self.onReply?(replyText, fullAudioUrl)

            case "thinking":
                let thinkText = json["text"] as? String ?? ""
                self.onThinking?(thinkText)

            default:
                break
            }
        }
    }

    // MARK: - Send Messages

    /// Send text + optional image via WebSocket (channel mode)
    func sendMessage(text: String, image: Data? = nil, source: String = "iphone") {
        guard mode == .channel else {
            // Fallback to REST
            Task { try? await chatREST(text: text, images: image.map { [$0] } ?? []) }
            return
        }

        var payload: [String: Any] = [
            "id": "ios-\(Date().timeIntervalSince1970)",
            "text": text,
            "source": source,
            "lang": config.languageCode,
        ]

        if let imageData = image {
            payload["image"] = imageData.base64EncodedString()
        }

        guard let jsonData = try? JSONSerialization.data(withJSONObject: payload),
              let jsonString = String(data: jsonData, encoding: .utf8) else { return }

        webSocket?.send(.string(jsonString)) { error in
            if let error {
                print("[Bridge] WebSocket send error: \(error)")
            }
        }

        print("[Bridge] Sent: \"\(text.prefix(60))\" source=\(source) image=\(image != nil)")
    }

    /// Upload image via HTTP multipart (for large images, avoids base64 bloat over WS)
    func uploadImage(text: String, image: Data, source: String = "iphone") async throws {
        let url = config.baseURL.appendingPathComponent("upload")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        if !config.channelToken.isEmpty {
            request.setValue("Bearer \(config.channelToken)", forHTTPHeaderField: "Authorization")
        }

        let boundary = "VisionClaude-\(UUID().uuidString)"
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")

        var body = Data()
        let fields: [(String, String)] = [
            ("id", "ios-\(Date().timeIntervalSince1970)"),
            ("text", text),
            ("source", source),
            ("lang", config.languageCode),
        ]
        for (key, value) in fields {
            body.append("--\(boundary)\r\n".data(using: .utf8)!)
            body.append("Content-Disposition: form-data; name=\"\(key)\"\r\n\r\n".data(using: .utf8)!)
            body.append("\(value)\r\n".data(using: .utf8)!)
        }
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"image\"; filename=\"frame.jpg\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: image/jpeg\r\n\r\n".data(using: .utf8)!)
        body.append(image)
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)

        request.httpBody = body

        let (_, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 204 else {
            throw ClaudeBridgeError.serverError(statusCode: (response as? HTTPURLResponse)?.statusCode ?? 0, message: "Upload failed")
        }
        print("[Bridge] Uploaded \(source) image (\(image.count / 1024)KB)")
    }

    // MARK: - Gateway Mode (REST fallback)

    func chatREST(text: String, images: [Data] = []) async throws -> ChatResponse {
        let base64Images = images.map { $0.base64EncodedString() }
        let request = ChatRequest(text: text, images: base64Images, conversation_id: conversationId)

        var urlRequest = URLRequest(url: config.chatURL)
        urlRequest.httpMethod = "POST"
        urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
        urlRequest.timeoutInterval = 60
        urlRequest.httpBody = try JSONEncoder().encode(request)

        let (data, response) = try await URLSession.shared.data(for: urlRequest)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            let body = String(data: data, encoding: .utf8) ?? "Unknown error"
            throw ClaudeBridgeError.serverError(statusCode: (response as? HTTPURLResponse)?.statusCode ?? 0, message: body)
        }

        let chatResponse = try JSONDecoder().decode(ChatResponse.self, from: data)
        conversationId = chatResponse.conversation_id
        return chatResponse
    }

    func checkHealth() async throws -> HealthResponse {
        let url = config.healthURL
        let (data, response) = try await URLSession.shared.data(for: URLRequest(url: url, timeoutInterval: 10))
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            throw ConnectionProblem(statusCode: http.statusCode, config: config)
        }
        return try JSONDecoder().decode(HealthResponse.self, from: data)
    }

    /// /health is open to everyone, so ask /ws as well: without a WebSocket upgrade the
    /// server answers 401 for a wrong token and 400 for the right one.
    func checkToken() async throws {
        var comps = URLComponents(url: config.wsURL, resolvingAgainstBaseURL: false)!
        comps.scheme = config.useTLS ? "https" : "http"
        let request = URLRequest(url: comps.url!, timeoutInterval: 10)
        let (_, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, http.statusCode != 400 {
            throw ConnectionProblem(statusCode: http.statusCode, config: config)
        }
    }

    /// Pick the Claude model for the channel session. `applied` is true when the running
    /// session switched right away; otherwise the model is used from the next start.
    func setModel(_ model: String) async throws -> ModelChangeResponse {
        var request = URLRequest(url: config.baseURL.appendingPathComponent("config/model"))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !config.channelToken.isEmpty {
            request.setValue("Bearer \(config.channelToken)", forHTTPHeaderField: "Authorization")
        }
        request.httpBody = try JSONSerialization.data(withJSONObject: ["model": model])
        let (data, response) = try await URLSession.shared.data(for: request)
        let result = try JSONDecoder().decode(ModelChangeResponse.self, from: data)
        if let http = response as? HTTPURLResponse, http.statusCode != 200 {
            throw NSError(domain: "ClaudeBridge", code: http.statusCode,
                          userInfo: [NSLocalizedDescriptionKey: result.error ?? String(localized: "Server error")])
        }
        return result
    }

    // MARK: - Reconnection

    /// A refused upgrade carries the server's answer; anything else is a network error.
    private func problem(for task: URLSessionWebSocketTask, error: Error) -> ConnectionProblem {
        if let code = (task.response as? HTTPURLResponse)?.statusCode, code != 101 {
            return ConnectionProblem(statusCode: code, config: config)
        }
        return ConnectionProblem(error: error, config: config)
    }

    private func connectionLost(_ problem: ConnectionProblem) {
        // Receive-failure and didClose both report the same drop; handle it only once
        guard reconnectWorkItem == nil, !isManualDisconnect else { return }
        isConnected = false
        let willRetry = !problem.needsNewSettings && reconnectAttempts < maxReconnectAttempts
        isConnecting = willRetry
        if willRetry {
            attemptReconnect()
        } else {
            tearDownSocket()
        }
        onProblem?(problem, willRetry)
    }

    private func attemptReconnect() {
        // Receive-failure and didClose both report the same drop; schedule only once
        guard reconnectWorkItem == nil else { return }
        guard !isManualDisconnect, reconnectAttempts < maxReconnectAttempts else {
            print("[Bridge] Giving up reconnection after \(reconnectAttempts) attempts")
            return
        }
        reconnectAttempts += 1
        let delay = min(Double(reconnectAttempts) * 2.0, 10.0)
        print("[Bridge] Reconnecting in \(delay)s (attempt \(reconnectAttempts))")
        let work = DispatchWorkItem { [weak self] in
            self?.openWebSocket()
        }
        reconnectWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func startPingTimer() {
        pingTimer?.invalidate()
        pingTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            self?.webSocket?.sendPing { error in
                if let error {
                    print("[Bridge] Ping failed: \(error)")
                }
            }
        }
    }

    // MARK: - URLSessionWebSocketDelegate

    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didOpenWithProtocol proto: String?) {
        print("[Bridge] WebSocket opened")
    }

    func urlSession(_ session: URLSession, webSocketTask: URLSessionWebSocketTask, didCloseWith closeCode: URLSessionWebSocketTask.CloseCode, reason: Data?) {
        print("[Bridge] WebSocket closed: \(closeCode)")
        DispatchQueue.main.async { [weak self] in
            guard let self, webSocketTask === self.webSocket else { return }
            self.connectionLost(self.problem(for: webSocketTask, error: URLError(.networkConnectionLost)))
        }
    }

    func resetConversation() {
        conversationId = nil
    }
}

enum ClaudeBridgeError: LocalizedError {
    case invalidResponse
    case serverError(statusCode: Int, message: String)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return String(localized: "Invalid response from server")
        case .serverError(let code, let message):
            return String(localized: "Server error (\(code)): \(message)")
        }
    }
}
