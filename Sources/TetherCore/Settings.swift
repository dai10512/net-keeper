import Foundation

/// 設定（UserDefaults に保存）。SSID はリポジトリに書かず、設定画面で入れる。
public final class Settings: @unchecked Sendable {
    public static let bundleID = "com.dai10512.TetherKeeper"
    public static let intervalRange: ClosedRange<Int> = 5...300
    public static let defaultInterval = 30

    private enum Key {
        static let ssid = "ssid"
        static let interval = "intervalSeconds"
        static let paused = "paused"
        static let preventSleep = "preventSleep"
    }

    private let defaults: UserDefaults

    /// アプリと CLI が同じ設定を読むように、既定ではバンドル ID の領域を使う。
    /// アプリ自身は、自分のバンドル ID を suiteName にできない（効かない）ので `.standard` を使う。
    public init(defaults: UserDefaults? = nil) {
        if let defaults {
            self.defaults = defaults
        } else if Bundle.main.bundleIdentifier == Settings.bundleID {
            self.defaults = .standard
        } else {
            self.defaults = UserDefaults(suiteName: Settings.bundleID) ?? .standard
        }
    }

    /// つなぐ SSID。前後の空白を落とし、空なら nil。
    public var ssid: String? {
        get { Self.normalizeSSID(defaults.string(forKey: Key.ssid)) }
        set {
            if let v = Self.normalizeSSID(newValue) {
                defaults.set(v, forKey: Key.ssid)
            } else {
                defaults.removeObject(forKey: Key.ssid)
            }
        }
    }

    /// 確認の間隔（秒）。範囲外は丸める。
    public var intervalSeconds: Int {
        get {
            guard defaults.object(forKey: Key.interval) != nil else { return Self.defaultInterval }
            return Self.clampInterval(defaults.integer(forKey: Key.interval))
        }
        set { defaults.set(Self.clampInterval(newValue), forKey: Key.interval) }
    }

    public var paused: Bool {
        get { defaults.bool(forKey: Key.paused) }
        set { defaults.set(newValue, forKey: Key.paused) }
    }

    /// アプリが動いている間、Mac をスリープさせない（Insomnia の代わり）
    public var preventSleep: Bool {
        get { defaults.bool(forKey: Key.preventSleep) }
        set { defaults.set(newValue, forKey: Key.preventSleep) }
    }

    public static func normalizeSSID(_ raw: String?) -> String? {
        guard let t = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty else { return nil }
        return t
    }

    public static func clampInterval(_ v: Int) -> Int {
        min(max(v, intervalRange.lowerBound), intervalRange.upperBound)
    }
}
