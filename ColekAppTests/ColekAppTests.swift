import XCTest
@testable import ColekApp

final class ColekAppTests: XCTestCase {
    func testRoomCodeNormalizationStripsUnsafeChars() {
        let normalized = RoomConfig.normalizeCode("  Colek App! #123 ")
        XCTAssertEqual(normalized, "colekapp123")
    }

    func testRoomConfigTopicsAndWebSocketURL() {
        let config = RoomConfig(
            roomCode: "Sayang-9988",
            displayName: "Bubu",
            serverURL: "https://ntfy.sh/",
            backgroundKeeperEnabled: true
        )

        XCTAssertTrue(config.isValid)
        XCTAssertEqual(config.pokeTopic, "colekapp-sayang-9988-poke")
        XCTAssertEqual(config.statusTopic, "colekapp-sayang-9988-status")
        XCTAssertEqual(
            config.pokeWebSocketURL?.absoluteString,
            "wss://ntfy.sh/colekapp-sayang-9988-poke/ws?since=10m"
        )
    }

    func testPayloadRoundTrip() throws {
        let payload = ColekPayload(
            id: "msg-123",
            kind: .urgent,
            sender: "android",
            senderName: "Arkan",
            text: "Buka WA dong!",
            timestamp: 1_700_000_000
        )

        let data = try JSONEncoder().encode(payload)
        let decoded = try JSONDecoder().decode(ColekPayload.self, from: data)
        XCTAssertEqual(decoded, payload)
        XCTAssertTrue(decoded.isFromAndroid)
    }

    func testToneGeneratorProducesValidRIFFWaveHeader() {
        let samples = ToneGenerator.makeNormalChimeSamples()
        let wavData = ToneGenerator.makeWAVData(samples: samples)

        XCTAssertGreaterThan(wavData.count, 44)
        XCTAssertEqual(String(data: wavData.subdata(in: 0..<4), encoding: .ascii), "RIFF")
        XCTAssertEqual(String(data: wavData.subdata(in: 8..<12), encoding: .ascii), "WAVE")
    }
}
