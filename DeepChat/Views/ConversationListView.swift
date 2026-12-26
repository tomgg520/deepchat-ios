import SwiftUI
import UIKit

struct ConversationListView: View {
    @EnvironmentObject private var store: ChatController
    @Environment(\.presentationMode) private var presentation
    @Environment(\.colorScheme) private var scheme

    @State private var renameTarget: Conversation?
    @State private var renameText = ""

    var body: some View {
        ZStack {
            NavigationView {
                ZStack {
                    Theme.background(scheme)
                        .edgesIgnoringSafeArea(.all)

                    VStack(spacing: 0) {
                        if store.isStreaming {
                            streamingNotice
                        }

                        if store.conversations.isEmpty {
                            emptyState
                        } else {
                            conversationList
                        }
                    }
                }
                .navigationTitle("对话记录")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("完成") {
                            presentation.wrappedValue.dismiss()
                        }
                    }
                    ToolbarItem(placement: .navigationBarTrailing) {
                        Button(action: {
                            store.newConversation()
                            presentation.wrappedValue.dismiss()
                        }) {
                            Image(systemName: "square.and.pencil")
                        }
                        .disabled(store.isStreaming)
                        .accessibilityLabel(Text("新建对话"))
                    }
                }
            }
            .navigationViewStyle(StackNavigationViewStyle())

