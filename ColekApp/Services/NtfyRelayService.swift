import Foundation
import Network

@MainActor
final class NtfyRelayService: ObservableObject {
    enum ConnectionState: Equatable {
        case unconfigured
        case connecting
        case connected
        case reconnecting(String)

        var label: String {
            switch self {
            case .unconfigured:
                return "Belum diatur"
            case .connecting:
                return "Menghubungkan..."
            case .connected:
                return "Tersambung"
            case .reconnecting(let reason):
                return "Menyambung ulang (\(reason))"
            }
        }
    }

    @Published var config: RoomConfig {
        didSet {
            persistConfig()
        }
    }
    @Published private(set) var connectionState: ConnectionState = .unconfigured
    @Published private(set) var recentPokes: [ColekPayload] = []
    @Published var activeBannerPoke: ColekPayload?
    @Published private(set) var lastEventDate: Date?
    @Published private(set) var lastHeartbeatSentDate: Date?

    private let audioKeeper: AudioKeeperService
    private let notifications: NotificationService
    private let urlSession: URLSession
    private var webSocketTask: URLSessionWebSocketTask?
    private var receiveTask: Task<Void, Never>?
    private var heartbeatTask: Task<Void, Never>?
    private var watchdogTask: Task<Void, Never>?
    private var reconnectTask: Task<Void, Never>?
    private var pathMonitor: NWPathMonitor?

    private var seenIDs: [String] = []
    private var reconnectAttempt = 0
    private var lastNetworkAliveDate = Date()
    private var isAppInForeground = true

    private static let configDefaultsKey = "colek.roomConfig.v1"
    private static let seenIDsDefaultsKey = "colek.seenIDs.v1"
    private static let historyDefaultsKey = "colek.history.v1"

    init(audioKeeper: AudioKeeperService, notifications: NotificationService) {
        self.audioKeeper = audioKeeper
        self.notifications = notifications

        let sessionConfig = URLSessionConfiguration.default
        sessionConfig.waitsForConnectivity = true
        sessionConfig.timeoutIntervalForRequest = 30
        self.urlSession = URLSession(configuration: sessionConfig)

        self.config = Self.loadPersistedConfig()
        self.seenIDs = UserDefaults.standard.stringArray(forKey: Self.seenIDsDefaultsKey) ?? []
        self.recentPokes = Self.loadPersistedHistory()

        startNetworkMonitor()

        if config.isValid {
            audioKeeper.setKeepAliveEnabled(config.backgroundKeeperEnabled)
            connect()
        }
    }

    deinit {
        pathMonitor?.cancel()
    }

    func applyNewConfig(_ newConfig: RoomConfig) {
        var normalized = newConfig
        normalized.roomCode = RoomConfig.normalizeCode(newConfig.roomCode)
        config = normalized
        audioKeeper.setKeepAliveEnabled(normalized.backgroundKeeperEnabled)
        disconnect()
        if normalized.isValid {
            connect()
        } else {
            connectionState = .unconfigured
        }
    }

    func setBackgroundKeeperEnabled(_ enabled: Bool) {
        config.backgroundKeeperEnabled = enabled
        audioKeeper.setKeepAliveEnabled(enabled)
        sendHeartbeatNow()
    }

    func handleScenePhaseChanged(isActive: Bool) {
        isAppInForeground = isActive
        if isActive {
            audioKeeper.resumeIfNeeded()
            if config.isValid {
                if connectionState != .connected {
                    connect()
                } else {
                    sendHeartbeatNow()
                }
            }
        }
    }

    func connect() {
        guard config.isValid, let wsURL = config.pokeWebSocketURL else {
            connectionState = .unconfigured
            return
        }

        reconnectTask?.cancel()
        receiveTask?.cancel()
        watchdogTask?.cancel()
        webSocketTask?.cancel(with: .goingAway, reason: nil)

        connectionState = .connecting
        let task = urlSession.webSocketTask(with: wsURL)
        webSocketTask = task
        task.resume()
        lastNetworkAliveDate = Date()

        startReceiveLoop(for: task)
        startWatchdog(for: task)
        startHeartbeatLoop()
    }

    func disconnect() {
        reconnectTask?.cancel()
        receiveTask?.cancel()
        heartbeatTask?.cancel()
        watchdogTask?.cancel()
        webSocketTask?.cancel(with: .normalClosure, reason: nil)
        webSocketTask = nil
    }

