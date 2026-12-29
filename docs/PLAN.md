# 実装計画（TetherKeeper）

車の中や出先で、Mac を iPhone のテザリングにつなぎっぱなしにする。2026-12-17 に手作業で入れた仕組み（シェルスクリプト＋launchd）を、Swift の Mac アプリ1つにまとめる。

## いまの仕組み（元にするもの）

| 部品 | 置き場所 | 中身 |
|---|---|---|
| つなぎ直しのスクリプト | `~/bin/hotspot-rejoin.sh` | 30秒ごとに呼ばれ、下の「判定」をして、どこにもつながっていなければ `networksetup -setairportnetwork en0 <SSID>` |
| 定期実行 | `~/Library/LaunchAgents/com.user.hotspot-rejoin.plist` | `StartInterval` 30秒・`RunAtLoad` |
| 記録 | `~/Library/Logs/hotspot-rejoin.log` | つなぎ直したときだけ書く（OK／NG と理由）。1MB で1世代だけ残して切り替え |
| iPhone 側 | ショートカットのオートメーション | CarPlay につないだらテザリングをオン（アプリではできないので README で説明） |
| Mac の設定 | システム設定・Insomnia | ホットスポットへの接続＝自動・スリープさせない（README で説明） |
| 図 | `docs/20261217_*.png`・`.drawio` | 場所ごとのつなぎ方（車・出先・自宅） |
| 図 | `docs/setup.png`・`.html` | やることリスト（iPhone・Mac の設定） |

判定（この順。どれかに当たれば何もしない）：

1. Wi-Fi がオフ → わざと切っているので何もしない
2. Wi-Fi に IP が付いている → どこかにつながっている
3. ほかの経路（有線など）でデフォルトルートがある → つながっている
4. 上のどれでもない → テザリングの SSID につなぎ直し、5秒待って IP が付いたかで OK／NG を記録

毎回の確認は Mac の中だけで行い、外とは通信しない（テザリングのデータ量を使わない）。

## アプリの形

- **メニューバーに常駐するアプリ**（SwiftUI の `MenuBarExtra`。Dock には出さない `LSUIElement`）。Flutter は使わない
- 状態をアイコンで見せる：✅ つながっている／🟡 つなぎ直し中／❌ つなげなかった／⏸️ 止めている
- メニュー：今の状態・最後につなぎ直した時刻・「今すぐつなぎ直す」・「一時停止」・設定・記録を開く・終了
- 設定：つなぐ SSID（テザリングの名前）・確認の間隔（5〜300秒、1秒単位、既定 30秒）・ログイン時に起動
- Mac の設定の確認（2026-12-17 に追加）：Wi-Fi の電源・テザリングがよく使うネットワークにあるか・スリープしないか・ログイン時に起動を ✅／⚠️ で見せ、システム設定のその画面を開くボタンを付ける。Wi-Fi オフはその場でオンにできる
- ロゴ（仮）：`assets/icon-1024.png`。青緑の角丸に Wi-Fi の扇と、まわりを回る矢印

## 部品と作り方

| 部品 | 使うもの | メモ |
|---|---|---|
| 定期の確認 | `Timer`（30秒）＋ `NWPathMonitor` | 経路が変わった瞬間にも確認する（30秒待たずに済む） |
| 判定 1〜3 | CoreWLAN（`CWWiFiClient` で電源・IP）・`NWPathMonitor`（経路） | スクリプトの `networksetup`・`ipconfig`・`route` と同じことをアプリの中で |
| つなぎ直し | まず `networksetup -setairportnetwork` を `Process` で呼ぶ | 実績のある方法。CoreWLAN の `associate` は、SSID を見るのに位置情報の許可が要る（macOS 14 以降）ので後回し |
| 記録 | `os.Logger` ＋ `~/Library/Logs/TetherKeeper.log` | 今と同じく、つなぎ直したときだけファイルに書く。大きさの上限も同じ |
| ログイン時の起動 | `SMAppService.mainApp` | launchd の plist は使わなくなる |
| 設定の保存 | `UserDefaults` | SSID はリポジトリに書かない（設定画面で入れる） |

## 進め方

部品・テスト・段階ごとの「できた」の条件は [IMPLEMENTATION.md](IMPLEMENTATION.md)。

| 段階 | 状態 | 内容 |
|---|---|---|
| 0 | 🟡 | リポジトリ・README・この計画・図2枚（Google ドライブの「テザリング図解」から取り込み済み） |
| 1 | ✅ | Swift Package で、判定とつなぎ直しの部品を作り、テストする（判定はネットにつながずに試せる形にする） |
| 2 | 🟡 | メニューバーのアプリにする。.app を作るスクリプト（`swift build` → バンドル）。署名は手元の ad-hoc |
| 3 | ⏸️ | 今の launchd の仕組みと入れ替える（`launchctl bootout gui/$(id -u)/com.user.hotspot-rejoin` で止め、アプリをログイン時に起動）。数日、車の中・出先で様子を見る |
| 4 | ⏸️ | 必要なら：CoreWLAN でのつなぎ直し（位置情報の許可）・通知・切れた回数の記録 |

## 決めること・確かめること

- ✅ CarPlay のオートメーションの中身は「接続時にインターネット共有をオン」だけ（2026-12-29 に作者が確認）
- ⚠️ 会話ログ（2026-12-16・17）は、設定で読めなかった。ほかに試してだめだったことは、ログを読めるようにするか、要点を教えてもらって反映する
- ⚠️ 切れる原因（iPhone が電波を止めているのか、Mac がつなぎ直さないのか）は未確定。記録に「Could not find network」が出たら iPhone 側
- ⚠️ 起こしておくアプリ（Insomnia）との関係：Mac がスリープしている間は確認が止まる。スリープから戻ったときにも確認する（`NSWorkspace.didWakeNotification`）
- ⚠️ 配布するか（App Store・公証）は今は考えない。自分の Mac だけで使う
