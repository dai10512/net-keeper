import AppKit
import CoreWLAN
import Foundation

/// 近くに見えている Wi-Fi の名前を読む部品。読めなければ nil。
public protocol NetworkScanner: Sendable {
    func visibleSSIDs() async -> [String]?
}

/// CoreWLAN で見回す。SSID は位置情報の許可がないと読めない。
public struct CoreWLANScanner: NetworkScanner {
    public init() {}
    public func visibleSSIDs() async -> [String]? {
        guard let iface = CWWiFiClient.shared().interface(),
              let found = try? iface.scanForNetworks(withSSID: nil) else { return nil }
        return found.compactMap { Settings.normalizeSSID($0.ssid) }
    }
}

/// 家の Wi-Fi に戻る機能の、1回の確認の結果。
public enum HomeOutcome: Equatable, Sendable {
    case skipped(Reason)
    /// 切り替えに失敗した直後なので、あけている
    case coolingDown
    case switched(to: String, RejoinResult)

    public enum Reason: String, Sendable {
        case notOnHotspot = "テザリングではない"
        case disabled = "オフにしている"
        case noHomeSSID = "家の Wi-Fi が未登録"
        case settling = "つなぎ直した直後"
        case scanFailed = "近くの Wi-Fi を読めない"
        case intentional = "家の Wi-Fi が見える所で、自分でテザリングにした"
        case notVisible = "家の Wi-Fi が見えない"
    }
}

/// テザリング中に家の Wi-Fi が見えたら、家の Wi-Fi に切り替える。
/// Keeper と取り合わないよう、切り替える前に Keeper を止め、Keeper がつなぎ直した直後は見回さない。
public actor HomeSwitcher {
    private let scanner: any NetworkScanner
    private let onHotspot: @Sendable () async -> Bool
    private let rejoiner: any Rejoiner
    private let keeper: Keeper?
    private let log: RejoinLog?
    private let settings: Settings
    private let now: @Sendable () -> Date

    /// 失敗したあと、次に試すまでのあき
    public static let failureCooldown: TimeInterval = 300
    /// Keeper がつなぎ直してから、見回すまでのあき（見回しで回線が揺れないように）
    public static let settleSeconds: TimeInterval = 30
    /// Keeper がこの時間内につなぎ直したなら、「自分でテザリングにした」とはみなさない
    public static let keeperJoinWindow: TimeInterval = 180
    /// 切り替えの間、Keeper を止めておく秒数
    public static let holdSeconds: TimeInterval = 30
    /// 見回しの間隔
    public static let intervalSeconds = 60

    private var wasOnHotspot = false
    private var intentional = false
    private var cooldownUntil: Date?
    private var loopTask: Task<Void, Never>?

    public private(set) var lastOutcome: HomeOutcome?
    private var onChange: (@Sendable (HomeOutcome) -> Void)?

    /// 確認のたびに結果を渡す（UI の表示用）。
    public func setOnChange(_ handler: (@Sendable (HomeOutcome) -> Void)?) {
        onChange = handler
    }

    public init(
        scanner: any NetworkScanner,
        onHotspot: @escaping @Sendable () async -> Bool,
        rejoiner: any Rejoiner,
        keeper: Keeper?,
        log: RejoinLog?,
        settings: Settings,
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.scanner = scanner
        self.onHotspot = onHotspot
        self.rejoiner = rejoiner
        self.keeper = keeper
        self.log = log
        self.settings = settings
        self.now = now
    }

    @discardableResult
    public func check() async -> HomeOutcome {
        let outcome = await evaluate()
        lastOutcome = outcome
        onChange?(outcome)
        return outcome
    }

    private func evaluate() async -> HomeOutcome {
        guard await onHotspot() else {
            wasOnHotspot = false
            intentional = false
            return .skipped(.notOnHotspot)
        }
        guard settings.homeEnabled else { return .skipped(.disabled) }
        let homes = settings.homeSSIDs
        guard !homes.isEmpty else { return .skipped(.noHomeSSID) }
        if let c = cooldownUntil, now() < c { return .coolingDown }

        let keeperJoinedAt = await keeper?.snapshot.lastRejoinAt
        let sinceKeeper = keeperJoinedAt.map { now().timeIntervalSince($0) }
        if let s = sinceKeeper, s < Self.settleSeconds { return .skipped(.settling) }

        guard let visible = await scanner.visibleSSIDs() else { return .skipped(.scanFailed) }
        let target = homes.first(where: visible.contains)

        let justJoined = !wasOnHotspot
        wasOnHotspot = true
        if justJoined, target != nil {
            // 家の Wi-Fi が見えているのにテザリングにいる。Keeper が入れたのでなければ、自分で選んだとみなす
            let byKeeper = sinceKeeper.map { $0 < Self.keeperJoinWindow } ?? false
            if !byKeeper { intentional = true }
        }
        if intentional { return .skipped(.intentional) }
        guard let target else { return .skipped(.notVisible) }

        await keeper?.hold(for: Self.holdSeconds)
        let result = await rejoiner.rejoin(ssid: target)
        log?.record(result, ssid: target, at: now(), kind: .home)
        if result != .ok { cooldownUntil = now().addingTimeInterval(Self.failureCooldown) }
        return .switched(to: target, result)
    }

    /// オンにし直したとき・登録を変えたときに、「自分で選んだ」の記憶と、失敗のあきを消す。
    public func reset() {
        intentional = false
        cooldownUntil = nil
    }

    // MARK: - きっかけ

    public func start(paths: PathWatcher? = nil) {
        guard loopTask == nil else { return }
        loopTask = Task {
            while !Task.isCancelled {
                await self.check()
                try? await Task.sleep(for: .seconds(Self.intervalSeconds))
            }
        }
        paths?.setOnChange(key: "home") { [weak self] in
            guard let self else { return }
            Task { await self.check() }
        }
    }

    public func stop(paths: PathWatcher? = nil) {
        loopTask?.cancel()
        loopTask = nil
        paths?.setOnChange(key: "home", nil)
    }
}
