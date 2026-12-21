import Foundation
import Testing
@testable import TetherCore

final class FakeScanner: NetworkScanner, @unchecked Sendable {
    private let lock = NSLock()
    private var _visible: [String]?
    init(_ v: [String]?) { _visible = v }
    var visible: [String]? {
        get { lock.withLock { _visible } }
        set { lock.withLock { _visible = newValue } }
    }
    func visibleSSIDs() async -> [String]? { visible }
}

final class Flag: @unchecked Sendable {
    private let lock = NSLock()
    private var _v: Bool
    init(_ v: Bool) { _v = v }
    var value: Bool {
        get { lock.withLock { _v } }
        set { lock.withLock { _v = newValue } }
    }
}

struct HomeWiFiTests {
    let down = NetworkState(wifiPowerOn: true, wifiHasIPv4: false, hasDefaultRoute: false)

    func settings(homes: [String] = ["Home"], enabled: Bool = true) -> Settings {
        let s = makeTestSettings()
        s.ssid = "MyPhone"
        s.homeSSIDs = homes
        s.homeEnabled = enabled
        return s
    }

    func make(
        scanner: FakeScanner,
        hotspot: Flag = Flag(true),
        rejoiner: FakeRejoiner = FakeRejoiner(),
        keeper: Keeper? = nil,
        settings s: Settings? = nil,
        clock: FakeClock = FakeClock()
    ) -> HomeSwitcher {
        HomeSwitcher(
            scanner: scanner,
            onHotspot: { hotspot.value },
            rejoiner: rejoiner,
            keeper: keeper,
            log: nil,
            settings: s ?? settings(),
            now: clock.now
        )
    }

    @Test func テザリングでなければ何もしない() async {
        let r = FakeRejoiner()
        let h = make(scanner: FakeScanner(["Home"]), hotspot: Flag(false), rejoiner: r)
        #expect(await h.check() == .skipped(.notOnHotspot))
        #expect(r.calls.isEmpty)
    }

    @Test func オフなら何もしない() async {
        let r = FakeRejoiner()
        let h = make(scanner: FakeScanner(["Home"]), rejoiner: r, settings: settings(enabled: false))
        #expect(await h.check() == .skipped(.disabled))
        #expect(r.calls.isEmpty)
    }

    @Test func 未登録なら何もしない() async {
        let h = make(scanner: FakeScanner(["Home"]), settings: settings(homes: []))
        #expect(await h.check() == .skipped(.noHomeSSID))
    }

    @Test func テザリング中に家のWiFiが見えたら切り替える() async {
        let r = FakeRejoiner()
        let scan = FakeScanner(["Cafe"])
        let h = make(scanner: scan, rejoiner: r)
        #expect(await h.check() == .skipped(.notVisible))
        scan.visible = ["Cafe", "Home"]
        #expect(await h.check() == .switched(to: "Home", .ok))
        #expect(r.calls == ["Home"])
    }

    @Test func 上にある家のWiFiを選ぶ() async {
        let r = FakeRejoiner()
        let scan = FakeScanner([])
        let h = make(scanner: scan, rejoiner: r, settings: settings(homes: ["Home5G", "Home"]))
        await h.check()
        scan.visible = ["Home", "Home5G"]
        #expect(await h.check() == .switched(to: "Home5G", .ok))
    }

    @Test func 家のWiFiが見える所で自分でテザリングにしたら戻さない() async {
        let r = FakeRejoiner()
        let hot = Flag(true)
        let h = make(scanner: FakeScanner(["Home"]), hotspot: hot, rejoiner: r)
        #expect(await h.check() == .skipped(.intentional))
        #expect(await h.check() == .skipped(.intentional))
        #expect(r.calls.isEmpty)
        // テザリングを離れたら、記憶を消す
        hot.value = false
        await h.check()
        hot.value = true
        #expect(await h.check() == .skipped(.intentional))
    }

    @Test func Keeperが入れたテザリングなら自分で選んだとみなさない() async {
        let clock = FakeClock()
        let r = FakeRejoiner()
        let s = settings()
        let k = Keeper(probe: FakeProbe(down), rejoiner: FakeRejoiner(), log: nil, settings: s, now: clock.now)
        await k.check(.timer)
        let h = make(scanner: FakeScanner(["Home"]), rejoiner: r, keeper: k, settings: s, clock: clock)
        // つなぎ直した直後は見回さない
        #expect(await h.check() == .skipped(.settling))
        clock.advance(HomeSwitcher.settleSeconds)
        #expect(await h.check() == .switched(to: "Home", .ok))
    }

    @Test func 切り替える前にKeeperを止める() async {
        let clock = FakeClock()
        let s = settings()
        let kr = FakeRejoiner()
        let k = Keeper(probe: FakeProbe(down), rejoiner: kr, log: nil, settings: s, now: clock.now)
        let scan = FakeScanner([])
        let h = make(scanner: scan, keeper: k, settings: s, clock: clock)
        await h.check()
        scan.visible = ["Home"]
        await h.check()
        #expect(await k.check(.timer) == .skipped(.holding))
        #expect(kr.calls.isEmpty)
        clock.advance(HomeSwitcher.holdSeconds)
        #expect(await k.check(.timer) == .rejoined(.ok))
    }

