/// 判定の結果。
public enum Decision: Equatable, Sendable {
    /// 何もしない（理由つき）
    case skip(Reason)
    /// テザリングにつなぎ直す
    case rejoin

    public enum Reason: String, Equatable, Sendable {
        case paused = "一時停止中"
        case ssidNotSet = "SSID が未設定"
        case wifiOff = "Wi-Fi がオフ"
        case wifiConnected = "Wi-Fi に IP が付いている"
        case otherRoute = "ほかの経路でつながっている"
        case holding = "家の Wi-Fi に切り替え中"
    }
}

/// 状態から、何をするかを決める。純粋な関数。
///
/// 順番は元のスクリプト（hotspot-rejoin.sh）と同じ：
/// 一時停止 → SSID 未設定 → Wi-Fi オフ → IP あり → 経路あり → つなぎ直し
public func decide(_ s: NetworkState, paused: Bool, ssid: String?) -> Decision {
    if paused { return .skip(.paused) }
    guard let ssid, !ssid.isEmpty else { return .skip(.ssidNotSet) }
    if !s.wifiPowerOn { return .skip(.wifiOff) }
    if s.wifiHasIPv4 { return .skip(.wifiConnected) }
    if s.hasDefaultRoute { return .skip(.otherRoute) }
    return .rejoin
}
