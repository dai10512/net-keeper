import AppKit
import Observation
import ServiceManagement
import NetCore

/// Keeper の状態を UI に渡し、設定の変更を Keeper に伝える。
@MainActor
@Observable
final class AppModel {
    private(set) var snapshot = KeeperSnapshot(status: .paused, lastRejoinAt: nil, lastOutcome: nil)
    private(set) var loginItemError: String?

    var ssid: String {
        didSet {
            settings.ssid = ssid
            checkNow()
            refreshSetup()
        }
    }

    var intervalSeconds: Int {
        didSet {
            let clamped = Settings.clampInterval(intervalSeconds)
            if clamped != intervalSeconds { intervalSeconds = clamped; return }
            settings.intervalSeconds = clamped
        }
    }

    var paused: Bool {
        didSet {
            settings.paused = paused
            checkNow()
        }
    }

    /// 🏠 家の Wi-Fi に戻る
    var homeEnabled: Bool {
        didSet {
            settings.homeEnabled = homeEnabled
            checkPermissions()
            checkHomeNow(reset: true)
        }
    }

    /// 戻りたい家の Wi-Fi（上ほど優先）
    var homeSSIDs: [String] {
        didSet {
            settings.homeSSIDs = homeSSIDs
            let normalized = settings.homeSSIDs
            if normalized != homeSSIDs { homeSSIDs = normalized; return }
            checkPermissions()
            checkHomeNow(reset: true)
        }
    }

    private(set) var homeOutcome: HomeOutcome?

    var launchAtLogin: Bool {
        get {
            access(keyPath: \.launchAtLogin)
            return SMAppService.mainApp.status == .enabled
        }
        set {
            withMutation(keyPath: \.launchAtLogin) {
                do {
                    if newValue {
                        try SMAppService.mainApp.register()
                    } else {
                        try SMAppService.mainApp.unregister()
                    }
                    loginItemError = nil
                } catch {
                    loginItemError = error.localizedDescription
                }
            }
        }
    }

    let logURL: URL
    private let settings: Settings
    private let keeper: Keeper
    private let home: HomeSwitcher
    private let paths: PathWatcher

