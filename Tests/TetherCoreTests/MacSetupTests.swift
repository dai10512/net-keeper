import Testing
@testable import TetherCore

struct MacSetupTests {
    @Test func よく使うネットワークを取り出す() {
        let out = "Preferred networks on en0:\n\tMyPhone\n\tHome Wi-Fi \n"
        #expect(MacSetup.parsePreferredNetworks(out) == ["MyPhone", "Home Wi-Fi"])
        #expect(MacSetup.parsePreferredNetworks("Preferred networks on en0:\n").isEmpty)
    }

    @Test func スリープまでの分を取り出す() {
        let ac = "System-wide power settings:\nCurrently in use:\n standby              1\n sleep                0 (sleep prevented by Insomnia)\n displaysleep         10\n"
        #expect(MacSetup.parseIdleSleepMinutes(ac) == 0)
        let batt = "Currently in use:\n displaysleep         2\n sleep                1\n"
        #expect(MacSetup.parseIdleSleepMinutes(batt) == 1)
        #expect(MacSetup.parseIdleSleepMinutes("") == nil)
    }

    @Test func iPhoneのテザリングのIPか() {
        #expect(MacSetup.isIPhoneHotspotAddress("172.20.10.2"))
        #expect(MacSetup.isIPhoneHotspotAddress("172.20.10.15"))
        #expect(!MacSetup.isIPhoneHotspotAddress("172.20.10.16"))
        #expect(!MacSetup.isIPhoneHotspotAddress("192.168.1.10"))
        #expect(!MacSetup.isIPhoneHotspotAddress(nil))
    }

    @Test func 要確認の数() {
        let ok = MacSetupReport(wifiPowerOn: true, ssidSaved: true, idleSleepMinutes: 1, sleepPreventedByApp: true)
        #expect(ok.issueCount == 0)
        let ng = MacSetupReport(wifiPowerOn: false, ssidSaved: false, idleSleepMinutes: 1, sleepPreventedByApp: false)
        #expect(ng.issueCount == 3)
        // SSID 未設定（nil）は数えない
        let unknown = MacSetupReport(wifiPowerOn: true, ssidSaved: nil, idleSleepMinutes: 0, sleepPreventedByApp: false)
        #expect(unknown.issueCount == 0)
    }
}
