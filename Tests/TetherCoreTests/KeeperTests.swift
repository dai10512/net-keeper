import Foundation
import Testing
@testable import TetherCore

/// 決まった状態を返す作り物。
final class FakeProbe: StateProbe, @unchecked Sendable {
    private let lock = NSLock()
    private var _state: NetworkState
    init(_ s: NetworkState) { _state = s }
    var state: NetworkState {
        get { lock.withLock { _state } }
        set { lock.withLock { _state = newValue } }
    }
    func read() async -> NetworkState { state }
}

/// 呼ばれた回数を数える作り物。`gate` を渡すと、開けるまで終わらない。
final class FakeRejoiner: Rejoiner, @unchecked Sendable {
    private let lock = NSLock()
    private var _calls: [String] = []
    let result: RejoinResult
    let gate: AsyncStream<Void>?
    init(result: RejoinResult = .ok, gate: AsyncStream<Void>? = nil) {
        self.result = result
        self.gate = gate
    }
    var calls: [String] { lock.withLock { _calls } }
    func rejoin(ssid: String) async -> RejoinResult {
        lock.withLock { _calls.append(ssid) }
        if let gate { for await _ in gate { break } }
        return result
    }
}

final class FakeClock: @unchecked Sendable {
    private let lock = NSLock()
    private var t = Date(timeIntervalSince1970: 0)
    func now() -> Date { lock.withLock { t } }
    func advance(_ s: TimeInterval) { lock.withLock { t += s } }
}

struct KeeperTests {
    let connected = NetworkState(wifiPowerOn: true, wifiHasIPv4: true, hasDefaultRoute: true)
    let down = NetworkState(wifiPowerOn: true, wifiHasIPv4: false, hasDefaultRoute: false)

    func settings(ssid: String? = "MyPhone", paused: Bool = false) -> Settings {
        let s = makeTestSettings()
        s.ssid = ssid
        s.paused = paused
        return s
    }

    @Test func つながっていれば呼ばない() async {
        let r = FakeRejoiner()
        let k = Keeper(probe: FakeProbe(connected), rejoiner: r, log: nil, settings: settings())
        #expect(await k.check(.timer) == .skipped(.wifiConnected))
        #expect(r.calls.isEmpty)
        #expect(await k.snapshot.status == .connected)
    }

    @Test func 切れていれば1回だけ呼ぶ() async {
        let r = FakeRejoiner()
        let clock = FakeClock()
        let k = Keeper(probe: FakeProbe(down), rejoiner: r, log: nil, settings: settings(), now: clock.now)
        #expect(await k.check(.timer) == .rejoined(.ok))
        #expect(r.calls == ["MyPhone"])
        let snap = await k.snapshot
        #expect(snap.status == .connected)
        #expect(snap.lastRejoinAt == clock.now())
    }

    @Test func 連続のきっかけでも30秒あける() async {
        let r = FakeRejoiner(result: .failed("Could not find network"))
        let clock = FakeClock()
        let k = Keeper(probe: FakeProbe(down), rejoiner: r, log: nil, settings: settings(), now: clock.now)
        #expect(await k.check(.timer) == .rejoined(.failed("Could not find network")))
        #expect(await k.snapshot.status == .failed)
        clock.advance(10)
        #expect(await k.check(.pathChange) == .coolingDown)
        clock.advance(10)
        #expect(await k.check(.wake) == .coolingDown)
        #expect(r.calls.count == 1)
        clock.advance(10)
        #expect(await k.check(.timer) == .rejoined(.failed("Could not find network")))
        #expect(r.calls.count == 2)
    }

    @Test func あきは確認の間隔に合わせる() async {
        let r = FakeRejoiner(result: .failed("x"))
        let clock = FakeClock()
        let s = settings()
        s.intervalSeconds = 15
        let k = Keeper(probe: FakeProbe(down), rejoiner: r, log: nil, settings: s, now: clock.now)
        await k.check(.timer)
        clock.advance(14)
        #expect(await k.check(.timer) == .coolingDown)
        clock.advance(1)
        #expect(await k.check(.timer) == .rejoined(.failed("x")))
        #expect(r.calls.count == 2)
    }

    @Test func 今すぐはあきを待たない() async {
        let r = FakeRejoiner(result: .failed("x"))
        let clock = FakeClock()
        let k = Keeper(probe: FakeProbe(down), rejoiner: r, log: nil, settings: settings(), now: clock.now)
        await k.check(.timer)
        clock.advance(1)
        #expect(await k.check(.manual) == .rejoined(.failed("x")))
        #expect(r.calls.count == 2)
    }

    @Test func 一時停止中は呼ばない() async {
        let r = FakeRejoiner()
        let k = Keeper(probe: FakeProbe(down), rejoiner: r, log: nil, settings: settings(paused: true))
        #expect(await k.check(.manual) == .skipped(.paused))
        #expect(r.calls.isEmpty)
        #expect(await k.snapshot.status == .paused)
    }

    @Test func SSID未設定なら呼ばない() async {
        let r = FakeRejoiner()
        let k = Keeper(probe: FakeProbe(down), rejoiner: r, log: nil, settings: settings(ssid: nil))
        #expect(await k.check(.timer) == .skipped(.ssidNotSet))
        #expect(r.calls.isEmpty)
    }

    @Test func つなぎ直し中のきっかけは譲る() async {
        let (gate, open) = AsyncStream<Void>.makeStream()
        let r = FakeRejoiner(gate: gate)
        let k = Keeper(probe: FakeProbe(down), rejoiner: r, log: nil, settings: settings())
        let first = Task { await k.check(.timer) }
        // 1回目が rejoin の中で止まるまで待つ
        while r.calls.isEmpty { await Task.yield() }
        #expect(await k.snapshot.status == .rejoining)
        #expect(await k.check(.manual) == .busy)
        open.yield()
        open.finish()
        #expect(await first.value == .rejoined(.ok))
        #expect(r.calls.count == 1)
    }

    @Test func つなぎ直したら記録に残る() async throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("TetherKeeperTests-\(UUID().uuidString)/TetherKeeper.log")
        let k = Keeper(probe: FakeProbe(down), rejoiner: FakeRejoiner(), log: RejoinLog(url: url), settings: settings())
        await k.check(.timer)
        let text = try String(contentsOf: url, encoding: .utf8)
        #expect(text.contains("OK  つなぎ直した"))
        #expect(!text.contains("MyPhone"))
    }

    @Test func 確認だけでは記録しない() async {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("TetherKeeperTests-\(UUID().uuidString)/TetherKeeper.log")
        let k = Keeper(probe: FakeProbe(connected), rejoiner: FakeRejoiner(), log: RejoinLog(url: url), settings: settings())
        await k.check(.timer)
        #expect(!FileManager.default.fileExists(atPath: url.path))
    }
}
