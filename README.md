<img src="assets/icon-1024.png" width="128" alt="NetKeeper のアイコン">

# NetKeeper

車の中や出先で、Mac を iPhone のテザリング（インターネット共有）につなぎっぱなしにするための Mac アプリ（Swift。メニューバーに常駐）。

- 動く環境：macOS 14 以降
- 配布：ソースだけ（自分でビルドして使う。下の「アプリの作り方・使い方」）

- Mac 側：30秒ごとに、どこにもつながっていなければ、テザリングにつなぎ直す（アプリ）
- iPhone 側：CarPlay につないだらテザリングをオンにする（ショートカットのオートメーション。下の手順）

作り方・進め方は [docs/PLAN.md](docs/PLAN.md)、実装の詳細は [docs/IMPLEMENTATION.md](docs/IMPLEMENTATION.md)。

| 場所ごとのつなぎ方 | やる設定 |
|---|---|
| ![場所ごとのつなぎ方](docs/20261217_構成図_車・出先・自宅.png) | ![やる設定](docs/20261217_やる設定.png) |

元の図（draw.io）：`docs/20261217_構成図_車・出先・自宅.drawio`・`docs/20261217_やる設定.drawio`

## 場所ごとにやること

| 場所 | やること | Mac |
|---|---|---|
| 🚗 車 | 何もしない（CarPlay につなぐと、iPhone がテザリングをオンにする） | 自動でつながる。CarPlay から Claude（Duet）に話しかけ、Mac の Claude Code（Remote Control）が作業する |
| 📍 出先 | iPhone でインターネット共有をオン | 自動でつながる |
| 🏠 自宅 | Mac のメニューから家の Wi-Fi を1回選ぶ | 家の Wi-Fi につながっていれば、NetKeeper は何もしない |

⚠️ つながらないとき：iPhone で「設定 → インターネット共有」を開く（画面を開くと電波を出し直す）。Mac の Wi-Fi メニューで iPhone を選ぶ。

## アプリの作り方・使い方

```sh
scripts/build-app.sh            # build/NetKeeper.app を作る（ad-hoc 署名）
scripts/build-app.sh --install  # ~/Applications/ に置く
open ~/Applications/NetKeeper.app
```

- メニューバーのアイコン：Wi-Fi＝つながっている／回る矢印＝つなぎ直し中／Wi-Fi に！＝つなげなかった／一時停止＝止めている
- 最初に「設定…」でテザリングの SSID を入れる。間隔は 5〜300 秒（1秒単位、既定 30秒）
- 設定画面の「Mac の設定の確認」で、Wi-Fi・よく使うネットワーク・スリープ・ログイン時に起動を ✅／⚠️ で見られる。⚠️ の行のボタンで、システム設定のその画面を開く
- 状態だけ見たいとき：`swift run netkeeper-check --dry-run`
- ロゴの作り直し：`swift scripts/make-icon.swift`
- テザリングや家の Wi-Fi の名前（SSID）は、アプリの設定（UserDefaults）にだけ入る。リポジトリにも記録にも書かない

## iPhone 側の設定（アプリではできないこと）

### 最初に1回だけ

- iPhone と Mac を、同じ Apple アカウントでサインインしておく
- iPhone と Mac の、Wi-Fi と Bluetooth をオンにしておく
- 設定 → インターネット共有 →「ほかの人の接続を許可」をオン。同じ画面の「互換性を優先」もオン（Mac から見つけやすくなる）

### CarPlay につないだらテザリングをオン

ショートカット App → オートメーション →「＋」→「CarPlay」→「接続時」→「すぐに実行」

- アクション：「インターネット共有を設定」→ オン
- 必要なら、CarPlay から外れたときにオフにするオートメーションも作る（データ量の節約）

※ 細かい手順は、2026-12-17 の作業の記録と照らして直す（[docs/PLAN.md](docs/PLAN.md) の「決めること」）。

## Mac 側の設定（最初に1回だけ）

- システム設定 → Wi-Fi（いちばん下）→「インターネット共有に接続する前に確認」を「自動」にする
- スリープさせない：Insomnia（常駐アプリ）。ふたを閉じても、確認とつなぎ直しが止まらないように
- 車で使うときは、Claude Code の Remote Control を開いておく
- 位置情報の許可：「家の Wi-Fi に戻る」を使うときだけ要る（近くの Wi-Fi の名前を読むため。位置は読まない）
  - 許可がないと、通知とメニューの警告で知らせる。押すと、システム設定の位置情報サービスを開く
  - 通知は、許可がないあいだ1日に1回まで。通知の許可もなければ、メニューの警告だけになる

## ライセンス

[MIT](LICENSE)。無保証。
