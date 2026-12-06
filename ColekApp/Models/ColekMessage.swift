import Foundation

enum ColekKind: String, Codable, Sendable {
    case poke
    case urgent
    case reply
    case ack
    case heartbeat
}

struct ColekPayload: Codable, Identifiable, Equatable, Sendable {
    let id: String
    let kind: ColekKind
    let sender: String
    let senderName: String
    let text: String
    let timestamp: TimeInterval

    init(
        id: String = UUID().uuidString,
        kind: ColekKind,
        sender: String,
        senderName: String,
        text: String,
        timestamp: TimeInterval = Date().timeIntervalSince1970
    ) {
        self.id = id
        self.kind = kind
        self.sender = sender
        self.senderName = senderName
        self.text = text
        self.timestamp = timestamp
    }

    var date: Date {
        Date(timeIntervalSince1970: timestamp)
    }

    var isFromAndroid: Bool {
        sender.lowercased() == "android"
    }
}

struct NtfyEvent: Codable, Sendable {
    let id: String?
    let time: TimeInterval?
    let event: String
    let topic: String?
    let message: String?
}
