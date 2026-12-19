import SwiftUI
import UIKit

struct Composer: View {
    @Binding var text: String
    let isStreaming: Bool
    let onSend: () -> Void
    let onStop: () -> Void

    @Environment(\.colorScheme) private var scheme
    @State private var fieldHeight: CGFloat = 23

    private var canSend: Bool {
        !text.trimmed.isEmpty
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            ZStack(alignment: .topLeading) {
                if text.isEmpty {
                    Text("给 DeepSeek 发消息…")
                        .font(.system(size: 16))
                        .foregroundColor(Theme.subtleText(scheme))
                        .padding(.top, 2)
                        .padding(.leading, 2)
                        .allowsHitTesting(false)
                }

                GrowingTextView(text: $text, height: $fieldHeight)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(height: fieldHeight)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Theme.surface(scheme))
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .stroke(Theme.border(scheme), lineWidth: 1)
            )
            .layoutPriority(1)

            Button(action: {
                if isStreaming {
                    Haptics.light()
                    onStop()
                } else {
                    handleSend()
                }
            }) {
                ZStack {
                    Circle()
                        .fill(isStreaming ? Theme.danger : (canSend ? Theme.accent : Theme.accent.opacity(0.35)))
                        .frame(width: 42, height: 42)
                    Image(systemName: isStreaming ? "stop.fill" : "arrow.up")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(.white)
                }
            }
            .buttonStyle(PressableStyle())
            .disabled(!isStreaming && !canSend)
            .accessibilityLabel(Text(isStreaming ? "停止生成" : "发送"))
        }
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .padding(.bottom, 8)
        .background(Theme.background(scheme))
    }

    private func handleSend() {
        guard !isStreaming, canSend else { return }
        Haptics.light()
        onSend()
    }
}

struct GrowingTextView: UIViewRepresentable {
    @Binding var text: String
    @Binding var height: CGFloat

    private let minHeight: CGFloat = 23
    private let maxHeight: CGFloat = 110

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> UITextView {
        let view = UITextView()
        view.backgroundColor = .clear
        view.font = UIFont.systemFont(ofSize: 16)
        view.textColor = .label
        view.tintColor = UIColor(red: 0.30, green: 0.42, blue: 1.00, alpha: 1.00)
        view.textContainerInset = UIEdgeInsets(top: 2, left: 2, bottom: 2, right: 2)
        view.textContainer.lineFragmentPadding = 0
        view.textContainer.maximumNumberOfLines = 0
        view.textContainer.lineBreakMode = .byWordWrapping
        // 让文字按输入框的宽度换行，而不是把输入框横向撑开。
        view.textContainer.widthTracksTextView = true
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.setContentHuggingPriority(.defaultLow, for: .horizontal)
        view.isScrollEnabled = false
        view.showsVerticalScrollIndicator = false
        view.keyboardDismissMode = .interactive
        view.returnKeyType = .default
        view.enablesReturnKeyAutomatically = false
        view.autocorrectionType = .yes
        view.smartQuotesType = .no
        view.smartDashesType = .no
        view.delegate = context.coordinator
        view.text = text
        view.accessibilityLabel = "消息输入框"
        return view
    }

    func updateUIView(_ uiView: UITextView, context: Context) {
        context.coordinator.parent = self

        if uiView.text != text {
            uiView.text = text
            if let position = uiView.position(from: uiView.beginningOfDocument, offset: text.utf16.count) {
                uiView.selectedTextRange = uiView.textRange(from: position, to: position)
            }
        }

        context.coordinator.updateHeight(uiView)
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: GrowingTextView

        init(_ parent: GrowingTextView) {
            self.parent = parent
        }

        func textViewDidChange(_ textView: UITextView) {
            parent.text = textView.text ?? ""
            updateHeight(textView)
        }

        func updateHeight(_ textView: UITextView) {
            let screenWidth = UIScreen.main.bounds.width
            // 可用宽度 = 屏幕宽度 - 页面横向 24 - 按钮 42 - 间距 8 - 输入框横向内边距 28。
            let width = textView.bounds.width > 0 ? textView.bounds.width : max(screenWidth - 102, 160)
            let fitting = textView.sizeThatFits(CGSize(width: width, height: CGFloat.greatestFiniteMagnitude))
            let target = min(max(ceil(fitting.height), parent.minHeight), parent.maxHeight)

            if textView.isScrollEnabled != (target >= parent.maxHeight - 0.5) {
                textView.isScrollEnabled = target >= parent.maxHeight - 0.5
            }

            guard abs(parent.height - target) > 0.5 else { return }

            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                if abs(self.parent.height - target) > 0.5 {
                    self.parent.height = target
                }
            }
        }
    }
}
