import Foundation
import Testing
@testable import NetCore

struct PermissionNoticeTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func 位置情報が要るのは家のWiFiに戻るを使うときだけ() {
        #expect(PermissionNotice.locationNeeded(homeEnabled: true, homeSSIDs: ["home"]))
        #expect(!PermissionNotice.locationNeeded(homeEnabled: true, homeSSIDs: []))
        #expect(!PermissionNotice.locationNeeded(homeEnabled: false, homeSSIDs: ["home"]))
    }

    @Test func 足りていれば知らせない() {
        #expect(!PermissionNotice.shouldNotify(missing: false, lastNotifiedAt: nil, now: now))
    }

    @Test func 初めてなら知らせる() {
        #expect(PermissionNotice.shouldNotify(missing: true, lastNotifiedAt: nil, now: now))
    }

    @Test func 知らせてから1日たつまでは知らせない() {
        let justBefore = now.addingTimeInterval(-PermissionNotice.repeatInterval + 1)
        #expect(!PermissionNotice.shouldNotify(missing: true, lastNotifiedAt: justBefore, now: now))
        let dayAgo = now.addingTimeInterval(-PermissionNotice.repeatInterval)
        #expect(PermissionNotice.shouldNotify(missing: true, lastNotifiedAt: dayAgo, now: now))
    }

    @Test func 知らせた時刻を覚えて消せる() {
        let s = makeTestSettings()
        #expect(s.locationNoticeAt == nil)
        s.locationNoticeAt = now
        #expect(s.locationNoticeAt == now)
        s.locationNoticeAt = nil
        #expect(s.locationNoticeAt == nil)
    }
}
