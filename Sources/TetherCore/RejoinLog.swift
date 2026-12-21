import Foundation
import os

/// つなぎ直したときだけ、1行ずつファイルに書く。os.Logger にも出す。
/// SSID はファイルに書かない（記録を人に見せても困らないように）。
public final class RejoinLog: @unchecked Sendable {
    public static let defaultURL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Logs/TetherKeeper.log")

    public let url: URL
    public let maxBytes: Int
    private let lock = NSLock()
    private let logger = Logger(subsystem: Settings.bundleID, category: "rejoin")
    private let formatter: DateFormatter

    public init(url: URL = RejoinLog.defaultURL, maxBytes: Int = 1_048_576, timeZone: TimeZone = .current) {
        self.url = url
        self.maxBytes = maxBytes
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = timeZone
        f.dateFormat = "yyyy-MM-dd HH:mm:ss"
        self.formatter = f
    }

    /// 何をした記録か。
    public enum Kind: Sendable {
        /// テザリングにつなぎ直した
        case tether
        /// 家の Wi-Fi に切り替えた
        case home
    }

    /// 書く1行（改行なし）。SSID が出力に混じっていたら伏せる。
    public func line(for result: RejoinResult, ssid: String, at date: Date, kind: Kind = .tether) -> String {
        let time = lock.withLock { formatter.string(from: date) }
        let (done, notDone) = switch kind {
        case .tether: ("つなぎ直した", "つなげなかった")
        case .home: ("家の Wi-Fi に切り替えた", "家の Wi-Fi に切り替えられなかった")
        }
        switch result {
        case .ok:
            return "\(time) OK  \(done)"
        case .failed(let msg):
            let masked = Self.mask(msg, ssid: ssid)
                .replacingOccurrences(of: "\n", with: " ")
            return "\(time) NG  \(notDone): \(masked)"
        }
    }

    public func record(_ result: RejoinResult, ssid: String, at date: Date = Date(), kind: Kind = .tether) {
        let text = line(for: result, ssid: ssid, at: date, kind: kind)
        switch result {
        case .ok: logger.info("\(text, privacy: .public)")
        case .failed: logger.error("\(text, privacy: .public)")
        }
        lock.withLock { append(text + "\n") }
    }

    static func mask(_ s: String, ssid: String) -> String {
        ssid.isEmpty ? s : s.replacingOccurrences(of: ssid, with: "<SSID>")
    }

    /// 上限を超えていたら `.1` に移して1世代だけ残し、追記する。
    private func append(_ text: String) {
        let fm = FileManager.default
        try? fm.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        if let size = (try? fm.attributesOfItem(atPath: url.path))?[.size] as? Int, size > maxBytes {
            let old = url.appendingPathExtension("1")
            try? fm.removeItem(at: old)
            try? fm.moveItem(at: url, to: old)
        }
        let data = Data(text.utf8)
        if let h = try? FileHandle(forWritingTo: url) {
            defer { try? h.close() }
            _ = try? h.seekToEnd()
            try? h.write(contentsOf: data)
        } else {
            try? data.write(to: url)
        }
    }
}
