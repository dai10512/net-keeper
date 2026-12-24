import AppKit
import SwiftUI
@main
struct ShotsMain {
    @MainActor static func main() {
        let app = NSApplication.shared; app.setActivationPolicy(.regular)
        let d = Shooter {
            let m = AppModel()
            return [("settings", AnyView(SettingsView(model: m).frame(height: 1150)))]
        }
        app.delegate = d; app.run()
    }
}
