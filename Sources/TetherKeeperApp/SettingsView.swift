import SwiftUI
import TetherCore

/// 設定：SSID・確認の間隔・ログイン時に起動・家の Wi-Fi
struct SettingsView: View {
    @Bindable var model: AppModel
    @State private var ssidDraft = ""
    @State private var homeDraft = ""

    var body: some View {
        Form {
            Section {
                HStack {
                    Button("今つないでいる Wi-Fi を登録") { model.registerCurrentNetwork() }
                        .buttonStyle(.borderedProminent)
                    if model.locationDenied {
                        Button("位置情報の設定") { model.openLocationSettings() }
                            .buttonStyle(.link)
                    }
                }
                if let msg = model.registerMessage {
                    Text(msg).font(.footnote)
                }
                ForEach(model.preferredCandidates, id: \.self) { name in
                    Button(name) { model.register(name) }
                        .buttonStyle(.link)
                }
            } footer: {
                Text("テザリングにつないだ状態で押すと、その名前を登録します。初回は位置情報の許可を聞かれます（macOS は許可がないと Wi-Fi の名前を伏せるため。位置は読みません）。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section {
                TextField("テザリングの名前（SSID）", text: $ssidDraft)
                    .onSubmit(saveSSID)
                HStack {
                    Spacer()
                    Button("保存", action: saveSSID)
                        .disabled(TetherCore.Settings.normalizeSSID(ssidDraft) == TetherCore.Settings.normalizeSSID(model.ssid))
                }
            } footer: {
                Text("パスワードは入れません。一度 Mac から手でつないで、キーチェーンに保存しておいてください。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section {
                LabeledContent("確認の間隔") {
                    HStack(spacing: 4) {
                        TextField("", value: $model.intervalSeconds, format: .number)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 56)
                        Stepper("", value: $model.intervalSeconds, in: TetherCore.Settings.intervalRange, step: 1)
                            .labelsHidden()
                        Text("秒")
                    }
                }
                Text("\(TetherCore.Settings.intervalRange.lowerBound)〜\(TetherCore.Settings.intervalRange.upperBound) 秒。つなぎ直した直後も、この間隔だけあけます")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Toggle("ログイン時に起動", isOn: $model.launchAtLogin)
                if let err = model.loginItemError {
                    Text("⚠️ \(err)")
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
            }
            homeSection
            setupSection
            IPhoneGuideSection()
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .onAppear {
            ssidDraft = model.ssid
            homeDraft = model.homeSSIDs.joined(separator: "\n")
            model.refreshSetup()
        }
        .onChange(of: model.ssid) { _, new in ssidDraft = new }
        // 保存前の編集を消さないよう、書きかけの行に足す
        .onChange(of: model.homeSSIDs) { _, new in
            let merged = TetherCore.Settings.normalizeSSIDList(homeDraft.components(separatedBy: .newlines) + new)
            homeDraft = merged.joined(separator: "\n")
        }
    }

    // MARK: - 家の Wi-Fi

    private var homeSection: some View {
        Section {
            Toggle("🏠 テザリング中に家の Wi-Fi が見えたら戻る", isOn: $model.homeEnabled)
            TextEditor(text: $homeDraft)
                .font(.body.monospaced())
                .frame(height: 64)
            HStack {
                Button("今つないでいる Wi-Fi を足す") { model.addCurrentNetworkToHome() }
                Spacer()
                Button("保存") { model.homeSSIDs = homeDraft.components(separatedBy: .newlines) }
                    .disabled(TetherCore.Settings.normalizeSSIDList(homeDraft.components(separatedBy: .newlines)) == model.homeSSIDs)
            }
            if let msg = model.homeMessage {
                Text(msg).font(.footnote)
            }
        } header: {
            Text("家の Wi-Fi")
        } footer: {
            Text("1行に1つ。上ほど優先します。家の Wi-Fi が見える所で自分でテザリングにしたときは戻しません。近くの Wi-Fi を見回すのに位置情報の許可を使います（位置は読みません）。")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private func saveSSID() {
        model.ssid = TetherCore.Settings.normalizeSSID(ssidDraft) ?? ""
        ssidDraft = model.ssid
    }

    // MARK: - Mac の設定の確認

    private func ssidDetail(_ saved: Bool?) -> String {
        switch saved {
        case nil: "SSID を入れると確認します"
        case true?: "自動接続がオンかは、Wi-Fi 設定の「詳細…」で確かめてください"
        case false?: "一度 Mac から手でつなぐと入ります（パスワードもキーチェーンに残ります）"
        }
    }

    private func sleepDetail(_ s: MacSetupReport) -> String? {
        if s.sleepPreventedByApp { return "アプリ（Insomnia など）がスリープを止めています" }
        guard let m = s.idleSleepMinutes else { return nil }
        return m == 0 ? "スリープしない設定です" : "\(m) 分でスリープします。スリープ中は確認が止まります"
    }

    @ViewBuilder
    private func setupRows(_ s: MacSetupReport) -> some View {
        SetupRow(ok: s.wifiPowerOn, title: "Wi-Fi がオン",
                 detail: s.wifiPowerOn ? nil : "オフの間は、わざと切っているとみなして何もしません",
                 actionTitle: s.wifiPowerOn ? nil : "オンにする") { model.turnWiFiOn() }
        SetupRow(ok: s.ssidSaved, title: "テザリングがよく使うネットワークにある",
                 detail: ssidDetail(s.ssidSaved),
                 actionTitle: "Wi-Fi 設定") { model.open(.wifi) }
        SetupRow(ok: s.sleepOK, title: "スリープしない",
                 detail: sleepDetail(s),
                 actionTitle: s.sleepOK ? nil : "バッテリー設定") { model.open(.battery) }
        SetupRow(ok: model.launchAtLogin, title: "ログイン時に起動",
                 detail: model.launchAtLogin ? nil : "上のスイッチでオンにできます",
                 actionTitle: "ログイン項目") { model.open(.loginItems) }
    }

    private var setupSection: some View {
        Section {
            if let s = model.setup {
                setupRows(s)
            } else {
                ProgressView().controlSize(.small)
            }
            if let err = model.setupError {
                Text("⚠️ \(err)").font(.footnote).foregroundStyle(.red)
            }
        } header: {
            HStack {
                Text("Mac の設定の確認")
                Spacer()
                Button("確認し直す") { model.refreshSetup() }
                    .buttonStyle(.link)
            }
        }
    }
}

/// 確認の1行：記号＋色・名前・説明・ボタン
private struct SetupRow: View {
    let ok: Bool?
    let title: String
    let detail: String?
    let actionTitle: String?
    let action: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Image(systemName: icon).foregroundStyle(color)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let detail {
                    Text(detail).font(.footnote).foregroundStyle(.secondary)
                }
            }
            Spacer()
            if let actionTitle {
                Button(actionTitle, action: action)
            }
        }
    }

    private var icon: String {
        switch ok {
        case true?: "checkmark.circle.fill"
        case false?: "exclamationmark.triangle.fill"
        case nil: "minus.circle"
        }
    }

    private var color: Color {
        switch ok {
        case true?: .green
        case false?: .yellow
        case nil: .gray
        }
    }
}

/// iPhone 側でやっておく設定（読むだけ。アプリからは確かめられない）
private struct IPhoneGuideSection: View {
    private let steps: [(String, String)] = [
        ("「インターネット共有」の「ほかの人の接続を許可」をオン",
         "設定 → モバイル通信 → インターネット共有。この画面を開いたままにすると、つながりやすくなります"),
        ("「互換性を優先」をオン",
         "同じ画面にあります。2.4GHz になり、速さは落ちますが、切れにくく遠くまで届きます"),
        ("「低電力モード」はできればオフ",
         "電池を節約するため、通信が控えめになります"),
        ("テザリングの名前を確かめる",
         "設定 → 一般 → 情報 → 名前。ここで登録する SSID と同じです。名前を変えたら登録し直してください"),
        ("車で CarPlay を使うときは、切れてもそのまま待つ",
         "ワイヤレスの CarPlay は iPhone の Wi-Fi を使うので、つないだ瞬間にインターネット共有が一度切れます。共有が戻れば、このアプリが次の確認でつなぎ直します。早く戻したいときは、確認の間隔を短く（10〜15秒）するか、メニューの「今すぐつなぎ直す」を押してください。切れたままなら、iPhone のインターネット共有の画面を一度開くと戻りやすくなります。ケーブルの CarPlay なら、切れにくくなります"),
        ("できれば iPhone を充電しながら使う",
         "共有は電池を早く使います。電池が少ないと iOS が共有を止めることがあります"),
    ]

    var body: some View {
        Section {
            ForEach(Array(steps.enumerated()), id: \.offset) { i, step in
                HStack(alignment: .firstTextBaseline) {
                    Text("\(i + 1).").monospacedDigit().foregroundStyle(.secondary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(step.0)
                        Text(step.1).font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
        } header: {
            Text("iPhone 側の設定")
        } footer: {
            Text("iPhone は、つないでいる機器がいないと、しばらくして共有を止めます。このアプリは、止まったあとに Mac からつなぎ直します。")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }
}
