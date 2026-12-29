# 実装計画の詳細（TetherKeeper）

全体の方針・段階は [PLAN.md](PLAN.md)。ここでは、段階1〜3 で何をどう作るかを決める。

- 言語：Swift 6（手元は Apple Swift 6.4.2）。対象は macOS 14 以降
- Xcode のプロジェクトは作らない。Swift Package（`swift build`・`swift test`）だけで作り、.app はスクリプトで組み立てる
- 外部のライブラリは使わない（Apple の標準のフレームワークだけ）

## フォルダの形

```
Package.swift
Sources/
  TetherCore/            判定・つなぎ直し・記録（UI なし。テストの対象）
    NetworkState.swift     いまの状態を表す型
    Decision.swift         判定（状態 → 何をするか）。純粋な関数
    StateProbe.swift       状態を読む（protocol と本物の実装）
    Rejoiner.swift         つなぎ直す（protocol と networksetup を呼ぶ実装）
    Keeper.swift           30秒ごと・経路の変化・スリープ復帰で、読む→判定→つなぎ直す
    RejoinLog.swift        記録（ファイル・1MB で切り替え）と os.Logger
    Settings.swift         SSID・間隔・一時停止（UserDefaults）
  TetherKeeperApp/       メニューバーのアプリ（SwiftUI）
    App.swift              MenuBarExtra・LSUIElement
    MenuView.swift         状態・最後のつなぎ直し・今すぐ・一時停止・設定・記録・終了
    SettingsView.swift     SSID・間隔・ログイン時に起動
Tests/
  TetherCoreTests/       判定・記録・Keeper のテスト（ネットにつながない）
scripts/
  build-app.sh           swift build -c release → TetherKeeper.app を組み立て、ad-hoc で署名
  Info.plist             LSUIElement=YES・バンドル ID
```

## 部品

### 状態と判定（段階1）

```swift
struct NetworkState: Equatable {
    var wifiPowerOn: Bool        // Wi-Fi の電源
    var wifiHasIPv4: Bool        // en0 に IPv4 が付いているか
    var hasDefaultRoute: Bool    // ほかの経路（有線など）を含め、外への経路があるか
}

enum Decision: Equatable {
    case skip(Reason)            // 何もしない（理由つき）
    case rejoin                  // テザリングにつなぎ直す
    enum Reason { case wifiOff, wifiConnected, otherRoute, paused, ssidNotSet }
}

func decide(_ s: NetworkState, paused: Bool, ssid: String?) -> Decision
```

判定の順は、今のスクリプトと同じ（一時停止 → SSID 未設定 → Wi-Fi オフ → IP あり → 経路あり → つなぎ直し）。

### 状態を読む

```swift
protocol StateProbe { func read() async -> NetworkState }
```

- 本物：CoreWLAN の `CWWiFiClient.shared().interface()` で電源（`powerOn()`）とインターフェース名。IPv4 は `getifaddrs` で en0 を見る。経路は `NWPathMonitor` の最新の `status == .satisfied`
- SSID は読まない（読むには位置情報の許可が要るため。判定にも要らない）
- テスト：決まった `NetworkState` を返す作り物

### つなぎ直す

```swift
protocol Rejoiner { func rejoin(ssid: String) async -> RejoinResult }
enum RejoinResult { case ok, failed(String) }   // failed には networksetup の出力
```

- 本物：`/usr/sbin/networksetup -setairportnetwork <インターフェース> <SSID>` を `Process` で呼ぶ。終わったら5秒待ち、IP が付いたかで OK／NG
- パスワードは渡さない（キーチェーンにある前提。今のスクリプトと同じ）
- 同時に2回走らないようにする（`Keeper` を actor にする）

### 見張り役（Keeper）

- きっかけ：`Timer`（既定30秒）・`NWPathMonitor` の変化・`NSWorkspace.didWakeNotification`・メニューの「今すぐ」
- つなぎ直した直後は、次のきっかけまで少なくとも確認の間隔だけあける（連続で叩かない）
- 状態（✅ つながっている／🟡 つなぎ直し中／❌ つなげなかった／⏸️ 止めている）と、最後につなぎ直した時刻を `@Published` で UI に渡す

