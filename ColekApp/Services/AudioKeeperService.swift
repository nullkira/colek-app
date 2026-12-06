import AudioToolbox
import AVFoundation
import Foundation

@MainActor
final class AudioKeeperService: NSObject, ObservableObject {
    enum KeeperState: Equatable {
        case inactive
        case active
        case interrupted
    }

    @Published private(set) var keeperState: KeeperState = .inactive
    @Published private(set) var isRinging: Bool = false

    private var silencePlayer: AVAudioPlayer?
    private var alertPlayer: AVAudioPlayer?
    private var vibrationTask: Task<Void, Never>?
    private var soundURLs: (silence: URL, normal: URL, urgent: URL)?
    private var shouldKeepAlive = false
    private var observers: [NSObjectProtocol] = []

    override init() {
        super.init()
        soundURLs = ToneGenerator.ensureSoundFiles()
        registerAudioSessionNotifications()
    }

    deinit {
        let center = NotificationCenter.default
        for token in observers {
            center.removeObserver(token)
        }
    }

    func setKeepAliveEnabled(_ enabled: Bool) {
        shouldKeepAlive = enabled
        if enabled {
            startSilentKeeper()
        } else {
            stopSilentKeeper()
        }
    }

    func resumeIfNeeded() {
        guard shouldKeepAlive else { return }
        if silencePlayer?.isPlaying != true {
            startSilentKeeper()
        }
    }

    func playIncomingAlert(urgent: Bool) {
        if soundURLs == nil {
            soundURLs = ToneGenerator.ensureSoundFiles()
        }
        guard let urls = soundURLs else {
            triggerVibrationBurst(count: urgent ? 5 : 2)
            return
        }

        configureSession(exclusive: false)
        stopRinging()

        let fileURL = urgent ? urls.urgent : urls.normal
        do {
            let player = try AVAudioPlayer(contentsOf: fileURL)
            player.delegate = self
            player.volume = 1.0
            player.numberOfLoops = urgent ? 1 : 0
            player.prepareToPlay()
            player.play()
            alertPlayer = player
            isRinging = urgent
            triggerVibrationBurst(count: urgent ? 6 : 2)
        } catch {
            triggerVibrationBurst(count: urgent ? 5 : 2)
        }
    }

    func stopRinging() {
        vibrationTask?.cancel()
        vibrationTask = nil
        alertPlayer?.stop()
        alertPlayer = nil
        isRinging = false
    }

    private func startSilentKeeper() {
        if soundURLs == nil {
            soundURLs = ToneGenerator.ensureSoundFiles()
        }
        guard let silenceURL = soundURLs?.silence else {
            keeperState = .inactive
            return
        }

        configureSession(exclusive: false)

        do {
            if let existing = silencePlayer {
                if !existing.isPlaying {
                    existing.play()
                }
                keeperState = existing.isPlaying ? .active : .interrupted
                return
            }

            let player = try AVAudioPlayer(contentsOf: silenceURL)
            player.numberOfLoops = -1
            player.volume = 0.01
            player.prepareToPlay()
            let started = player.play()
            silencePlayer = player
            keeperState = started ? .active : .interrupted
        } catch {
            keeperState = .interrupted
        }
    }

    private func stopSilentKeeper() {
        silencePlayer?.stop()
        silencePlayer = nil
        keeperState = .inactive
    }

    private func configureSession(exclusive: Bool) {
        let session = AVAudioSession.sharedInstance()
        let options: AVAudioSession.CategoryOptions = exclusive ? [] : [.mixWithOthers]
        do {
            try session.setCategory(.playback, mode: .default, options: options)
            try session.setActive(true)
        } catch {
            // Best effort; interrupted state handles recovery when session becomes available.
        }
    }

    private func triggerVibrationBurst(count: Int) {
        vibrationTask?.cancel()
        vibrationTask = Task { [weak self] in
            for index in 0..<count {
                if Task.isCancelled { break }
                AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
                if index + 1 < count {
                    try? await Task.sleep(nanoseconds: 700_000_000)
                }
            }
            if !Task.isCancelled {
                await MainActor.run {
                    if self?.alertPlayer?.isPlaying != true {
                        self?.isRinging = false
                    }
                }
            }
        }
    }

    private func registerAudioSessionNotifications() {
        let center = NotificationCenter.default

        let interruptionObserver = center.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] notification in
            let typeRaw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            let optionsRaw = notification.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt
            Task { @MainActor [weak self] in
                guard let self, let typeRaw,
                      let type = AVAudioSession.InterruptionType(rawValue: typeRaw) else {
                    return
                }
                switch type {
                case .began:
                    if self.shouldKeepAlive {
                        self.keeperState = .interrupted
                    }
                case .ended:
                    let options = AVAudioSession.InterruptionOptions(rawValue: optionsRaw ?? 0)
                    if self.shouldKeepAlive && (options.contains(.shouldResume) || self.silencePlayer?.isPlaying != true) {
                        self.startSilentKeeper()
                    }
                @unknown default:
                    break
                }
            }
        }

        let routeObserver = center.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: AVAudioSession.sharedInstance(),
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.resumeIfNeeded()
            }
        }

        observers = [interruptionObserver, routeObserver]
    }
}

extension AudioKeeperService: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak self] in
            guard let self else { return }
            if player === self.alertPlayer {
                self.isRinging = false
                self.alertPlayer = nil
                self.vibrationTask?.cancel()
            }
        }
    }
}