    func sendQuickReply(_ text: String) {
        guard config.isValid else { return }
        activeBannerPoke = nil
        audioKeeper.stopRinging()
        notifications.clearDeliveredNotifications()

        let reply = ColekPayload(
            kind: .reply,
            sender: "ios",
            senderName: config.displayName.isEmpty ? "Dia" : config.displayName,
            text: text
        )
        recentPokes.insert(reply, at: 0)
        trimAndPersistHistory()

        Task {
            await publish(reply, to: config.statusTopic)
        }
    }

    func acknowledgeBanner() {
        guard let banner = activeBannerPoke else {
            audioKeeper.stopRinging()
            return
        }
        activeBannerPoke = nil
        audioKeeper.stopRinging()
        notifications.clearDeliveredNotifications()

        let ack = ColekPayload(
            kind: .reply,
            sender: "ios",
            senderName: config.displayName.isEmpty ? "Dia" : config.displayName,
            text: "Udah kebaca! (\(banner.text))"
        )
        Task {
            await publish(ack, to: config.statusTopic)
        }
    }

    func triggerLocalTest(urgent: Bool) {
        let sample = ColekPayload(
            kind: urgent ? .urgent : .poke,
            sender: "android",
            senderName: "Tes Colek",
            text: urgent ? "Ini contoh bunyi Colek Darurat!" : "Ini contoh bunyi Colek Biasa!"
        )
        activeBannerPoke = sample
        audioKeeper.playIncomingAlert(urgent: urgent)
        notifications.postPokeNotification(payload: sample)
    }

    func sendHeartbeatNow() {
        guard config.isValid else { return }
        let statusText: String
        if isAppInForeground {
            statusText = "Layar aplikasi terbuka"
        } else if audioKeeper.keeperState == .active {
            statusText = "Standby aktif (layar mati)"
        } else {
            statusText = "Background terjeda"
        }

        let heartbeat = ColekPayload(
            kind: .heartbeat,
            sender: "ios",
            senderName: config.displayName.isEmpty ? "Dia" : config.displayName,
            text: statusText
        )
        Task {
            let ok = await publish(heartbeat, to: config.statusTopic)
            if ok {
                lastHeartbeatSentDate = Date()
            }
        }
    }

    // MARK: - Private Networking

    private func startReceiveLoop(for task: URLSessionWebSocketTask) {
        receiveTask = Task { [weak self] in
            while !Task.isCancelled {
                do {
                    let message = try await task.receive()
                    guard let self else { return }
                    self.lastNetworkAliveDate = Date()
                    self.reconnectAttempt = 0

                    let rawString: String?
                    switch message {
                    case .string(let text):
                        rawString = text
                    case .data(let data):
                        rawString = String(data: data, encoding: .utf8)
                    @unknown default:
                        rawString = nil
                    }

                    if let rawString {
                        self.handleIncomingFrame(rawString)
                    }
                } catch {
                    guard let self else { return }
                    if self.webSocketTask === task && !Task.isCancelled {
                        self.scheduleReconnect(reason: "Koneksi putus")
                    }
                    break
                }
            }
        }
    }

    private func startWatchdog(for task: URLSessionWebSocketTask) {
        watchdogTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 25_000_000_000)
                guard let self, self.webSocketTask === task, !Task.isCancelled else { break }

                task.sendPing { [weak self] error in
                    Task { @MainActor [weak self] in
                        guard let self, self.webSocketTask === task else { return }
                        if error != nil {
                            self.scheduleReconnect(reason: "Ping gagal")
                        } else {
                            self.lastNetworkAliveDate = Date()
                        }
                    }
                }

