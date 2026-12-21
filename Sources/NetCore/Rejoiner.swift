import Foundation

public enum RejoinResult: Equatable, Sendable {
    case ok
    /// networksetup の出力など
    case failed(String)
}

/// テザリングにつなぎ直す。テストでは作り物に差し替える。
public protocol Rejoiner: Sendable {
    func rejoin(ssid: String) async -> RejoinResult
}

/// `networksetup -setairportnetwork` を呼ぶ本物。パスワードは渡さない（キーチェーンにある前提）。
public struct NetworksetupRejoiner: Rejoiner {
    public var interfaceName: @Sendable () -> String
    public var hasIPv4: @Sendable (String) -> Bool
    public var settleWait: Duration

    public init(
        interfaceName: @escaping @Sendable () -> String = wifiInterfaceName,
        hasIPv4: @escaping @Sendable (String) -> Bool = interfaceHasIPv4,
        settleWait: Duration = .seconds(5)
    ) {
        self.interfaceName = interfaceName
        self.hasIPv4 = hasIPv4
        self.settleWait = settleWait
    }

    public func rejoin(ssid: String) async -> RejoinResult {
        let name = interfaceName()
        let output: String
        do {
            output = try await Self.run("/usr/sbin/networksetup", ["-setairportnetwork", name, ssid])
        } catch {
            return .failed("networksetup を起動できなかった: \(error.localizedDescription)")
        }
        // スクリプトと同じく、すぐ IP が付いていなければ5秒待って見直す
        if hasIPv4(name) { return .ok }
        try? await Task.sleep(for: settleWait)
        if hasIPv4(name) { return .ok }
        let msg = output.trimmingCharacters(in: .whitespacesAndNewlines)
        return .failed(msg.isEmpty ? "（メッセージなし）" : msg)
    }

    /// コマンドを実行し、標準出力と標準エラーをまとめて返す。
    static func run(_ path: String, _ args: [String]) async throws -> String {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: path)
        p.arguments = args
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        return try await withCheckedThrowingContinuation { c in
            p.terminationHandler = { _ in
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                c.resume(returning: String(decoding: data, as: UTF8.self))
            }
            do { try p.run() } catch {
                p.terminationHandler = nil
                c.resume(throwing: error)
            }
        }
    }
}
