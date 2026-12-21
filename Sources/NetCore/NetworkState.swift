/// いまのネットワークの状態。判定に要るものだけを持つ（SSID は読まない）。
public struct NetworkState: Equatable, Sendable {
    /// Wi-Fi の電源
    public var wifiPowerOn: Bool
    /// Wi-Fi のインターフェース（en0 など）に IPv4 が付いているか
    public var wifiHasIPv4: Bool
    /// ほかの経路（有線など）を含め、外への経路があるか
    public var hasDefaultRoute: Bool

    public init(wifiPowerOn: Bool, wifiHasIPv4: Bool, hasDefaultRoute: Bool) {
        self.wifiPowerOn = wifiPowerOn
        self.wifiHasIPv4 = wifiHasIPv4
        self.hasDefaultRoute = hasDefaultRoute
    }
}
