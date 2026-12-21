import SwiftUI

/// メニューバーに常駐するアプリ。Dock には出さない（Info.plist の LSUIElement）。
@main
struct NetKeeperApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        MenuBarExtra {
            MenuView(model: model)
        } label: {
            Image(nsImage: MenuBarIcon.image(model.iconKind))
                .accessibilityLabel("NetKeeper: \(model.statusText)")
        }

        Settings {
            SettingsView(model: model)
        }
    }
}
