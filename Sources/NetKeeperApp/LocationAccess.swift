import CoreLocation

/// SSID を読むための位置情報の許可。macOS は許可がないと SSID を伏せる。
/// 位置そのものは読まない（許可を求めるだけ）。
@MainActor
final class LocationAccess: NSObject, @preconcurrency CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var waiters: [CheckedContinuation<Bool, Never>] = []
    /// 許可の状態が変わったときに呼ぶ（システム設定で変えたときも来る）
    var onChange: (() -> Void)?

    override init() {
        super.init()
        manager.delegate = self
    }

    var isAuthorized: Bool {
        let s = manager.authorizationStatus
        return s == .authorizedAlways || s == .authorized
    }

    var isDenied: Bool {
        let s = manager.authorizationStatus
        return s == .denied || s == .restricted
    }

    /// 許可を求め、結果を待つ。すでに決まっていれば、すぐ返す。
    func request() async -> Bool {
        if isAuthorized { return true }
        if isDenied { return false }
        return await withCheckedContinuation { c in
            waiters.append(c)
            manager.requestWhenInUseAuthorization()
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        onChange?()
        guard manager.authorizationStatus != .notDetermined else { return }
        let ok = isAuthorized
        let ws = waiters
        waiters = []
        ws.forEach { $0.resume(returning: ok) }
    }
}