    @Test func 失敗したら5分あける() async {
        let clock = FakeClock()
        let r = FakeRejoiner(result: .failed("x"))
        let scan = FakeScanner([])
        let h = make(scanner: scan, rejoiner: r, clock: clock)
        await h.check()
        scan.visible = ["Home"]
        #expect(await h.check() == .switched(to: "Home", .failed("x")))
        clock.advance(60)
        #expect(await h.check() == .coolingDown)
        clock.advance(HomeSwitcher.failureCooldown)
        #expect(await h.check() == .switched(to: "Home", .failed("x")))
        #expect(r.calls.count == 2)
    }

    @Test func 見回せなければ何もしない() async {
        let h = make(scanner: FakeScanner(nil))
        #expect(await h.check() == .skipped(.scanFailed))
    }

    @Test func 家のWiFiの一覧は空白と重複を除く() {
        let s = makeTestSettings()
        s.homeSSIDs = [" Home ", "", "Home", "Home5G"]
        #expect(s.homeSSIDs == ["Home", "Home5G"])
        #expect(s.homeEnabled)
    }

    @Test func 記録に家のWiFiの切り替えと書く() {
        let log = RejoinLog(url: FileManager.default.temporaryDirectory.appendingPathComponent("x.log"), timeZone: TimeZone(identifier: "UTC")!)
        let line = log.line(for: .failed("no Home here"), ssid: "Home", at: Date(timeIntervalSince1970: 0), kind: .home)
        #expect(line == "1970-01-01 00:00:00 NG  家の Wi-Fi に切り替えられなかった: no <SSID> here")
    }

    @Test func Keeperがつなぎ直している途中は見回さない() async {
        let clock = FakeClock()
        let s = settings()
        let (gate, open) = AsyncStream<Void>.makeStream()
        let kr = FakeRejoiner(gate: gate)
        let k = Keeper(probe: FakeProbe(down), rejoiner: kr, log: nil, settings: s, now: clock.now)
        let first = Task { await k.check(.timer) }
        while kr.calls.isEmpty { await Task.yield() }
        let r = FakeRejoiner()
        let h = make(scanner: FakeScanner(["Home"]), rejoiner: r, keeper: k, settings: s, clock: clock)
        // つなぎ直しの途中で経路が変わっても、「自分で選んだ」と取らない
        #expect(await h.check() == .skipped(.settling))
        open.yield()
        open.finish()
        _ = await first.value
        clock.advance(HomeSwitcher.settleSeconds)
        #expect(await h.check() == .switched(to: "Home", .ok))
    }

    @Test func テザリング中に登録したら自分で選んだとみなさない() async {
        let s = settings(homes: [])
        let r = FakeRejoiner()
        let h = make(scanner: FakeScanner(["Home"]), rejoiner: r, settings: s)
        #expect(await h.check() == .skipped(.noHomeSSID))
        s.homeSSIDs = ["Home"]
        await h.reset()
        #expect(await h.check() == .switched(to: "Home", .ok))
    }

    @Test func 切り替えたあとも少しあける() async {
        let clock = FakeClock()
        let r = FakeRejoiner()
        let scan = FakeScanner([])
        let h = make(scanner: scan, rejoiner: r, clock: clock)
        await h.check()
        scan.visible = ["Home"]
        #expect(await h.check() == .switched(to: "Home", .ok))
        #expect(await h.check() == .coolingDown)
        clock.advance(HomeSwitcher.successCooldown)
        #expect(await h.check() == .switched(to: "Home", .ok))
    }

    @Test func 切り替え中の確認は譲る() async {
        let (gate, open) = AsyncStream<Void>.makeStream()
        let r = FakeRejoiner(gate: gate)
        let scan = FakeScanner([])
        let h = make(scanner: scan, rejoiner: r)
        await h.check()
        scan.visible = ["Home"]
        let first = Task { await h.check() }
        while r.calls.isEmpty { await Task.yield() }
        #expect(await h.check() == .skipped(.busy))
        open.yield()
        open.finish()
        #expect(await first.value == .switched(to: "Home", .ok))
        #expect(r.calls.count == 1)
    }

    @Test func 止めている間も今すぐはつなぎ直す() async {
        let clock = FakeClock()
        let s = settings()
        let kr = FakeRejoiner()
        let k = Keeper(probe: FakeProbe(down), rejoiner: kr, log: nil, settings: s, now: clock.now)
        await k.hold(for: HomeSwitcher.holdSeconds)
        #expect(await k.check(.timer) == .skipped(.holding))
        #expect(await k.check(.manual) == .rejoined(.ok))
    }
}
