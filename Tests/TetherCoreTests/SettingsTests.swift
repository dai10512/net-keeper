import Foundation
import Testing
@testable import TetherCore

func makeTestSettings() -> Settings {
    let name = "TetherKeeperTests.\(UUID().uuidString)"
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

struct SleepGuardTests {
    @Test func スリープを止めて戻せる() {
        let s = makeTestSettings()
        #expect(s.preventSleep == false)
        s.preventSleep = true
        #expect(s.preventSleep)

        let g = SleepGuard()
        #expect(g.setEnabled(true))
        #expect(g.isEnabled)
        #expect(MacSetup.sleepPreventedByAssertion())
        #expect(g.setEnabled(false))
        #expect(!g.isEnabled)
    }
}
