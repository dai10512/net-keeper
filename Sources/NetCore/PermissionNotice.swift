import Foundation

/// 許可が足りないときに、通知を出すかどうかの判断（外には何も出さない）。
public enum PermissionNotice {
    /// 同じ知らせをくり返すまでの間隔（1日）
    public static let repeatInterval: TimeInterval = 24 * 60 * 60

    /// 位置情報の許可が要る使い方をしているか。
    /// 近くの Wi-Fi の名前を読むのは「家の Wi-Fi に戻る」だけ（テザリングを保つだけなら要らない）。
    public static func locationNeeded(homeEnabled: Bool, homeSSIDs: [String]) -> Bool {
        homeEnabled && !homeSSIDs.isEmpty
    }

    /// 通知を出すか。足りていなければ出し、出したあとは `repeatInterval` のあいだ出さない。
    public static func shouldNotify(missing: Bool, lastNotifiedAt: Date?, now: Date) -> Bool {
        guard missing else { return false }
        guard let last = lastNotifiedAt else { return true }
        return now.timeIntervalSince(last) >= repeatInterval
    }
}
