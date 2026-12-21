import SwiftUI

/// メニュー：状態・最後のつなぎ直し・今すぐ・2つのスイッチ・設定・記録・終了
struct MenuView: View {
    @Bindable var model: AppModel
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        // いちばん上に名前を出す（ほかの常駐アプリのメニューと見分けるため）
        Text("NetKeeper：\(model.snapshot.status.symbol) \(model.statusText)")
        if let at = model.snapshot.lastRejoinAt {
            Text("最後のつなぎ直し: \(at.formatted(date: .abbreviated, time: .shortened))")
        } else {
            Text("最後のつなぎ直し: まだなし")
        }

        if let n = model.setup?.issueCount, n > 0 {
            Button("⚠️ Mac の設定に要確認が \(n) 件…") { showSettings() }
        }

        if model.locationMissing {
            Button("⚠️ 位置情報の許可がない（設定を開く）…") { model.openLocationSettings() }
        }

        Divider()

        Button("今すぐつなぎ直す") { model.checkNow() }
            .keyboardShortcut("r")
            .disabled(model.paused || model.ssid.isEmpty)
        Toggle("🚗 テザリングを保つ", isOn: Binding(
            get: { !model.paused },
            set: { model.paused = !$0 }
        ))
        Toggle("🏠 家の Wi-Fi に戻る", isOn: $model.homeEnabled)
        if model.homeEnabled {
            Text(model.homeSSIDs.isEmpty ? "家の Wi-Fi が未登録（設定から）" : "家の Wi-Fi: \(model.homeStatusText)")
        }

        Divider()

        Button("設定…") { showSettings() }
            .keyboardShortcut(",")
        Button("Wi-Fi 設定を開く") { model.open(.wifi) }
        Button("記録を開く") { model.openLog() }

        Divider()

        Button("NetKeeper を終了") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }

    private func showSettings() {
        model.refreshSetup()
        NSApp.activate()
        openSettings()
    }
}
