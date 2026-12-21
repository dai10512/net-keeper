import Foundation
import Testing
@testable import NetCore

func makeTestSettings() -> Settings {
    let name = "NetKeeperTests.\(UUID().uuidString)"
    let d = UserDefaults(suiteName: name)!
    d.removePersistentDomain(forName: name)
    return Settings(defaults: d)
}

struct SettingsTests {
    @Test func 間隔の既定は30秒() {
        #expect(makeTestSettings().intervalSeconds == 30)
    }

    @Test func 間隔の範囲外は丸める() {
        let s = makeTestSettings()
        s.intervalSeconds = 1
        #expect(s.intervalSeconds == 5)
        s.intervalSeconds = 17
        #expect(s.intervalSeconds == 17) // 1秒単位
        s.intervalSeconds = 1000
        #expect(s.intervalSeconds == 300)
        s.intervalSeconds = 60
        #expect(s.intervalSeconds == 60)
    }

    @Test func SSIDの前後の空白を落とす() {
        let s = makeTestSettings()
        s.ssid = "  MyPhone \n"
        #expect(s.ssid == "MyPhone")
        s.ssid = "   "
        #expect(s.ssid == nil)
    }

    @Test func 一時停止を保存できる() {
        let s = makeTestSettings()
        #expect(s.paused == false)
        s.paused = true
        #expect(s.paused == true)
    }
}

struct SettingsMigrationTests {
    @Test func 前の名前の設定を空の項目にだけ写す() {
        let s = makeTestSettings()
        s.intervalSeconds = 45
        let copied = s.migrateFromLegacy(["ssid": "OldPhone", "intervalSeconds": 15, "関係ない": 1])
        #expect(copied == 1)
        #expect(s.ssid == "OldPhone")
        #expect(s.intervalSeconds == 45) // すでに入っている値は変えない
        #expect(s.migrateFromLegacy(["ssid": "Other"]) == 0)
        #expect(s.ssid == "OldPhone")
    }
}