            if renameTarget != nil {
                renameOverlay
                    .zIndex(1)
            }
        }
        .accentColor(Theme.accent)
    }

    // MARK: - List

    private var streamingNotice: some View {
        HStack(spacing: 8) {
            Image(systemName: "hourglass")
                .font(.system(size: 12, weight: .semibold))
            Text("正在生成回复，暂时无法切换、重命名或删除对话。")
                .font(.system(size: 12))
            Spacer(minLength: 0)
        }
        .foregroundColor(Theme.warning)
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(Theme.warning.opacity(0.10))
    }

    private var conversationList: some View {
        List {
            ForEach(store.conversations) { conversation in
                Button(action: { select(conversation) }) {
                    conversationRow(conversation)
                }
                .buttonStyle(PlainButtonStyle())
                .disabled(store.isStreaming)
                .listRowBackground(Theme.surface(scheme))
                .simultaneousGesture(
                    LongPressGesture(minimumDuration: 0.45)
                        .onEnded { _ in
                            beginRenaming(conversation)
                        }
                )
                .accessibilityAction(named: Text("重命名")) {
                    beginRenaming(conversation)
                }
            }
            .onDelete(perform: deleteConversations)
        }
        .listStyle(PlainListStyle())
        .background(Theme.background(scheme).edgesIgnoringSafeArea(.all))
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Spacer(minLength: 0)

            BrandMark(size: 62)

            Text("还没有对话")
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(Theme.textPrimary(scheme))

            Text("发送第一条消息后，对话会自动保存在这里。")
                .font(.system(size: 13))
                .foregroundColor(Theme.subtleText(scheme))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 30)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func conversationRow(_ conversation: Conversation) -> some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(conversation.title)
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(Theme.textPrimary(scheme))
                        .lineLimit(1)

                    if conversation.id == store.current.id {
                        Text("当前")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(Theme.accent)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Theme.accent.opacity(0.12))
                            .clipShape(Capsule())
                    }
                }

                Text(conversation.previewText)
                    .font(.system(size: 12.5))
                    .foregroundColor(Theme.subtleText(scheme))
                    .lineLimit(1)

                HStack(spacing: 5) {
                    Text(Format.relativeTime(conversation.lastMessageDate))
                    Text("·")
                    Text("\(conversation.messages.count) 条消息")
                }
                .font(.system(size: 11))
                .foregroundColor(Theme.subtleText(scheme))
            }

            Spacer(minLength: 6)

            if conversation.id == store.current.id {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 16))
                    .foregroundColor(Theme.accent)
                    .padding(.top, 2)
            }
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    // MARK: - Actions

    private func select(_ conversation: Conversation) {
        guard renameTarget == nil, !store.isStreaming else { return }
        store.switchConversation(conversation.id)
        presentation.wrappedValue.dismiss()
    }

    private func deleteConversations(at offsets: IndexSet) {
        guard !store.isStreaming else { return }
        let ids = offsets.map { store.conversations[$0].id }
        for id in ids {
            store.deleteConversation(id)
        }
    }

    // MARK: - Rename

    private var cleanedRenameText: String {
        renameText.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }

    private var canSaveRename: Bool {
        guard let target = renameTarget else { return false }
        let candidate = cleanedRenameText
        return !candidate.isEmpty && candidate != target.title
    }

    private func beginRenaming(_ conversation: Conversation) {
        guard !store.isStreaming else { return }
        Haptics.medium()
        renameText = conversation.title
        renameTarget = conversation
    }

    private func cancelRenaming() {
        renameTarget = nil
        renameText = ""
    }

    private func saveRenaming() {
        guard let target = renameTarget else { return }
        let candidate = cleanedRenameText
        guard !candidate.isEmpty, candidate != target.title else { return }
        store.renameConversation(target.id, title: candidate)
        Haptics.success()
        renameTarget = nil
        renameText = ""
    }

    private var renameOverlay: some View {
        ZStack {
            Color.black
                .opacity(scheme == .dark ? 0.58 : 0.38)
                .edgesIgnoringSafeArea(.all)
                .onTapGesture { cancelRenaming() }

            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    Image(systemName: "pencil")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundColor(Theme.accent)
                    Text("重命名对话")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundColor(Theme.textPrimary(scheme))
                    Spacer(minLength: 0)
                }

                Text("给这段对话起一个更容易辨认的标题。")
                    .font(.system(size: 12.5))
                    .foregroundColor(Theme.subtleText(scheme))
                    .fixedSize(horizontal: false, vertical: true)

                RenameTextField(text: $renameText, onCommit: saveRenaming)
                    .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(Theme.background(scheme))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(Theme.border(scheme), lineWidth: 1)
                            .allowsHitTesting(false)
                    )

                HStack(spacing: 10) {
                    Button(action: cancelRenaming) {
                        Text("取消")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(Theme.textPrimary(scheme))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(Theme.surfaceAlt(scheme))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(PressableStyle())

                    Button(action: saveRenaming) {
                        Text("保存")
                    }
                    .buttonStyle(PrimaryButtonStyle(enabled: canSaveRename))
                    .disabled(!canSaveRename)
                }
            }
            .padding(18)
            .frame(maxWidth: 340)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Theme.surface(scheme))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Theme.border(scheme), lineWidth: 1)
                    .allowsHitTesting(false)
            )
            .shadow(color: Color.black.opacity(scheme == .dark ? 0.45 : 0.18),
                    radius: 24, x: 0, y: 10)
            .padding(.horizontal, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Rename text field

/// UIKit-backed text field so the rename dialog can summon and focus the
/// keyboard reliably on iOS 14. SwiftUI's TextField inside this dimmed overlay
/// did not always become first responder when tapped.
private struct RenameTextField: UIViewRepresentable {
    @Binding var text: String
    let onCommit: () -> Void

    func makeUIView(context: Context) -> AutoFocusTextField {
        let field = AutoFocusTextField()
        field.delegate = context.coordinator
        field.placeholder = "输入对话标题"
        field.font = .systemFont(ofSize: 16)
        field.textColor = .label
        field.backgroundColor = .clear
        field.borderStyle = .none
        field.returnKeyType = .done
        field.clearButtonMode = .whileEditing
        field.autocorrectionType = .no
        field.autocapitalizationType = .none
        field.spellCheckingType = .no
        field.enablesReturnKeyAutomatically = false
        field.addTarget(context.coordinator,
                        action: #selector(Coordinator.textChanged(_:)),
                        for: .editingChanged)
        return field
    }

    func updateUIView(_ field: AutoFocusTextField, context: Context) {
        if field.text != text {
            field.text = text
        }
        context.coordinator.parent = self
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: RenameTextField

        init(_ parent: RenameTextField) {
            self.parent = parent
        }

        @objc func textChanged(_ sender: UITextField) {
            parent.text = sender.text ?? ""
        }

        func textFieldShouldReturn(_ textField: UITextField) -> Bool {
            parent.onCommit()
            textField.resignFirstResponder()
            return true
        }
    }
}

private final class AutoFocusTextField: UITextField {
    private var didAutoFocus = false

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil, !didAutoFocus else { return }
        didAutoFocus = true

        // Wait until this field is attached to the window before requesting
        // first responder status; otherwise iOS 14 silently ignores it.
        DispatchQueue.main.async { [weak self] in
            _ = self?.becomeFirstResponder()
        }
        // If the sheet's presentation transition is still running, the first
        // request can be dropped by UIKit. Retry once after it settles.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            guard let self = self,
                  self.window != nil,
                  !self.isFirstResponder else { return }
            _ = self.becomeFirstResponder()
        }
    }
}
