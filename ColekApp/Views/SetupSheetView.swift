import SwiftUI
import UIKit

struct SetupSheetView: View {
    let isFirstSetup: Bool
    let onSave: (RoomConfig) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var roomCode: String
    @State private var displayName: String
    @State private var serverURL: String
    @State private var backgroundKeeperEnabled: Bool
    @State private var showAdvanced = false
    @State private var copiedNotice = false

    init(initialConfig: RoomConfig, isFirstSetup: Bool, onSave: @escaping (RoomConfig) -> Void) {
        self.isFirstSetup = isFirstSetup
        self.onSave = onSave
        _roomCode = State(initialValue: initialConfig.roomCode)
        _displayName = State(initialValue: initialConfig.displayName)
        _serverURL = State(initialValue: initialConfig.serverURL)
        _backgroundKeeperEnabled = State(initialValue: initialConfig.backgroundKeeperEnabled)
    }

    private var normalizedCode: String {
        RoomConfig.normalizeCode(roomCode)
    }

    private var canSave: Bool {
        normalizedCode.count >= 6
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(isFirstSetup ? "Sambungkan Ruang Berdua" : "Pengaturan Ruang")
                            .font(.title2.weight(.bold))
                            .foregroundStyle(.white)
                        Text("Masukin kode ruang yang sama dengan di HP Android.")
                            .font(.subheadline)
                            .foregroundStyle(.white.opacity(0.72))
                    }
                    Spacer()
                    if !isFirstSetup {
                        Button("Tutup") {
                            dismiss()
                        }
                        .foregroundStyle(.pink)
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Kode Ruang Rahasia (min. 6 huruf/angka)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.8))

                    TextField("Contoh: colek-a8k3m9p2", text: $roomCode)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.body.monospaced())
                        .padding(14)
                        .background(.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .foregroundStyle(.white)

                    HStack(spacing: 10) {
                        Button {
                            roomCode = RoomConfig.generateRandomCode()
                            copiedNotice = false
                        } label: {
                            Label("Buat Kode Acak", systemImage: "sparkles")
                                .font(.caption.weight(.semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .background(.white.opacity(0.12), in: Capsule())
                        }
                        .foregroundStyle(.white)

                        if !normalizedCode.isEmpty {
                            Button {
                                UIPasteboard.general.string = normalizedCode
                                copiedNotice = true
                            } label: {
                                Label(copiedNotice ? "Tersalin ✓" : "Salin Kode", systemImage: "doc.on.doc")
                                    .font(.caption.weight(.semibold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(.white.opacity(0.12), in: Capsule())
                            }
                            .foregroundStyle(copiedNotice ? .green : .white)
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Nama Panggilan Kamu")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.8))

                    TextField("Sayang", text: $displayName)
                        .padding(14)
                        .background(.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .foregroundStyle(.white)
                }

                DisclosureGroup("Pengaturan Lanjutan (Opsional)", isExpanded: $showAdvanced) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Server ntfy (biarkan default kalau tidak punya server sendiri)")
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.65))
                        TextField(RoomConfig.defaultServerURL, text: $serverURL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                            .font(.caption.monospaced())
                            .padding(12)
                            .background(.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .foregroundStyle(.white)
                    }
                    .padding(.top, 8)
                }
                .tint(.pink)
                .foregroundStyle(.white.opacity(0.8))

                Button {
                    let next = RoomConfig(
                        roomCode: normalizedCode,
                        displayName: displayName.trimmingCharacters(in: .whitespacesAndNewlines),
                        serverURL: serverURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            ? RoomConfig.defaultServerURL
                            : serverURL,
                        backgroundKeeperEnabled: backgroundKeeperEnabled
                    )
                    onSave(next)
                } label: {
                    Text("Simpan & Hubungkan")
                        .font(.headline.weight(.bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                }
                .buttonStyle(.borderedProminent)
                .tint(.pink)
                .disabled(!canSave)
            }
            .padding(22)
        }
        .background(Color(red: 0.09, green: 0.07, blue: 0.14).ignoresSafeArea())
        .preferredColorScheme(.dark)
    }
}