    init() {
        let settings = Settings()
        settings.migrateFromLegacy()
        let paths = PathWatcher()
        let log = RejoinLog()
        self.settings = settings
        self.paths = paths
        self.logURL = log.url
        self.ssid = settings.ssid ?? ""
        self.intervalSeconds = settings.intervalSeconds
        self.paused = settings.paused
        self.homeEnabled = settings.homeEnabled
        self.homeSSIDs = settings.homeSSIDs
        let keeper = Keeper(
            probe: SystemStateProbe(paths: paths),
            rejoiner: NetworksetupRejoiner(),
            log: log,
            settings: settings
        )
        self.keeper = keeper
        self.home = HomeSwitcher(
            scanner: CoreWLANScanner(),
            onHotspot: { MacSetup.onIPhoneHotspot() },
            rejoiner: NetworksetupRejoiner(),
            keeper: keeper,
            log: log,
            settings: settings
        )
        Task { [weak self, keeper, home, paths] in
            await keeper.setOnChange { [weak self] snap in
                Task { @MainActor in self?.snapshot = snap }
            }
            await keeper.start(paths: paths)
            await home.setOnChange { [weak self] outcome in
                Task { @MainActor in self?.homeOutcome = outcome }
            }
            await home.start(paths: paths)
        }
        location.onChange = { [weak self] in self?.checkPermissions() }
        notifier.onOpen = { [weak self] in self?.openLocationSettings() }
        checkPermissions()
        // 許可がないままのときに、1日おきに知らせ直すための見回り
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.checkPermissions() }
        }
        refreshSetup()
    }

    // MARK: - 許可の確認と通知

    private let notifier = PermissionNotifier()
    private var permissionTimer: Timer?
    /// 位置情報の許可が要るのに、ない（メニューと設定の警告に使う）
    private(set) var locationMissing = false

    /// 位置情報の許可が要る使い方なのに許可がなければ、通知で知らせる。
    /// まだ聞いていなければ、先に macOS の許可のダイアログを出す。
    func checkPermissions() {
        let needed = PermissionNotice.locationNeeded(homeEnabled: homeEnabled, homeSSIDs: homeSSIDs)
        guard needed else { locationMissing = false; return }
        if !location.isAuthorized, !location.isDenied {
            // 結果は location.onChange から、もう一度ここに来る
            Task { _ = await location.request() }
            return
        }
        locationMissing = location.isDenied
        if !locationMissing { settings.locationNoticeAt = nil; return }
        let now = Date()
        guard PermissionNotice.shouldNotify(missing: true, lastNotifiedAt: settings.locationNoticeAt, now: now) else { return }
        settings.locationNoticeAt = now
        notifier.notifyLocationMissing()
    }

    // MARK: - Mac の設定の確認

    private(set) var setup: MacSetupReport?
    private(set) var setupError: String?

    func refreshSetup() {
        checkPermissions()
        let ssid = Settings.normalizeSSID(ssid)
        Task {
            let report = await MacSetup.read(ssid: ssid)
            self.setup = report
        }
    }

    // MARK: - 今のテザリングを登録

    private let location = LocationAccess()
    /// 登録ボタンの結果（成功・失敗の1行）
    private(set) var registerMessage: String?
    /// 家の Wi-Fi の欄に出す知らせ
    private(set) var homeMessage: String?
    /// 名前が読めなかったときに選んでもらう、よく使うネットワークの一覧
    private(set) var preferredCandidates: [String] = []

    /// 今つないでいる Wi-Fi の名前を、そのまま SSID として登録する。
    func registerCurrentNetwork() {
        Task {
            preferredCandidates = []
            guard await location.request() else {
                registerMessage = "⚠️ 位置情報の許可がないため、名前を読めませんでした。下の一覧から選ぶか、手で入れてください"
                preferredCandidates = await MacSetup.preferredNetworks()
                return
            }
            guard let current = MacSetup.currentSSID() else {
                registerMessage = "⚠️ Wi-Fi につながっていません。テザリングにつないでから押してください"
                return
            }
            ssid = current
            registerMessage = MacSetup.onIPhoneHotspot()
                ? "✅ 登録しました"
                : "✅ 登録しました（iPhone のテザリングではないかもしれません。違えば直してください）"
        }
    }

    /// 一覧から選んで登録する。
    func register(_ name: String) {
        ssid = name
        preferredCandidates = []
        registerMessage = "✅ 登録しました"
    }

    var locationDenied: Bool { location.isDenied }

    func openLocationSettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices")!)
    }

    func open(_ pane: SystemSettingsPane) {
        if pane == .loginItems {
            SMAppService.openSystemSettingsLoginItems()
        } else {
            NSWorkspace.shared.open(pane.url)
        }
    }

    func turnWiFiOn() {
        do {
            try MacSetup.turnWiFiOn()
            setupError = nil
        } catch {
            setupError = "Wi-Fi をオンにできなかった: \(error.localizedDescription)"
        }
        refreshSetup()
        checkNow()
    }

    // MARK: - 家の Wi-Fi

    /// 今つないでいる Wi-Fi を、家の Wi-Fi の一覧に足す。
    func addCurrentNetworkToHome() {
        Task {
            guard await location.request(), let current = MacSetup.currentSSID() else {
                homeMessage = "⚠️ 今の Wi-Fi の名前を読めませんでした。手で入れてください"
                return
            }
            if !homeSSIDs.contains(current) { homeSSIDs.append(current) }
            homeMessage = "✅ 家の Wi-Fi に「\(current)」を足しました"
        }
    }

    func checkHomeNow(reset: Bool = false) {
        Task { [home] in
            if reset { await home.reset() }
            await home.check()
        }
    }

    var homeStatusText: String {
        switch homeOutcome {
        case nil: return "まだ見ていない"
        case .skipped(let r): return r.rawValue
        case .coolingDown: return "切り替えた直後なので、少しあけている"
        case .switched(_, .ok): return "家の Wi-Fi に切り替えた"
        case .switched(_, .failed): return "家の Wi-Fi に切り替えられなかった"
        }
    }

    /// メニューの「今すぐつなぎ直す」。
    func checkNow() {
        Task { [keeper] in await keeper.check(.manual) }
    }

    func openLog() {
        if FileManager.default.fileExists(atPath: logURL.path) {
            NSWorkspace.shared.open(logURL)
        } else {
            NSWorkspace.shared.activateFileViewerSelecting([logURL.deletingLastPathComponent()])
        }
    }

    // MARK: - 表示

    var statusText: String {
        switch snapshot.status {
        case .connected: return "つながっている"
        case .rejoining: return "つなぎ直し中…"
        case .failed: return "つなげなかった"
        case .paused:
            if case .skipped(let reason)? = snapshot.lastOutcome { return "止めている（\(reason.rawValue)）" }
            return "止めている"
        }
    }

    /// メニューバーのアイコンの種類
    var iconKind: MenuBarIcon.Kind {
        switch snapshot.status {
        case .connected: .connected
        case .rejoining: .rejoining
        case .failed: .failed
        case .paused: .paused
        }
    }
}
