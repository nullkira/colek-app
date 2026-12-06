import SwiftUI

@main
struct ColekApp: App {
    @Environment(\.scenePhase) private var scenePhase

    @StateObject private var audioKeeper: AudioKeeperService
    @StateObject private var notifications: NotificationService
    @StateObject private var relay: NtfyRelayService

    init() {
        let audio = AudioKeeperService()
        let notif = NotificationService()
        _audioKeeper = StateObject(wrappedValue: audio)
        _notifications = StateObject(wrappedValue: notif)
        _relay = StateObject(wrappedValue: NtfyRelayService(audioKeeper: audio, notifications: notif))
    }

    var body: some Scene {
        WindowGroup {
            ContentView(
                relay: relay,
                audioKeeper: audioKeeper,
                notifications: notifications
            )
            .preferredColorScheme(.dark)
            .task {
                _ = await notifications.requestPermissionIfNeeded()
            }
            .onChange(of: scenePhase) { newPhase in
                relay.handleScenePhaseChanged(isActive: newPhase == .active)
                if newPhase == .active {
                    Task {
                        await notifications.refreshAuthorizationStatus()
                    }
                }
            }
        }
    }
}
