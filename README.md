<img src="assets/icon-1024.png" width="128" alt="NetKeeper のアイコン">

# NetKeeper

車の中や出先で、Mac を iPhone のテザリング（インターネット共有）につなぎっぱなしにするための Mac アプリ（Swift。メニューバーに常駐）。

- 動く環境：macOS 14 以降
- 配布：ソースだけ（自分でビルドして使う。下の「インストール」）

- Mac 側：30秒ごとに、どこにもつながっていなければ、テザリングにつなぎ直す（アプリ）
- iPhone 側：CarPlay につないだらテザリングをオンにする（ショートカットのオートメーション。下の手順）

## 2つで1セット：カバンの Mac に、声で仕事を頼む

**声で話す相手は Claude Duet、手を動かすのは Mac の Claude Code。この2つをつなぐと、歩きながらでも運転しながらでも、開発が進む。**

```mermaid
flowchart LR
    Y(["🗣️ あなた<br>歩きながら・運転しながら"]) == "声で頼む" ==> D["📱 Claude Duet<br>iPhone・CarPlay<br>話を聞いて、仕事を渡す"]
    D == "仕事を渡す" ==> C["💻 Claude Code<br>カバンの中の Mac<br>コードを書く・テストする"]
    C -. "できたことを声で聞く" .-> D
    NK["NetKeeper<br>ネットにつなぎ続ける"] --> C
    WK["WakeKeeper<br>眠らせない"] --> C
```

ただし、Mac が眠ったり、ネットが切れたりすると、Claude Code に声が届かない。それを防ぐのが、この2つのアプリ。

