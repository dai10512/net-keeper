import SwiftUI

/// メニューバーに常駐するアプリ。Dock には出さない（Info.plist の LSUIElement）。
@main
struct TetherKeeperApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        MenuBarExtra {
            MenuView(model: model)
        } label: {
            Image(systemName: model.symbolName)
                .accessibilityLabel("TetherKeeper: \(model.statusText)")
        }

        Settings {
            SettingsView(model: model)
        }
    }
}
