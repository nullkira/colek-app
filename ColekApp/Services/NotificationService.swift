import Foundation
import UserNotifications

@MainActor
final class NotificationService: NSObject, ObservableObject {
    @Published private(set) var authorizationStatus: UNAuthorizationStatus = .notDetermined

    override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
        Task {
            await refreshAuthorizationStatus()
        }
    }

    func requestPermissionIfNeeded() async -> Bool {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        authorizationStatus = settings.authorizationStatus

        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            return true
        case .notDetermined:
            let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
            await refreshAuthorizationStatus()
            return granted
        case .denied:
            return false
        @unknown default:
            return false
        }
    }

    func refreshAuthorizationStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        authorizationStatus = settings.authorizationStatus
    }

    func postPokeNotification(payload: ColekPayload) {
        let content = UNMutableNotificationContent()
        let isUrgent = payload.kind == .urgent
        content.title = isUrgent
            ? "🚨 COLEK DARURAT dari \(payload.senderName)!"
            : "👋 \(payload.senderName) nyolek kamu!"
        content.body = payload.text.isEmpty ? "Cek HP / buka WA ya!" : payload.text
        content.sound = UNNotificationSound(
            named: UNNotificationSoundName(
                isUrgent ? ToneGenerator.urgentFileName : ToneGenerator.normalFileName
            )
        )
        if #available(iOS 15.0, *) {
            content.interruptionLevel = isUrgent ? .timeSensitive : .active
        }

        let request = UNNotificationRequest(
            identifier: "colek-\(payload.id)",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }

    func clearDeliveredNotifications() {
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
    }
}

extension NotificationService: UNUserNotificationCenterDelegate {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        // AudioKeeperService handles the chime/ring directly while app is active.
        return [.banner, .list]
    }
}
