import Foundation
import Testing
@testable import TetherCore

struct RejoinLogTests {
    func tempURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("TetherKeeperTests-\(UUID().uuidString)")
            .appendingPathComponent("TetherKeeper.log")
    }

    let date = Date(timeIntervalSince1970: 1_797_400_000) // 固定の時刻
    let utc = TimeZone(identifier: "UTC")!

    @Test func 一行の形() {
        let log = RejoinLog(url: tempURL(), timeZone: utc)
        #expect(log.line(for: .ok, ssid: "MyPhone", at: date) == "2026-12-16 05:46:40 OK  つなぎ直した")
        #expect(log.line(for: .failed("Error: -3900"), ssid: "MyPhone", at: date)
            == "2026-12-16 05:46:40 NG  つなげなかった: Error: -3900")
    }

    @Test func SSIDを書かない() throws {
        let url = tempURL()
        let log = RejoinLog(url: url, timeZone: utc)
        log.record(.failed("Could not find network MyPhone.\n"), ssid: "MyPhone", at: date)
        log.record(.ok, ssid: "MyPhone", at: date)
        let text = try String(contentsOf: url, encoding: .utf8)
        #expect(!text.contains("MyPhone"))
        #expect(text.contains("Could not find network <SSID>."))
        #expect(text.split(separator: "\n").count == 2)
    }

    @Test func 上限を超えたら1世代だけ残して切り替える() throws {
        let url = tempURL()
        let log = RejoinLog(url: url, maxBytes: 100, timeZone: utc)
        for _ in 0..<4 { log.record(.ok, ssid: "x", at: date) } // 1行 約40バイト → 3行目で100超え
        let old = url.appendingPathExtension("1")
        #expect(FileManager.default.fileExists(atPath: old.path))
        let current = try String(contentsOf: url, encoding: .utf8)
        #expect(current.split(separator: "\n").count == 1)

        for _ in 0..<4 { log.record(.ok, ssid: "x", at: date) }
        let dir = try FileManager.default.contentsOfDirectory(atPath: url.deletingLastPathComponent().path)
        #expect(Set(dir) == ["TetherKeeper.log", "TetherKeeper.log.1"]) // .2 は作らない
    }
}
