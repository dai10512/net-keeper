<img src="assets/icon-1024.png" width="128" alt="NetKeeper のアイコン">

# NetKeeper

車の中や出先で、Mac を iPhone のテザリング（インターネット共有）につなぎっぱなしにするための Mac アプリ（Swift。メニューバーに常駐）。

- 動く環境：macOS 14 以降
- 配布：ソースだけ（自分でビルドして使う。下の「インストール」）

- Mac 側：30秒ごとに、どこにもつながっていなければ、テザリングにつなぎ直す（アプリ）
- iPhone 側：CarPlay につないだらテザリングをオンにする（ショートカットのオートメーション。下の手順）

## 2つで1セット：カバンの Mac に、声で仕事を頼む

[NetKeeper](https://github.com/dai10512/net-keeper) が**ネットにつなぎ続け**、[WakeKeeper](https://github.com/dai10512/wake-keeper) が**眠らせない**。
この2つがそろうと、Mac は家でも、カフェでも、カバンの中でも、車の中でも、起きたままネットにつながっている。

だから、歩きながらでも運転しながらでも、iPhone の Claude（Duet）に**声で頼むだけ**で、カバンの中の Mac で Claude Code が開発を進めてくれる。Mac を開くのは、できたものを見るときだけでいい。

<img src="docs/manga.png" width="860" alt="6コマの漫画。1：家の Wi-Fi で、Mac のフタを閉じて出かける。WakeKeeper が眠らせない。2：カバンを背負って歩きながら、声で続きを頼む。NetKeeper が iPhone のテザリングにつなぐ。3：カフェの Wi-Fi で Mac を開くと、もうできている。4：車では CarPlay から、声だけで次を頼む。5：そのころカバンの中で、Claude Code が作業している。熱や電池が危ないときは自分で切る。6：帰宅して、家の Wi-Fi に戻る">

### しくみ

NetKeeper と WakeKeeper を両方入れておくと、Mac がどこにあっても「ネットにつながって、起きている」状態を保てる。カバンや車の中に入れたままの Mac に、iPhone から Claude（Duet）や Claude Code の Remote Control で話しかけて、作業させられる。

| アプリ | 役目 |
|---|---|
| [NetKeeper](https://github.com/dai10512/net-keeper) | ネットにつなぎ続ける。どこにもつながっていなければ、iPhone のテザリングにつなぎ直す |
| [WakeKeeper](https://github.com/dai10512/wake-keeper) | 眠らせない。フタを閉じても起こしておき、熱・電池が危ないときだけ自分で切る |

```mermaid
flowchart LR
    P["iPhone<br>Claude（Duet）・Claude アプリ"] -- "テザリング<br>（持ち歩き・車）" --> M["カバン・車の中の Mac<br>Claude Code（Remote Control）"]
    P -- "話しかける・指示を出す" --> M
    NK["NetKeeper<br>つなぎ続ける"] -.-> M
    WK["WakeKeeper<br>眠らせない"] -.-> M
```

| 場所 | ネット | Mac への指示 |
|---|---|---|
| 🏠 家 | **Wi-Fi**。つながっていれば NetKeeper は何もしない | Claude（Duet）に話しかける。Claude アプリから Claude Code にも頼める |
| 🎒 カバンで持ち歩き | **テザリング**。iPhone でインターネット共有をオンにすると、自動でつながる | 同じ |
| ☕ カフェ | **Wi-Fi**。お店の Wi-Fi を選ぶ。つながっていれば NetKeeper は何もしない | 同じ |
| 🚗 車（CarPlay） | **テザリング**。CarPlay につなぐと iPhone がテザリングをオンにし、NetKeeper が自動でつなぐ | CarPlay から Claude（Duet）に話しかける |

**車で切れても、自動で戻る。** ワイヤレスの CarPlay は iPhone の Wi-Fi を使うので、つないだ瞬間にテザリングが切れることがある。
そこで、iPhone のオートメーションがテザリングをオンにし直し、NetKeeper が Mac をつなぎ直す（[iPhone の設定](#carplay-につないだらテザリングをオン)）。この2つがそろって、車でも使える。

移動中は、Mac のフタを閉じたまま、カバンや車の中に置いておける。運転中は、画面を触らず声だけで頼む。

## インストール

必要なもの：macOS 14 以降、Swift が使える Xcode またはコマンドラインツール（`xcode-select --install`）

```sh
git clone https://github.com/dai10512/net-keeper.git
cd net-keeper
scripts/build-app.sh --install   # ビルドして ~/Applications/NetKeeper.app に置く
open ~/Applications/NetKeeper.app
```

- ビルドだけなら `scripts/build-app.sh`（`build/NetKeeper.app` ができる）。署名は ad-hoc（自分の Mac で使う前提）
- ログイン時に起動：システム設定 → 一般 → ログイン項目と機能拡張 に追加する（設定画面の「Mac の設定の確認」で入っているか見られる）
- 更新：`git pull` してから `scripts/build-app.sh --install` をもう一度（動いていれば止めて入れ替える）
- 前の名前（TetherKeeper.app）が残っていれば、止めてから使う（両方動くと取り合う）
- 消すとき：アプリを終了して `~/Applications/NetKeeper.app` を消す

## 図と資料

作り方・進め方は [docs/PLAN.md](docs/PLAN.md)、実装の詳細は [docs/IMPLEMENTATION.md](docs/IMPLEMENTATION.md)。

| 場所ごとのつなぎ方 | やる設定 |
|---|---|
| ![場所ごとのつなぎ方](docs/20261217_構成図_車・出先・自宅.png) | ![やる設定](docs/20261217_やる設定.png) |

元の図（draw.io）：`docs/20261217_構成図_車・出先・自宅.drawio`・`docs/20261217_やる設定.drawio`

## 場所ごとにやること

| 場所 | やること | Mac |
|---|---|---|
| 🚗 車 | 何もしない（CarPlay につなぐと、iPhone がテザリングをオンにする） | 自動でつながる。CarPlay から Claude（Duet）に話しかけ、Mac の Claude Code（Remote Control）が作業する |
| 🎒 持ち歩き・出先 | iPhone でインターネット共有をオン | 自動でつながる |
| ☕ カフェ | Mac のメニューからお店の Wi-Fi を選ぶ | つながっていれば、NetKeeper は何もしない |
| 🏠 自宅 | Mac のメニューから家の Wi-Fi を1回選ぶ | 家の Wi-Fi につながっていれば、NetKeeper は何もしない |

⚠️ つながらないとき：iPhone で「設定 → インターネット共有」を開く（画面を開くと電波を出し直す）。Mac の Wi-Fi メニューで iPhone を選ぶ。

## 使い方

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

CarPlay につないだ瞬間にテザリングが切れることがあるので、車で使うなら入れておく。

ショートカット App → オートメーション →「＋」→「CarPlay」→「接続時」→「すぐに実行」

- アクション：「インターネット共有を設定」→ オン
- 必要なら、CarPlay から外れたときにオフにするオートメーションも作る（データ量の節約）

※ 細かい手順は、2026-12-17 の作業の記録と照らして直す（[docs/PLAN.md](docs/PLAN.md) の「決めること」）。

## Mac 側の設定（最初に1回だけ）

- システム設定 → Wi-Fi（いちばん下）→「インターネット共有に接続する前に確認」を「自動」にする
- スリープさせない：[WakeKeeper](https://github.com/dai10512/wake-keeper)。ふたを閉じても、確認とつなぎ直しが止まらないように
- 車で使うときは、Claude Code の Remote Control を開いておく
- 位置情報の許可：「家の Wi-Fi に戻る」を使うときだけ要る（近くの Wi-Fi の名前を読むため。位置は読まない）
  - 許可がないと、通知とメニューの警告で知らせる。押すと、システム設定の位置情報サービスを開く
  - 通知は、許可がないあいだ1日に1回まで。通知の許可もなければ、メニューの警告だけになる

## ライセンス

[MIT](LICENSE)。無保証。
