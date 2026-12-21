import AppKit
import Foundation

/// UI に見せる状態。
public enum KeeperStatus: Equatable, Sendable {
    /// ✅ つながっている
    case connected
    /// 🟡 つなぎ直し中
    case rejoining
    /// ❌ つなげなかった
    case failed
    /// ⏸️ 止めている（一時停止・SSID 未設定・Wi-Fi オフ）
    case paused

    public var symbol: String {
        switch self {
        case .connected: "✅"
        case .rejoining: "🟡"
        case .failed: "❌"
        case .paused: "⏸️"
        }
    }
}

/// 確認のきっかけ。
public enum Trigger: String, Sendable {
    case timer, pathChange, wake, manual
}

/// 1回の確認の結果。
public enum CheckOutcome: Equatable, Sendable {
    case skipped(Decision.Reason)
    /// つなぎ直した直後なので、あけている
    case coolingDown
    /// ほかの確認がつなぎ直し中
    case busy
    case rejoined(RejoinResult)
}

public struct KeeperSnapshot: Equatable, Sendable {
    public var status: KeeperStatus
    public var lastRejoinAt: Date?
    public var lastOutcome: CheckOutcome?

    public init(status: KeeperStatus, lastRejoinAt: Date? = nil, lastOutcome: CheckOutcome? = nil) {
        self.status = status
        self.lastRejoinAt = lastRejoinAt
        self.lastOutcome = lastOutcome
    }
}

/// 見張り役。読む → 判定 → つなぎ直す、を同時に2回走らせない。
public actor Keeper {
    private let probe: any StateProbe
    private let rejoiner: any Rejoiner
    private let log: RejoinLog?
    private let settings: Settings
    private let minRejoinGap: TimeInterval?
    private let now: @Sendable () -> Date

    private var rejoining = false
    private var lastAttemptAt: Date?
    /// この時刻まで、つなぎ直さない（家の Wi-Fi に切り替えている間、一瞬切れても取り合わないため）
    private var holdUntil: Date?
    private var onChange: (@Sendable (KeeperSnapshot) -> Void)?
    private var loopTask: Task<Void, Never>?
    private var wakeObserver: NSObjectProtocol?

    public private(set) var snapshot = KeeperSnapshot(status: .paused, lastRejoinAt: nil, lastOutcome: nil)

    public init(
        probe: any StateProbe,
        rejoiner: any Rejoiner,
        log: RejoinLog?,
        settings: Settings,
        minRejoinGap: TimeInterval? = nil,
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.probe = probe
        self.rejoiner = rejoiner
        self.log = log
        self.settings = settings
        self.minRejoinGap = minRejoinGap
        self.now = now
    }

    public func setOnChange(_ handler: (@Sendable (KeeperSnapshot) -> Void)?) {
        onChange = handler
        handler?(snapshot)
    }

    /// しばらくつなぎ直さない。家の Wi-Fi への切り替えの前に呼ぶ。
    public func hold(for seconds: TimeInterval) {
        holdUntil = now().addingTimeInterval(seconds)
    }

    /// 今つなぎ直している最中か。家の Wi-Fi 側が、つなぎ直しの途中を「自分で選んだ」と取らないために見る。
    public var isRejoining: Bool { rejoining }

    /// 最後につなぎ直しを始めた時刻（終わる前から入る）。
    public var lastAttemptStartedAt: Date? { lastAttemptAt }

    private func isHeld() -> Bool {
        guard let h = holdUntil else { return false }
        if now() < h { return true }
        holdUntil = nil
        return false
    }

    /// 1回確認する。「今すぐ」（manual）だけは、つなぎ直した直後のあきと、家の Wi-Fi への切り替え中の停止を待たない。
    @discardableResult
    public func check(_ trigger: Trigger) async -> CheckOutcome {
        if rejoining { return .busy }
        if trigger != .manual, isHeld() {
            // 何もしていないので、表示（状態）は変えない
            publish(status: snapshot.status, outcome: .skipped(.holding))
            return .skipped(.holding)
        }
        let ssid = settings.ssid
        let state = await probe.read()
        // 読んでいる間に別の確認がつなぎ直しを始めていたら、譲る
        if rejoining { return .busy }
        // 読んでいる間に家の Wi-Fi への切り替えが始まっていたら、譲る
        if trigger != .manual, isHeld() {
            publish(status: snapshot.status, outcome: .skipped(.holding))
            return .skipped(.holding)
        }

        switch decide(state, paused: settings.paused, ssid: ssid) {
        case .skip(let reason):
            let status: KeeperStatus = switch reason {
            case .wifiConnected, .otherRoute: .connected
            case .holding: .rejoining
            case .paused, .ssidNotSet, .wifiOff: .paused
            }
            publish(status: status, outcome: .skipped(reason))
            return .skipped(reason)

        case .rejoin:
            guard let ssid else { return .skipped(.ssidNotSet) }
            if trigger != .manual, let last = lastAttemptAt, now().timeIntervalSince(last) < (minRejoinGap ?? TimeInterval(settings.intervalSeconds)) {
                publish(status: snapshot.status, outcome: .coolingDown)
                return .coolingDown
            }
            rejoining = true
            lastAttemptAt = now()
            publish(status: .rejoining, outcome: nil)
            let result = await rejoiner.rejoin(ssid: ssid)
            rejoining = false
            let at = now()
            log?.record(result, ssid: ssid, at: at)
            snapshot.lastRejoinAt = at
            let outcome = CheckOutcome.rejoined(result)
            publish(status: result == .ok ? .connected : .failed, outcome: outcome)
            return outcome
        }
    }

    private func publish(status: KeeperStatus, outcome: CheckOutcome?) {
        snapshot.status = status
        snapshot.lastOutcome = outcome
        onChange?(snapshot)
    }

    // MARK: - きっかけ（間隔・経路の変化・スリープ復帰）

    /// 見張りを始める。`paths` を渡すと、経路が変わった瞬間にも確認する。
    public func start(paths: PathWatcher? = nil) {
        guard loopTask == nil else { return }
        loopTask = Task { [settings] in
            while !Task.isCancelled {
                await self.check(.timer)
                // 間隔を変えたらすぐ効くように、1秒ずつ待って毎回設定を見る
                let started = ContinuousClock.now
                while !Task.isCancelled, ContinuousClock.now - started < .seconds(settings.intervalSeconds) {
                    try? await Task.sleep(for: .seconds(1))
                }
            }
        }
        paths?.setOnChange { [weak self] in
            guard let self else { return }
            Task { await self.check(.pathChange) }
        }
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: nil
        ) { [weak self] _ in
            guard let self else { return }
            Task { await self.check(.wake) }
        }
    }

    public func stop(paths: PathWatcher? = nil) {
        loopTask?.cancel()
        loopTask = nil
        paths?.setOnChange(nil)
        if let o = wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(o)
            wakeObserver = nil
        }
    }
}