| アプリ | 役目 |
|---|---|
| [NetKeeper](https://github.com/dai10512/net-keeper) | ネットにつなぎ続ける。どこにもつながっていなければ、iPhone のテザリングにつなぎ直す |
| [WakeKeeper](https://github.com/dai10512/wake-keeper) | 眠らせない。フタを閉じても起こしておき、熱・電池が危ないときだけ自分で切る |

<img src="docs/manga.png" width="860" alt="4コマの漫画。1：家で、Mac をつけたままカバンに入れる。WakeKeeper が、フタを閉じても眠らせない。2：歩きながら、iPhone の Claude Duet に「さっきの続き、進めておいて」と話す。カバンの中の Mac で Claude Code が動く。3：車で、車の画面の Claude Duet に「次は、テストもお願い」と声をかける。Mac は助手席のカバンの中で作業中。4：帰ってきて Mac を開くと、仕事が進んでいる。外ではずっと、NetKeeper が iPhone のテザリングにつないでいた">

### 先にやっておく設定

<img src="docs/setup.png" width="860" alt="やることリスト。最初に1回だけ、iPhone で5つ（Mac と同じ Apple アカウント、ほかの人の接続を許可、互換性を優先、Claude アプリにログイン、ワイヤレス CarPlay を使う人はオートメーション）、Mac で5つ（Wi-Fi と Bluetooth、接続前の確認を自動、テザリングの名前、WakeKeeper の準備、ログイン時に起動）。出かける前に毎回、スリープを止める・Claude Code を開く・インターネット共有をオン">

場所と理由は、次の表のとおり。

**📱 iPhone**

| 設定 | 場所 | なぜ |
|---|---|---|
| Mac と同じ Apple アカウントにする。Wi-Fi と Bluetooth をオン | 設定 | Mac が自分の iPhone を見つけるため |
| 「ほかの人の接続を許可」をオン | 設定 → インターネット共有 | Mac からテザリングにつなぐため |
| 「互換性を優先」をオン | 同じ画面 | 速さは落ちるが、つながりやすくなる |
| **CarPlay につないだら、テザリングをオンにするオートメーション**（ワイヤレス CarPlay を使う人だけ。iPhone の Bluetooth も必要） | ショートカット App（[作り方](#carplay-につないだらテザリングをオン)） | つないだ瞬間に、テザリングが切れることがあるため |
| Mac の Claude Code と同じアカウントでログイン | Claude アプリ | Mac の Claude Code に頼むため |

**💻 Mac**

| 設定 | 場所 | なぜ |
|---|---|---|
| Wi-Fi をオン（Bluetooth も） | システム設定 | Bluetooth は、[macOS の機能で iPhone に自動でつなぐ](https://support.apple.com/ja-jp/109321)ため。NetKeeper のつなぎ直しは Wi-Fi だけを使う |
| テザリングの名前（SSID）を入れる | NetKeeper の「設定…」 | つなぎ直す相手を決めるため |
| 「インターネット共有に接続する前に確認」を「自動」にする | システム設定 → Wi-Fi（いちばん下） | 自動でつながるように |
| 「準備する…」を1回押す | WakeKeeper のメニュー | フタを閉じても起こしておくため |
| 「スリープを止める」で時間を選ぶ | WakeKeeper のメニュー | 出かけている間、眠らせないため |
| ログイン時に起動する | NetKeeper：システム設定 → 一般 → ログイン項目と機能拡張／WakeKeeper：メニュー | 再起動のあとも動くように |

### Claude Duet と Claude Code のつなぎ方

1. Mac で NetKeeper と WakeKeeper を動かしておく
2. Mac の作業したいフォルダで `claude remote-control` を打ち、開いたままにする（[Remote Control の公式の説明](https://code.claude.com/docs/en/remote-control)）
3. iPhone の Claude に、Mac の Claude Code と同じアカウントでログインする
4. Claude Duet に「Mac の Claude Code に、さっきの続きを頼んで」のように話す

- これは作者の使い方。Duet から Claude Code に頼む手順は、公式の説明にはまだ見当たらない（2026-12-29 時点）。うまく渡らないときは、Claude アプリの Code の画面から、同じセッションに直接頼める
- 手を動かす側は、Codex など、ほかの AI でもよい。Mac が起きてつながっていることが土台になるのは同じ（つなぎ方は、それぞれの説明を見る）

### 場所ごとのつながり方

| 場所 | ネット | Mac への指示 |
|---|---|---|
| 🏠 家 | **Wi-Fi**。つながっていれば NetKeeper は何もしない | Claude Duet に話しかける。Claude アプリから Claude Code に直接も頼める |
| 🎒 カバンで持ち歩き | **テザリング**。iPhone でインターネット共有をオンにすると、自動でつながる | 同じ |
| 🌳 公園などの出先 | **テザリング**。カバンから出して開いても、つながったまま | 同じ |
| 🚗 車（CarPlay） | **テザリング**。CarPlay につなぐと iPhone がテザリングをオンにし、NetKeeper が自動でつなぐ | CarPlay から Claude Duet に話しかける |

**車で切れても、自動で戻る。** ワイヤレスの CarPlay は iPhone の Wi-Fi を使うので、つないだ瞬間にテザリングが切れることがある。
そこで、iPhone のオートメーションがテザリングをオンにし直し、NetKeeper が Mac をつなぎ直す（[iPhone の設定](#carplay-につないだらテザリングをオン)）。この2つがそろって、車でも使える。

Wi-Fi を使うのは家だけで、外ではいつも自分の iPhone のテザリングを使う。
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

![場所ごとのつなぎ方](docs/20261217_構成図_車・出先・自宅.png)

元の図：`docs/20261217_構成図_車・出先・自宅.drawio`（draw.io）・`docs/setup.html`（やることリスト）

## 場所ごとにやること

| 場所 | やること | Mac |
|---|---|---|
| 🚗 車 | 何もしない（CarPlay につなぐと、iPhone がテザリングをオンにする） | 自動でつながる。CarPlay から Claude Duet に話しかけ、Mac の Claude Code（Remote Control）が作業する |
| 🎒 持ち歩き・出先 | iPhone でインターネット共有をオン | 自動でつながる |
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

CarPlay につないだ瞬間にテザリングが切れることがあるので、ワイヤレス CarPlay を使うなら入れておく（使わない人は要らない）。

ショートカット App → オートメーション →「＋」→「CarPlay」→「接続時」→「すぐに実行」

アクションは1つだけ。

- 「インターネット共有を設定」→ **オン**

オンに戻れば、NetKeeper が次の確認で Mac をつなぎ直す。
必要なら、CarPlay から外れたときにオフにするオートメーションも作る（データ量の節約）。

## Mac 側の設定（最初に1回だけ）

- システム設定 → Wi-Fi（いちばん下）→「インターネット共有に接続する前に確認」を「自動」にする
- スリープさせない：[WakeKeeper](https://github.com/dai10512/wake-keeper)。ふたを閉じても、確認とつなぎ直しが止まらないように
- 車で使うときは、Claude Code の Remote Control を開いておく
- 位置情報の許可：「家の Wi-Fi に戻る」を使うときだけ要る（近くの Wi-Fi の名前を読むため。位置は読まない）
  - 許可がないと、通知とメニューの警告で知らせる。押すと、システム設定の位置情報サービスを開く
  - 通知は、許可がないあいだ1日に1回まで。通知の許可もなければ、メニューの警告だけになる

## ライセンス

[MIT](LICENSE)。無保証。
