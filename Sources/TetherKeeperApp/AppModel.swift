import AppKit
import Observation
import ServiceManagement
import TetherCore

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
    private let paths: PathWatcher

    init() {
        let settings = Settings()
        let paths = PathWatcher()
        let log = RejoinLog()
        self.settings = settings
        self.paths = paths
        self.logURL = log.url
        self.ssid = settings.ssid ?? ""
        self.intervalSeconds = settings.intervalSeconds
        self.paused = settings.paused
        self.keeper = Keeper(
            probe: SystemStateProbe(paths: paths),
            rejoiner: NetworksetupRejoiner(),
            log: log,
            settings: settings
        )
        Task { [weak self, keeper, paths] in
            await keeper.setOnChange { [weak self] snap in
                Task { @MainActor in self?.snapshot = snap }
            }
            await keeper.start(paths: paths)
        }
        refreshSetup()
    }

    // MARK: - Mac の設定の確認

    private(set) var setup: MacSetupReport?
    private(set) var setupError: String?

    func refreshSetup() {
        let ssid = Settings.normalizeSSID(ssid)
        Task {
            let report = await MacSetup.read(ssid: ssid)
            self.setup = report
        }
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

    /// メニューバーのアイコン（SF Symbols）
    var symbolName: String {
        switch snapshot.status {
        case .connected: "wifi"
        case .rejoining: "arrow.triangle.2.circlepath"
        case .failed: "wifi.exclamationmark"
        case .paused: "pause.circle"
        }
    }
}