### 記録

- `~/Library/Logs/TetherKeeper.log` に、つなぎ直したときだけ1行（時刻・OK／NG・理由）。毎回の確認は書かない
- 1MB を超えたら `.1` に移して1世代だけ残す（今のスクリプトと同じ）
- `os.Logger`（subsystem はバンドル ID）にも出す。`log stream --predicate 'subsystem == "…"'` で見られる
- SSID はファイルに書かない（記録を人に見せても困らないように）

### 設定

- `UserDefaults`：SSID・間隔（秒、5〜300、1秒単位）・一時停止
- ログイン時の起動：`SMAppService.mainApp.register()`／`unregister()`

## テスト（段階1で書く）

| 対象 | 確かめること |
|---|---|
| `decide` | 6通りの順番（一時停止・SSID なし・Wi-Fi オフ・IP あり・経路あり・どれもなし） |
| `RejoinLog` | 1行の形、1MB を超えたら `.1` に移る、SSID を書かない |
| `Keeper` | 作り物の Probe・Rejoiner で：つながっていれば呼ばない／切れていれば1回だけ呼ぶ／連続のきっかけでも30秒あける／一時停止中は呼ばない |
| `Settings` | 間隔の範囲外は丸める・SSID の前後の空白を落とす |

本物の `networksetup` や Wi-Fi はテストで触らない。

## 段階ごとの「できた」の条件

| 段階 | できたとする条件 |
|---|---|
| 1 | `swift test` が通る。`swift run` の小さな CLI（`tetherkeeper-check --dry-run`）で、いまの Mac の状態と判定を表示できる |
| 2 | `scripts/build-app.sh` で .app ができ、メニューバーに出る。Wi-Fi を切って入れ直したときに、つなぎ直しが記録に残る |
| 3 | 今の launchd を止め、アプリだけで1日、車と出先で切れっぱなしにならない。記録を見て、NG の理由を PLAN.md に書く |

## 段階1で決めたこと（2026-12-17）

- 「今すぐ」（メニューの手動）だけは、つなぎ直した直後のあき（確認の間隔と同じ秒数。2026-12-17 に固定30秒から変更）を待たない。自動のきっかけ（間隔・経路の変化・スリープ復帰）はあける
- つなぎ直し中に来たきっかけは、何もせずに譲る（`busy`）
- `networksetup` の出力に SSID が混じっていたら、記録では `<SSID>` に伏せる
- 状態の対応：IP あり・ほかの経路 → ✅／一時停止・SSID 未設定・Wi-Fi オフ → ⏸️
- `Keeper` は actor なので `@Published` は持たない。`setOnChange` で状態（`KeeperSnapshot`）を渡し、段階2で UI 側の `@Observable` に橋渡しする
- テストは Swift Testing（`import Testing`）
- ⚠️ Claude Code の sandbox の中では `swift build`・`swift test` が通らない（SwiftPM が自分の `sandbox-exec` を重ねられない・`.build` に書けない）。sandbox の外で実行する
- `tetherkeeper-check`：`--dry-run`（既定）で状態と判定を表示、`--ssid X` で SSID を一時的に指定、`--rejoin` で本当につなぎ直す

## 段階2の .app の組み立て

1. `swift build -c release --product TetherKeeperApp`
2. `TetherKeeper.app/Contents/MacOS/` に実行ファイル、`Contents/Info.plist` に `scripts/Info.plist` を置く
3. `codesign --force --sign - TetherKeeper.app`（ad-hoc。自分の Mac だけで使う）
4. `~/Applications/` に置く。`build/` は `.gitignore` に入れる

## まだ決めていないこと

- ⚠️ `networksetup` が「Could not find network」を返したときに、すぐやり直すか、次の30秒まで待つか（段階3の記録を見て決める）
- ✅ CarPlay のオートメーションの中身：接続時にインターネット共有をオンにするだけ（2026-12-29 に確認。README に反映済み）
