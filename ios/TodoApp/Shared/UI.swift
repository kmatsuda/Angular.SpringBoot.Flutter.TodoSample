import SwiftUI

// 画面で共通に使う部品（Flutter 版の shared/ui.dart に相当）

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255)
    }

    static let pageBackground = Color(hex: 0xF4F5F7)
    static let header = Color(hex: 0x1F2937)
    static let danger = Color(hex: 0xC62828)
    static let border = Color(hex: 0xCCCCCC)
    static let hint = Color(hex: 0x666666)
}

/// 画面の本体。スクロールできる縦並び。スクロールを始めるとキーボードを閉じる
struct PageBody<Content: View>: View {
    var maxWidth: CGFloat = 480
    var subtitle: Text?
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if let subtitle {
                    subtitle.font(.subheadline).foregroundStyle(Color.hint)
                }
                content
            }
            .frame(maxWidth: maxWidth, alignment: .leading)
            .padding(16)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.always)
        .scrollDismissesKeyboard(.immediately)
        .background(Color.pageBackground)
    }
}

/// 白いカード
struct SectionCard<Content: View>: View {
    var title: String?
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let title {
                Text(title).font(.headline)
            }
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white, in: RoundedRectangle(cornerRadius: 8))
        .shadow(color: .black.opacity(0.06), radius: 2, y: 1)
    }
}

/// 説明文。`hint` は補足（小さめ・灰色）
struct Paragraph: View {
    let text: Text
    var hint = false

    init(_ string: String, hint: Bool = false) {
        text = Text(string)
        self.hint = hint
    }

    init(_ text: Text, hint: Bool = false) {
        self.text = text
        self.hint = hint
    }

    var body: some View {
        text
            .font(hint ? .footnote : .body)
            .foregroundStyle(hint ? Color.hint : .primary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// `value` を太字にして `before` と `after` の間に入れた文
func boldText(_ before: String = "", _ value: String, _ after: String = "") -> Text {
    Text("\(before)\(Text(value).bold())\(after)")
}

/// エラー（赤）・お知らせ（緑）の枠
struct MessageBox: View {
    enum Kind { case alert, notice }

    let kind: Kind
    let text: Text

    init(alert: String) {
        kind = .alert
        text = Text(alert)
    }

    init(notice: String) {
        kind = .notice
        text = Text(notice)
    }

    init(notice: Text) {
        kind = .notice
        text = notice
    }

    var body: some View {
        let (fg, bg) =
            kind == .alert ? (Color(hex: 0xB71C1C), Color(hex: 0xFDECEA)) : (Color(hex: 0x1B5E20), Color(hex: 0xE8F5E9))
        text
            .font(.callout)
            .foregroundStyle(fg)
            .fixedSize(horizontal: false, vertical: true)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(bg, in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(fg.opacity(0.3)))
            .accessibilityAddTraits(kind == .alert ? .isStaticText : [])
    }
}

/// 入力欄。入力を始めた後か、送信ボタンを押した後（`showErrors`）にエラーを表示する
struct FormField: View {
    let label: String
    @Binding var text: String
    var hint = ""
    var helper: String?
    var secure = false
    var keyboard: UIKeyboardType = .default
    var contentType: UITextContentType?
    /// 複数行の入力欄にするときの行数
    var lines: ClosedRange<Int>?
    /// 数字だけを入力させるときの最大桁数
    var digits: Int?
    var autocorrect = false
    var large = false
    var submitLabel: SubmitLabel = .next
    var showErrors = false
    var validate: (String) -> String? = { _ in nil }
    var onSubmit: () -> Void = {}

    @State private var edited = false

    private var error: String? {
        edited || showErrors ? validate(text) : nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.subheadline).foregroundStyle(Color.hint)
            input
                .foregroundStyle(.black)
                .font(large ? .title2.monospacedDigit() : .body)
                .tracking(large ? 8 : 0)
                .keyboardType(keyboard)
                .textContentType(contentType)
                .textInputAutocapitalization(autocorrect ? .sentences : .never)
                .autocorrectionDisabled(!autocorrect)
                .submitLabel(submitLabel)
                .onSubmit(onSubmit)
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(.white, in: RoundedRectangle(cornerRadius: 6))
                .overlay(RoundedRectangle(cornerRadius: 6).stroke(error == nil ? Color.border : Color.danger))
                .accessibilityLabel(label)
            if let error {
                Text(error).font(.caption).foregroundStyle(Color.danger)
            } else if let helper {
                Text(helper).font(.caption).foregroundStyle(Color.hint)
            }
        }
        .onChange(of: text) { _, value in
            edited = true
            if let digits {
                let filtered = String(value.filter(\.isASCII).filter(\.isNumber).prefix(digits))
                if filtered != value { text = filtered }
            }
        }
    }

    @ViewBuilder
    private var input: some View {
        if secure {
            SecureField(hint, text: $text)
        } else if let lines {
            TextField(hint, text: $text, axis: .vertical).lineLimit(lines)
        } else {
            TextField(hint, text: $text)
        }
    }
}

/// チェックボックス
struct CheckboxRow: View {
    let label: String
    @Binding var isOn: Bool
    var error: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button {
                isOn.toggle()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: isOn ? "checkmark.square.fill" : "square")
                        .font(.title3)
                        .foregroundStyle(isOn ? Color.accentColor : Color.hint)
                    Text(label).foregroundStyle(.primary)
                }
            }
            .buttonStyle(.plain)
            .accessibilityAddTraits(isOn ? .isSelected : [])
            if let error {
                Text(error).font(.caption).foregroundStyle(Color.danger)
            }
        }
    }
}

/// 送信ボタン。`busy` の間は押せず、くるくるを出す
struct PrimaryButton: View {
    let label: String
    var busy = false
    var danger = false
    let action: () async -> Void

    var body: some View {
        Button {
            Task { await action() }
        } label: {
            ZStack {
                Text(label).opacity(busy ? 0 : 1)
                if busy { ProgressView().tint(.white) }
            }
            .frame(maxWidth: .infinity, minHeight: 32)
        }
        .buttonStyle(.borderedProminent)
        .tint(danger ? Color.danger : Color.accentColor)
        .disabled(busy)
        .padding(.top, 4)
    }
}

/// 枠線だけのボタン
struct OutlineButton: View {
    let label: String
    var systemImage: String?
    var disabled = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                if let systemImage {
                    Label(label, systemImage: systemImage)
                } else {
                    Text(label)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 28)
        }
        .buttonStyle(.bordered)
        .disabled(disabled)
    }
}

/// 画面下部のリンクの並び
struct LinkList: View {
    let links: [(String, () -> Void)]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(links.indices, id: \.self) { index in
                Button(links[index].0, action: links[index].1)
                    .font(.callout)
            }
        }
        .padding(.top, 4)
    }
}

extension View {
    /// ナビゲーションバー（Flutter 版の AppBar と同じ濃い色）
    func appNavigationBar(_ title: String) -> some View {
        navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(Color.header, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbarColorScheme(.dark, for: .navigationBar)
    }

    /// 確認ダイアログ（削除・退会など）
    /// `detail` はタイトルの下に出す補足
    func confirmDialog(
        _ message: String, detail: String? = nil, ok: String, cancel: String = "キャンセル", isPresented: Binding<Bool>,
        action: @escaping () -> Void
    ) -> some View {
        alert(message, isPresented: isPresented) {
            Button(ok, role: .destructive, action: action)
            Button(cancel, role: .cancel) {}
        } message: {
            if let detail { Text(detail) }
        }
    }
}