                if Date().timeIntervalSince(self.lastNetworkAliveDate) > 75 {
                    self.scheduleReconnect(reason: "Timeout")
                    break
                }
            }
        }
    }

    private func startHeartbeatLoop() {
        heartbeatTask?.cancel()
        heartbeatTask = Task { [weak self] in
            while !Task.isCancelled {
                self?.sendHeartbeatNow()
                try? await Task.sleep(nanoseconds: 25_000_000_000)
            }
        }
    }

    private func scheduleReconnect(reason: String) {
        guard config.isValid else { return }
        reconnectTask?.cancel()
        reconnectAttempt += 1
        let delaySeconds = min(15.0, pow(2.0, Double(min(reconnectAttempt - 1, 3))))
        connectionState = .reconnecting(reason)

        reconnectTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(delaySeconds * 1_000_000_000))
            guard let self, !Task.isCancelled else { return }
            self.connect()
        }
    }

    private func handleIncomingFrame(_ raw: String) {
        guard let data = raw.data(using: .utf8),
              let event = try? JSONDecoder().decode(NtfyEvent.self, from: data) else {
            return
        }

        lastEventDate = Date()

        switch event.event {
        case "open":
            connectionState = .connected
            sendHeartbeatNow()
        case "keepalive":
            connectionState = .connected
        case "message":
            connectionState = .connected
            guard let body = event.message else { return }
            handleIncomingMessage(body, fallbackID: event.id, fallbackTime: event.time)
        default:
            break
        }
    }

    private func handleIncomingMessage(_ body: String, fallbackID: String?, fallbackTime: TimeInterval?) {
        let payload: ColekPayload
        if let bodyData = body.data(using: .utf8),
           let decoded = try? JSONDecoder().decode(ColekPayload.self, from: bodyData) {
            payload = decoded
        } else {
            payload = ColekPayload(
                id: fallbackID ?? UUID().uuidString,
                kind: .poke,
                sender: "android",
                senderName: "Pasanganmu",
                text: body,
                timestamp: fallbackTime ?? Date().timeIntervalSince1970
            )
        }

        guard payload.isFromAndroid else { return }
        guard payload.kind == .poke || payload.kind == .urgent else { return }
        guard !hasSeen(id: payload.id) else { return }

        markSeen(id: payload.id)

        // Ignore stale messages older than 3 minutes on fresh reconnect
        let age = Date().timeIntervalSince1970 - payload.timestamp
        recentPokes.insert(payload, at: 0)
        trimAndPersistHistory()

        if age < 180 {
            activeBannerPoke = payload
            audioKeeper.playIncomingAlert(urgent: payload.kind == .urgent)
            notifications.postPokeNotification(payload: payload)

            let ack = ColekPayload(
                kind: .ack,
                sender: "ios",
                senderName: config.displayName.isEmpty ? "Dia" : config.displayName,
                text: payload.id
            )
            Task {
                await publish(ack, to: config.statusTopic)
            }
        }
    }

    @discardableResult
    private func publish(_ payload: ColekPayload, to topic: String) async -> Bool {
        guard let url = config.publishURL(for: topic),
              let jsonData = try? JSONEncoder().encode(payload) else {
            return false
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.httpBody = jsonData
        request.setValue("text/plain; charset=utf-8", forHTTPHeaderField: "Content-Type")

        do {
            let (_, response) = try await urlSession.data(for: request)
            if let http = response as? HTTPURLResponse {
                return (200...299).contains(http.statusCode)
            }
            return false
        } catch {
            return false
        }
    }

    private func startNetworkMonitor() {
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] path in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if path.status == .satisfied && self.config.isValid && self.connectionState != .connected {
                    self.connect()
                }
            }
        }
        monitor.start(queue: DispatchQueue(label: "com.colekapp.network"))
        pathMonitor = monitor
    }

    // MARK: - Persistence

    private func hasSeen(id: String) -> Bool {
        seenIDs.contains(id)
    }

    private func markSeen(id: String) {
        seenIDs.append(id)
        if seenIDs.count > 150 {
            seenIDs = Array(seenIDs.suffix(150))
        }
        UserDefaults.standard.set(seenIDs, forKey: Self.seenIDsDefaultsKey)
    }

    private func persistConfig() {
        if let encoded = try? JSONEncoder().encode(config) {
            UserDefaults.standard.set(encoded, forKey: Self.configDefaultsKey)
        }
    }

    private func trimAndPersistHistory() {
        if recentPokes.count > 30 {
            recentPokes = Array(recentPokes.prefix(30))
        }
        if let encoded = try? JSONEncoder().encode(recentPokes) {
            UserDefaults.standard.set(encoded, forKey: Self.historyDefaultsKey)
        }
    }

    private static func loadPersistedConfig() -> RoomConfig {
        guard let data = UserDefaults.standard.data(forKey: configDefaultsKey),
              let decoded = try? JSONDecoder().decode(RoomConfig.self, from: data) else {
            return .empty
        }
        return decoded
    }

    private static func loadPersistedHistory() -> [ColekPayload] {
        guard let data = UserDefaults.standard.data(forKey: historyDefaultsKey),
              let decoded = try? JSONDecoder().decode([ColekPayload].self, from: data) else {
            return []
        }
        return decoded
    }
}
