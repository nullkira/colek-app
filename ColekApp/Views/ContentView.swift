import SwiftUI

struct ContentView: View {
    @ObservedObject var relay: NtfyRelayService
    @ObservedObject var audioKeeper: AudioKeeperService
    @ObservedObject var notifications: NotificationService

    @State private var showingSettings = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color(red: 0.08, green: 0.06, blue: 0.12),
                    Color(red: 0.13, green: 0.07, blue: 0.17),
                    Color(red: 0.07, green: 0.06, blue: 0.10)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            if relay.config.isValid {
                StandbyDashboardView(
                    relay: relay,
                    audioKeeper: audioKeeper,
                    notifications: notifications,
                    onOpenSettings: { showingSettings = true }
                )
            } else {
                SetupSheetView(
                    initialConfig: relay.config,
                    isFirstSetup: true,
                    onSave: { newConfig in
                        relay.applyNewConfig(newConfig)
                    }
                )
            }
        }
        .sheet(isPresented: $showingSettings) {
            SetupSheetView(
                initialConfig: relay.config,
                isFirstSetup: false,
                onSave: { newConfig in
                    relay.applyNewConfig(newConfig)
                    showingSettings = false
                }
            )
        }
    }
}
