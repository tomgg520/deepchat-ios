import SwiftUI
import UIKit

struct EditMessageView: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.presentationMode) private var presentation

    private let initialText: String
    private let onSave: (String) -> Void

    @State private var text: String

    init(initialText: String, onSave: @escaping (String) -> Void) {
        self.initialText = initialText
        self.onSave = onSave
        _text = State(initialValue: initialText)
        // iOS 14's TextEditor is backed by a UITextView with an opaque white
        // background. Make it transparent so our themed card color shows.
        UITextView.appearance().backgroundColor = .clear
    }

    private var trimmedText: String { text.trimmed }
    private var canSave: Bool {
        !trimmedText.isEmpty && trimmedText != initialText.trimmed
    }

    var body: some View {
        NavigationView {
            VStack(alignment: .leading, spacing: 12) {
                Text("保存后会把修改后的内容作为新版本并重新生成回复；原文和后续回复仍会保留，可在消息下方切换。")
                    .font(.system(size: 12.5))
                    .foregroundColor(Theme.subtleText(scheme))
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)

                ZStack(alignment: .topLeading) {
                    if text.isEmpty {
                        Text("输入修改后的内容…")
                            .font(.system(size: 16))
                            .foregroundColor(Theme.subtleText(scheme))
                            .padding(.horizontal, 13)
                            .padding(.vertical, 15)
                            .allowsHitTesting(false)
                    }

                    TextEditor(text: $text)
                        .font(.system(size: 16))
                        .foregroundColor(Theme.textPrimary(scheme))
                        .padding(6)
                        .accentColor(Theme.accent)
                }
                .frame(minHeight: 180)
                .background(Theme.surface(scheme))
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(Theme.border(scheme), lineWidth: 1)
                )

                HStack {
                    Text("保存后自动重新生成")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.subtleText(scheme))
                    Spacer()
                    Text("\(text.count) 字")
                        .font(.system(size: 11).monospacedDigit())
                        .foregroundColor(Theme.subtleText(scheme))
                }

                Spacer(minLength: 0)
            }
            .padding(16)
            .background(Theme.background(scheme).edgesIgnoringSafeArea(.all))
            .navigationTitle("修改消息")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        presentation.wrappedValue.dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        save()
                    }
                    .disabled(!canSave)
                }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .accentColor(Theme.accent)
    }

    private func save() {
        guard canSave else { return }
        let value = trimmedText
        Haptics.light()
        presentation.wrappedValue.dismiss()
        onSave(value)
    }
}
