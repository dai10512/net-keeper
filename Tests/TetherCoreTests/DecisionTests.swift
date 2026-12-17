import Testing
@testable import TetherCore

struct DecisionTests {
    let off = NetworkState(wifiPowerOn: false, wifiHasIPv4: false, hasDefaultRoute: false)
    let down = NetworkState(wifiPowerOn: true, wifiHasIPv4: false, hasDefaultRoute: false)

    @Test func 一時停止がいちばん先() {
        #expect(decide(down, paused: true, ssid: "x") == .skip(.paused))
        #expect(decide(down, paused: true, ssid: nil) == .skip(.paused))
    }

    @Test func SSIDがなければ何もしない() {
        #expect(decide(down, paused: false, ssid: nil) == .skip(.ssidNotSet))
        #expect(decide(down, paused: false, ssid: "") == .skip(.ssidNotSet))
    }

    @Test func WiFiオフなら何もしない() {
        #expect(decide(off, paused: false, ssid: "x") == .skip(.wifiOff))
    }

    @Test func IPがあれば何もしない() {
        let s = NetworkState(wifiPowerOn: true, wifiHasIPv4: true, hasDefaultRoute: true)
        #expect(decide(s, paused: false, ssid: "x") == .skip(.wifiConnected))
    }

    @Test func ほかの経路があれば何もしない() {
        let s = NetworkState(wifiPowerOn: true, wifiHasIPv4: false, hasDefaultRoute: true)
        #expect(decide(s, paused: false, ssid: "x") == .skip(.otherRoute))
    }

    @Test func どれでもなければつなぎ直す() {
        #expect(decide(down, paused: false, ssid: "x") == .rejoin)
    }
}
