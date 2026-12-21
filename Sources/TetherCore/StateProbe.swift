import CoreWLAN
import Darwin
import Foundation
import Network

/// いまの状態を読む。テストでは作り物に差し替える。
public protocol StateProbe: Sendable {
    func read() async -> NetworkState
}

/// Wi-Fi のインターフェース名（CoreWLAN で取れなければ en0）。
public func wifiInterfaceName() -> String {
    CWWiFiClient.shared().interface()?.interfaceName ?? "en0"
}

/// インターフェースに IPv4 が付いているか（`ipconfig getifaddr` と同じ）。
public func interfaceHasIPv4(_ name: String) -> Bool {
    interfaceIPv4(name) != nil
}

/// インターフェースの IPv4 アドレス（なければ nil）。
public func interfaceIPv4(_ name: String) -> String? {
    var head: UnsafeMutablePointer<ifaddrs>?
    guard getifaddrs(&head) == 0, let first = head else { return nil }
    defer { freeifaddrs(head) }
    var p: UnsafeMutablePointer<ifaddrs>? = first
    while let cur = p {
        if let addr = cur.pointee.ifa_addr,
           addr.pointee.sa_family == UInt8(AF_INET),
           String(cString: cur.pointee.ifa_name) == name {
            var buf = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            if getnameinfo(addr, socklen_t(addr.pointee.sa_len), &buf, socklen_t(buf.count), nil, 0, NI_NUMERICHOST) == 0 {
                let bytes = buf.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
                return String(decoding: bytes, as: UTF8.self)
            }
        }
        p = cur.pointee.ifa_next
    }
    return nil
}

/// 経路の変化を見張る。最新の経路を持ち、変わったら知らせる。
public final class PathWatcher: @unchecked Sendable {
    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "TetherKeeper.PathWatcher")
    private let lock = NSLock()
    private var latest: NWPath?
    private var waiters: [CheckedContinuation<Void, Never>] = []
    private var onChange: [String: @Sendable () -> Void] = [:]

    public init() {
        monitor.pathUpdateHandler = { [weak self] path in self?.update(path) }
        monitor.start(queue: queue)
    }

    deinit { monitor.cancel() }

    /// 経路が変わったときに呼ぶ処理（Keeper・HomeSwitcher のきっかけに使う）。
    /// `key` ごとに1つ持つ。nil を渡すと外す。
    public func setOnChange(key: String = "keeper", _ handler: (@Sendable () -> Void)?) {
        lock.withLock { onChange[key] = handler }
    }

    private func update(_ path: NWPath) {
        let (ws, handlers, changed): ([CheckedContinuation<Void, Never>], [@Sendable () -> Void], Bool) = lock.withLock {
            let changed = latest?.status != path.status
                || latest?.availableInterfaces.map(\.name) != path.availableInterfaces.map(\.name)
            latest = path
            let ws = waiters
            waiters = []
            return (ws, Array(onChange.values), changed)
        }
        ws.forEach { $0.resume() }
        if changed { handlers.forEach { $0() } }
    }

    /// 外への経路があるか。最初の通知が来ていなければ、少し待つ。
    public func hasRoute(timeout: Duration = .seconds(2)) async -> Bool {
        if let p = lock.withLock({ latest }) { return p.status == .satisfied }
        await withTaskGroup(of: Void.self) { group in
            group.addTask { await self.waitFirst() }
            group.addTask { try? await Task.sleep(for: timeout) }
            await group.next()
            group.cancelAll()
        }
        return lock.withLock { latest?.status == .satisfied }
    }

    private func waitFirst() async {
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            let resumeNow: Bool = lock.withLock {
                if latest != nil { return true }
                waiters.append(c)
                return false
            }
            if resumeNow { c.resume() }
        }
    }
}

/// 本物の状態の読み取り（Mac の中だけで完結し、外とは通信しない）。
public struct SystemStateProbe: StateProbe {
    private let paths: PathWatcher

    public init(paths: PathWatcher) {
        self.paths = paths
    }

    public func read() async -> NetworkState {
        let iface = CWWiFiClient.shared().interface()
        let name = iface?.interfaceName ?? "en0"
        return NetworkState(
            wifiPowerOn: iface?.powerOn() ?? false,
            wifiHasIPv4: interfaceHasIPv4(name),
            hasDefaultRoute: await paths.hasRoute()
        )
    }
}
