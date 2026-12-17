import SwiftUI

/// メニュー：状態・最後のつなぎ直し・今すぐ・一時停止・設定・記録・終了
struct MenuView: View {
    @Bindable var model: AppModel
    @Environment(\.openSettings) private var openSettings

    var body: some View {
        Text("\(model.snapshot.status.symbol) \(model.statusText)")
        if let at = model.snapshot.lastRejoinAt {
            Text("最後のつなぎ直し: \(at.formatted(date: .abbreviated, time: .shortened))")
        } else {
            Text("最後のつなぎ直し: まだなし")
        }

        if let n = model.setup?.issueCount, n > 0 {
            Button("⚠️ Mac の設定に要確認が \(n) 件…") { showSettings() }
        }

        Divider()

        Button("今すぐつなぎ直す") { model.checkNow() }
            .keyboardShortcut("r")
            .disabled(model.paused || model.ssid.isEmpty)
        Toggle("一時停止", isOn: $model.paused)
        Toggle("Mac をスリープさせない", isOn: $model.preventSleep)

        Divider()

        Button("設定…") { showSettings() }
            .keyboardShortcut(",")
        Button("Wi-Fi 設定を開く") { model.open(.wifi) }
        Button("記録を開く") { model.openLog() }

        Divider()

        Button("終了") { NSApp.terminate(nil) }
            .keyboardShortcut("q")
    }

    private func showSettings() {
        model.refreshSetup()
        NSApp.activate()
        openSettings()
    }
}
