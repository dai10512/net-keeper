import Foundation
import TetherCore

// いまの Mac の状態と判定を表示する小さな CLI。
//   swift run tetherkeeper-check --dry-run            状態と判定だけ（つなぎ直さない）
//   swift run tetherkeeper-check --dry-run --ssid X   SSID を一時的に指定して判定
//   swift run tetherkeeper-check --rejoin             判定が「つなぎ直す」なら本当につなぎ直す
// SSID は、指定がなければアプリの設定（UserDefaults）から読む。

let args = Array(CommandLine.arguments.dropFirst())
let rejoin = args.contains("--rejoin")
let dryRun = args.contains("--dry-run") || !rejoin
var ssidOverride: String?
if let i = args.firstIndex(of: "--ssid"), i + 1 < args.count { ssidOverride = args[i + 1] }

let settings = Settings()
let ssid = Settings.normalizeSSID(ssidOverride) ?? settings.ssid
let paths = PathWatcher()
let state = await SystemStateProbe(paths: paths).read()
let decision = decide(state, paused: settings.paused, ssid: ssid)

func yn(_ b: Bool) -> String { b ? "はい" : "いいえ" }
print("Wi-Fi（\(wifiInterfaceName())）の電源: \(yn(state.wifiPowerOn))")
print("Wi-Fi に IPv4:            \(yn(state.wifiHasIPv4))")
print("外への経路:               \(yn(state.hasDefaultRoute))")
print("SSID:                     \(ssid == nil ? "未設定" : "設定あり")")
print("一時停止:                 \(yn(settings.paused))")
switch decision {
case .skip(let r): print("判定: 何もしない（\(r.rawValue)）")
case .rejoin: print("判定: つなぎ直す")
}

if dryRun {
    if decision == .rejoin { print("（--dry-run のため、つなぎ直しはしていません）") }
    exit(0)
}

if decision == .rejoin, let ssid {
    let result = await NetworksetupRejoiner().rejoin(ssid: ssid)
    let log = RejoinLog()
    log.record(result, ssid: ssid)
    print(log.line(for: result, ssid: ssid, at: Date()))
    exit(result == .ok ? 0 : 1)
}
