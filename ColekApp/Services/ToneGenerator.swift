import Foundation

enum ToneGenerator {
    static let silenceFileName = "colek_silence.wav"
    static let normalFileName = "colek_normal.wav"
    static let urgentFileName = "colek_urgent.wav"

    private static let sampleRate: Int = 22050

    static func ensureSoundFiles() -> (silence: URL, normal: URL, urgent: URL)? {
        guard let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first,
              let library = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask).first else {
            return nil
        }

        let soundsDir = library.appendingPathComponent("Sounds", isDirectory: true)
        try? FileManager.default.createDirectory(at: soundsDir, withIntermediateDirectories: true)

        let silenceURL = caches.appendingPathComponent(silenceFileName)
        let normalCacheURL = caches.appendingPathComponent(normalFileName)
        let urgentCacheURL = caches.appendingPathComponent(urgentFileName)

        let normalSoundURL = soundsDir.appendingPathComponent(normalFileName)
        let urgentSoundURL = soundsDir.appendingPathComponent(urgentFileName)

        do {
            if !FileManager.default.fileExists(atPath: silenceURL.path) {
                let data = makeWAVData(samples: makeSilenceSamples(duration: 1.0))
                try data.write(to: silenceURL, options: .atomic)
            }

            if !FileManager.default.fileExists(atPath: normalCacheURL.path) ||
               !FileManager.default.fileExists(atPath: normalSoundURL.path) {
                let data = makeWAVData(samples: makeNormalChimeSamples())
                try data.write(to: normalCacheURL, options: .atomic)
                try data.write(to: normalSoundURL, options: .atomic)
            }

            if !FileManager.default.fileExists(atPath: urgentCacheURL.path) ||
               !FileManager.default.fileExists(atPath: urgentSoundURL.path) {
                let data = makeWAVData(samples: makeUrgentRingSamples())
                try data.write(to: urgentCacheURL, options: .atomic)
                try data.write(to: urgentSoundURL, options: .atomic)
            }

            return (silenceURL, normalCacheURL, urgentCacheURL)
        } catch {
            return nil
        }
    }

    static func makeSilenceSamples(duration: Double) -> [Int16] {
        let count = max(1, Int(Double(sampleRate) * duration))
        return [Int16](repeating: 0, count: count)
    }

    static func makeNormalChimeSamples() -> [Int16] {
        // Warm 3-note rising chime (C5 -> E5 -> G5)
        let notes: [(freq: Double, start: Double, dur: Double)] = [
            (523.25, 0.00, 0.35),
            (659.25, 0.14, 0.40),
            (783.99, 0.28, 0.65)
        ]
        return synthesizeNotes(notes, totalDuration: 1.05, amplitude: 0.55)
    }

    static func makeUrgentRingSamples() -> [Int16] {
        // Bright double-ring pattern across ~3.2 seconds (can be looped)
        var notes: [(freq: Double, start: Double, dur: Double)] = []
        let pulseOffsets = [0.0, 0.22, 0.44, 1.05, 1.27, 1.49, 2.10, 2.32, 2.54]
        for (idx, offset) in pulseOffsets.enumerated() {
            let freq = (idx % 2 == 0) ? 880.0 : 1046.5
            notes.append((freq, offset, 0.17))
        }
        return synthesizeNotes(notes, totalDuration: 3.1, amplitude: 0.78)
    }

    static func synthesizeNotes(
        _ notes: [(freq: Double, start: Double, dur: Double)],
        totalDuration: Double,
        amplitude: Double
    ) -> [Int16] {
        let totalSamples = max(1, Int(Double(sampleRate) * totalDuration))
        var mix = [Double](repeating: 0.0, count: totalSamples)

        for note in notes {
            let startIdx = Int(note.start * Double(sampleRate))
            let len = Int(note.dur * Double(sampleRate))
            for i in 0..<len {
                let idx = startIdx + i
                guard idx >= 0 && idx < totalSamples else { continue }
                let t = Double(i) / Double(sampleRate)
                let progress = Double(i) / Double(max(1, len))
                let attack = min(1.0, t / 0.015)
                let decay = pow(1.0 - progress, 1.6)
                let wave = sin(2.0 * .pi * note.freq * t) + 0.22 * sin(4.0 * .pi * note.freq * t)
                mix[idx] += wave * attack * decay * amplitude
            }
        }

        return mix.map { sample in
            let clamped = max(-0.98, min(0.98, sample))
            return Int16(clamped * Double(Int16.max))
        }
    }

    static func makeWAVData(samples: [Int16]) -> Data {
        let numChannels: UInt16 = 1
        let bitsPerSample: UInt16 = 16
        let byteRate = UInt32(sampleRate) * UInt32(numChannels) * UInt32(bitsPerSample / 8)
        let blockAlign = numChannels * (bitsPerSample / 8)
        let dataSize = UInt32(samples.count * MemoryLayout<Int16>.size)
        let chunkSize = 36 + dataSize

        var data = Data()
        data.append(contentsOf: "RIFF".utf8)
        data.append(littleEndian: chunkSize)
        data.append(contentsOf: "WAVE".utf8)
        data.append(contentsOf: "fmt ".utf8)
        data.append(littleEndian: UInt32(16)) // PCM subchunk size
        data.append(littleEndian: UInt16(1))  // PCM format
        data.append(littleEndian: numChannels)
        data.append(littleEndian: UInt32(sampleRate))
        data.append(littleEndian: byteRate)
        data.append(littleEndian: blockAlign)
        data.append(littleEndian: bitsPerSample)
        data.append(contentsOf: "data".utf8)
        data.append(littleEndian: dataSize)

        samples.withUnsafeBufferPointer { buffer in
            if let baseAddress = buffer.baseAddress {
                let rawBytes = UnsafeRawBufferPointer(start: baseAddress, count: Int(dataSize))
                data.append(contentsOf: rawBytes)
            }
        }
        return data
    }
}

private extension Data {
    mutating func append<T: FixedWidthInteger>(littleEndian value: T) {
        var le = value.littleEndian
        Swift.withUnsafeBytes(of: &le) { bytes in
            append(contentsOf: bytes)
        }
    }
}
