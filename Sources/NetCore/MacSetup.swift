import CoreWLAN
import Foundation
import IOKit.pwr_mgt

/// つなぎっぱなしに要る Mac 側の設定の確認結果。
public struct MacSetupReport: Equatable, Sendable {
    /// Wi-Fi の電源
    public var wifiPowerOn: Bool
    /// テザリングの SSID が「よく使うネットワーク」に入っているか（SSID 未設定・読めなければ nil）
    public var ssidSaved: Bool?
    /// いまの電源（AC・バッテリー）でのスリープまでの分。0 はスリープしない
    public var idleSleepMinutes: Int?
    /// Insomnia などのアプリがスリープを止めているか
    public var sleepPreventedByApp: Bool

    public init(wifiPowerOn: Bool, ssidSaved: Bool?, idleSleepMinutes: Int?, sleepPreventedByApp: Bool) {
        self.wifiPowerOn = wifiPowerOn
        self.ssidSaved = ssidSaved
        self.idleSleepMinutes = idleSleepMinutes
        self.sleepPreventedByApp = sleepPreventedByApp
    }

    /// スリープしない状態になっているか
    public var sleepOK: Bool { sleepPreventedByApp || idleSleepMinutes == 0 }

    /// 要確認の数
    public var issueCount: Int {
        [!wifiPowerOn, ssidSaved == false, !sleepOK].filter { $0 }.count
    }
}

/// システム設定の画面を開く URL。
public enum SystemSettingsPane: String, Sendable {
    case wifi = "x-apple.systempreferences:com.apple.wifi-settings-extension"
    case battery = "x-apple.systempreferences:com.apple.Battery-Settings.extension"
    case loginItems = "x-apple.systempreferences:com.apple.LoginItems-Settings.extension"

    public var url: URL { URL(string: rawValue)! }
}

public enum MacSetup {
    /// `networksetup -listpreferredwirelessnetworks` の出力から SSID の一覧を取り出す。
    public static func parsePreferredNetworks(_ output: String) -> [String] {
        output.split(separator: "\n", omittingEmptySubsequences: true)
            .filter { $0.hasPrefix("\t") }
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    /// `pmset -g` の出力から、いまの電源でのスリープまでの分を取り出す。
    public static func parseIdleSleepMinutes(_ output: String) -> Int? {
        for line in output.split(separator: "\n") {
            let parts = line.split(separator: " ", omittingEmptySubsequences: true)
            if parts.first == "sleep", parts.count >= 2, let v = Int(parts[1]) { return v }
        }
        return nil
    }

    /// アプリ（Insomnia など）がアイドルスリープを止めているか。
    public static func sleepPreventedByAssertion() -> Bool {
        var status: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsStatus(&status) == kIOReturnSuccess,
              let dict = status?.takeRetainedValue() as? [String: Int] else { return false }
        return (dict[kIOPMAssertPreventUserIdleSystemSleep] ?? 0) > 0
            || (dict["PreventSystemSleep"] ?? 0) > 0
    }

    /// いまの Mac の設定を読む（外とは通信しない）。
    public static func read(ssid: String?) async -> MacSetupReport {
        let iface = CWWiFiClient.shared().interface()
        let name = iface?.interfaceName ?? "en0"
        var saved: Bool?
        if let ssid, let out = try? await NetworksetupRejoiner.run(
            "/usr/sbin/networksetup", ["-listpreferredwirelessnetworks", name]
        ), out.contains("Preferred networks") {
            saved = parsePreferredNetworks(out).contains(ssid)
        }
        let pm = try? await NetworksetupRejoiner.run("/usr/bin/pmset", ["-g"])
        return MacSetupReport(
            wifiPowerOn: iface?.powerOn() ?? false,
            ssidSaved: saved,
            idleSleepMinutes: pm.flatMap(parseIdleSleepMinutes),
            sleepPreventedByApp: sleepPreventedByAssertion()
        )
    }

    /// iPhone のテザリングが配る IPv4（172.20.10.0/28）か。
    public static func isIPhoneHotspotAddress(_ ip: String?) -> Bool {
        guard let ip else { return false }
        let p = ip.split(separator: ".").compactMap { Int($0) }
        return p.count == 4 && p[0] == 172 && p[1] == 20 && p[2] == 10 && (0...15).contains(p[3])
    }

    /// 今の Wi-Fi が iPhone のテザリングか（IP で見る。許可は要らない）。
    public static func onIPhoneHotspot() -> Bool {
        isIPhoneHotspotAddress(interfaceIPv4(wifiInterfaceName()))
    }

    /// 今つないでいる SSID。位置情報の許可がないと nil（macOS が伏せる）。
    public static func currentSSID() -> String? {
        normalizedSSID(CWWiFiClient.shared().interface()?.ssid())
    }

    /// よく使うネットワークの一覧（許可は要らない）。
    public static func preferredNetworks() async -> [String] {
        guard let out = try? await NetworksetupRejoiner.run(
            "/usr/sbin/networksetup", ["-listpreferredwirelessnetworks", wifiInterfaceName()]
        ) else { return [] }
        return parsePreferredNetworks(out)
    }

    private static func normalizedSSID(_ s: String?) -> String? {
        Settings.normalizeSSID(s)
    }

    /// Wi-Fi の電源を入れる。
    public static func turnWiFiOn() throws {
        try CWWiFiClient.shared().interface()?.setPower(true)
    }
}
