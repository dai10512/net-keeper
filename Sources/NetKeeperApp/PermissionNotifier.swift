import Foundation
import UserNotifications

/// 許可が足りないことを、macOS の通知で知らせる。
/// 通知（か「設定を開く」）を押すと、`onOpen` を呼ぶ。
@MainActor
final class PermissionNotifier: NSObject, @preconcurrency UNUserNotificationCenterDelegate {
    private static let category = "permission.location"
    private static let openAction = "open-settings"

    /// 通知を押したときにやること（システム設定の画面を開く）
    var onOpen: (() -> Void)?

    /// アプリの形（.app）で動いているときだけ使える。`swift run` では nil
    private let center: UNUserNotificationCenter?

    override init() {
        center = Bundle.main.bundleIdentifier == nil ? nil : .current()
        super.init()
        guard let center else { return }
        center.delegate = self
        center.setNotificationCategories([
            UNNotificationCategory(
                identifier: Self.category,
                actions: [UNNotificationAction(identifier: Self.openAction, title: "設定を開く", options: [.foreground])],
                intentIdentifiers: []
            ),
        ])
    }

    /// 位置情報の許可がないことを知らせる。通知の許可がなければ、何も出ない（メニューの警告が代わり）。
    func notifyLocationMissing() {
        guard let center else { return }
        Task {
            guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
            let content = UNMutableNotificationContent()
            content.title = "NetKeeper：位置情報の許可がありません"
            content.body = "家の Wi-Fi に戻るには、近くの Wi-Fi の名前を読む許可が要ります。押すと設定を開きます（位置情報サービス → NetKeeper をオン）。"
            content.categoryIdentifier = Self.category
            // 同じ id で出し直すので、通知センターにたまらない
            let request = UNNotificationRequest(identifier: Self.category, content: content, trigger: nil)
            try? await center.add(request)
        }
    }

    /// アプリが前にいても、バナーを出す
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list]
    }

    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        guard response.notification.request.content.categoryIdentifier == Self.category,
              response.actionIdentifier != UNNotificationDismissActionIdentifier else { return }
        onOpen?()
    }
}
