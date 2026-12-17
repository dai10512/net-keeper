import Foundation
import IOKit.pwr_mgt

/// Mac のアイドルスリープを止める（Insomnia と同じ仕組みの電源アサーション）。
/// 画面のスリープは止めない。ふたを閉じたときのスリープは、管理者の権限が要るため止めない。
public final class SleepGuard: @unchecked Sendable {
    private let lock = NSLock()
    private var assertionID: IOPMAssertionID = 0
    private var held = false

    public init() {}

    deinit { setEnabled(false) }

    public var isEnabled: Bool { lock.withLock { held } }

    /// 止める・止めないを切り替える。成功したら true。
    @discardableResult
    public func setEnabled(_ on: Bool) -> Bool {
        lock.withLock {
            if on == held { return true }
            if on {
                var id: IOPMAssertionID = 0
                let r = IOPMAssertionCreateWithName(
                    kIOPMAssertPreventUserIdleSystemSleep as CFString,
                    IOPMAssertionLevel(kIOPMAssertionLevelOn),
                    "TetherKeeper: テザリングをつなぎっぱなしにする" as CFString,
                    &id
                )
                guard r == kIOReturnSuccess else { return false }
                assertionID = id
                held = true
            } else {
                IOPMAssertionRelease(assertionID)
                assertionID = 0
                held = false
            }
            return true
        }
    }
}
