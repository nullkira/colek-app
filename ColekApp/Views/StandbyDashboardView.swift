import SwiftUI
import UIKit

struct StandbyDashboardView: View {
    @ObservedObject var relay: NtfyRelayService
    @ObservedObject var audioKeeper: AudioKeeperService
    @ObservedObject var notifications: NotificationService
    let onOpenSettings: () -> Void

    private let quickReplies = [
        "Oke bentar! 👌",
        "Lagi buka WA 💬",
        "Kangen juga ❤️",
        "Lagi di jalan 🛵"
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                headerBar
                clockCard

                if notifications.authorizationStatus == .denied {
                    permissionWarningCard
                }

                if let banner = relay.activeBannerPoke {
                    incomingBannerCard(banner)
                }

                signalKeeperCard
                quickReplyCard
                historyCard
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 14)
        }
    }

    private var headerBar: some View {
        HStack {
            HStack(spacing: 8) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 10, height: 10)
                Text(relay.connectionState.label)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(.white.opacity(0.09), in: Capsule())

            Spacer()

            Menu {
                Button("Tes Colek Biasa") {
                    relay.triggerLocalTest(urgent: false)
                }
                Button("Tes Colek Darurat") {
                    relay.triggerLocalTest(urgent: true)
                }
            } label: {
                Label("Tes Bunyi", systemImage: "speaker.wave.2.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(.white.opacity(0.09), in: Capsule())
            }

            Button(action: onOpenSettings) {
                Image(systemName: "gearshape.fill")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(.white.opacity(0.09), in: Circle())
            }
            .accessibilityLabel("Pengaturan Ruang")
        }
    }

    private var clockCard: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            VStack(spacing: 6) {
                Text(context.date, format: .dateTime.hour().minute())
                    .font(.system(size: 62, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)

                Text(context.date, format: .dateTime.weekday(.wide).day().month(.wide))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.white.opacity(0.7))

                Text("Ruang: \(relay.config.sanitizedCode)")
                    .font(.caption.monospaced())
                    .foregroundStyle(Color.pink.opacity(0.9))
                    .padding(.top, 4)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 24)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(.white.opacity(0.06))
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .strokeBorder(.white.opacity(0.10), lineWidth: 1)
                    )
            )
        }
    }

    private var permissionWarningCard: some View {
        HStack(spacing: 12) {
            Image(systemName: "bell.slash.fill")
                .font(.title3)
                .foregroundStyle(.yellow)
            VStack(alignment: .leading, spacing: 2) {
                Text("Izin Notifikasi Mati")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                Text("Aktifkan notifikasi di Pengaturan iPhone biar muncul di layar kunci.")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.75))
            }
            Spacer()
            Button("Buka") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .font(.caption.weight(.bold))
            .buttonStyle(.borderedProminent)
            .tint(.pink)
        }
        .padding(14)
        .background(Color.yellow.opacity(0.14), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func incomingBannerCard(_ poke: ColekPayload) -> some View {
        let isUrgent = poke.kind == .urgent
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(
                    isUrgent ? "COLEK DARURAT!" : "Colek Masuk!",
                    systemImage: isUrgent ? "alarm.fill" : "hand.wave.fill"
                )
                .font(.headline.weight(.bold))
                .foregroundStyle(.white)

                Spacer()

                Text(poke.date, style: .time)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.white.opacity(0.85))
            }

            Text(poke.text.isEmpty ? "Cek HP sekarang ya!" : poke.text)
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)

            HStack(spacing: 10) {
                Button {
                    relay.acknowledgeBanner()
                } label: {
                    Label(
                        audioKeeper.isRinging ? "Matikan Bunyi & Tandai Dibaca" : "Udah Kebaca ✓",
                        systemImage: audioKeeper.isRinging ? "speaker.slash.fill" : "checkmark.circle.fill"
                    )
                    .font(.subheadline.weight(.bold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                }
                .buttonStyle(.borderedProminent)
                .tint(.white)
                .foregroundStyle(isUrgent ? .red : .pink)
            }
        }
        .padding(18)
        .background(
            LinearGradient(
                colors: isUrgent
                    ? [Color.red.opacity(0.92), Color.orange.opacity(0.85)]
                    : [Color.pink.opacity(0.90), Color.purple.opacity(0.85)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            ),
            in: RoundedRectangle(cornerRadius: 22, style: .continuous)
        )
        .shadow(color: (isUrgent ? Color.red : Color.pink).opacity(0.35), radius: 14, y: 6)
    }

    private var signalKeeperCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: Binding(
                get: { relay.config.backgroundKeeperEnabled },
                set: { relay.setBackgroundKeeperEnabled($0) }
            )) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Mode Jaga Sinyal (Layar Mati)")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                    Text(keeperStatusText)
                        .font(.caption)
                        .foregroundStyle(keeperStatusColor)
                }
            }
            .tint(.pink)

            Text("Tips: Cukup keluar biasa ke layar utama. Jangan di-swipe tutup paksa. Kalau habis buka TikTok/Spotify, buka aplikasi ini sekali lagi biar sinyal jaga nyala lagi.")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.65))
        }
        .padding(16)
        .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var quickReplyCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Balas Cepat ke Android")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(quickReplies, id: \.self) { reply in
                    Button {
                        relay.sendQuickReply(reply)
                    } label: {
                        Text(reply)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 11)
                            .background(.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var historyCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Riwayat Colek")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)

            if relay.recentPokes.isEmpty {
                Text("Belum ada colek masuk. Coba kirim dari HP Android atau pencet Tes Bunyi di atas.")
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.6))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 6)
            } else {
                ForEach(relay.recentPokes.prefix(10)) { item in
                    HStack(spacing: 12) {
                        Image(systemName: iconName(for: item))
                            .font(.body)
                            .foregroundStyle(iconColor(for: item))
                            .frame(width: 28)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.text.isEmpty ? "Colek!" : item.text)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.white)
                            Text(item.isFromAndroid ? "Dari \(item.senderName)" : "Balasan kamu")
                                .font(.caption2)
                                .foregroundStyle(.white.opacity(0.6))
                        }

                        Spacer()

                        Text(item.date, style: .time)
                            .font(.caption2.monospacedDigit())
                            .foregroundStyle(.white.opacity(0.55))
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .padding(16)
        .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private var statusColor: Color {
        switch relay.connectionState {
        case .connected:
            return .green
        case .connecting, .reconnecting:
            return .yellow
        case .unconfigured:
            return .gray
        }
    }

    private var keeperStatusText: String {
        switch audioKeeper.keeperState {
        case .active:
            return "Aktif — siap bunyi walau layar mati"
        case .interrupted:
            return "Terjeda (terganggu audio lain) — tap app sekali"
        case .inactive:
            return "Mati — hanya bunyi saat aplikasi terbuka"
        }
    }

    private var keeperStatusColor: Color {
        switch audioKeeper.keeperState {
        case .active:
            return .green
        case .interrupted:
            return .orange
        case .inactive:
            return .white.opacity(0.65)
        }
    }

    private func iconName(for item: ColekPayload) -> String {
        switch item.kind {
        case .urgent:
            return "alarm.fill"
        case .poke:
            return "hand.wave.fill"
        case .reply:
            return "arrow.uturn.backward.circle.fill"
        case .ack, .heartbeat:
            return "checkmark.circle"
        }
    }

    private func iconColor(for item: ColekPayload) -> Color {
        switch item.kind {
        case .urgent:
            return .red
        case .poke:
            return .pink
        case .reply:
            return .cyan
        case .ack, .heartbeat:
            return .green
        }
    }
}
