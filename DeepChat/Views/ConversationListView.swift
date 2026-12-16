import SwiftUI

struct ConversationListView: View {
    @EnvironmentObject private var store: ChatController
    @Environment(\.presentationMode) private var presentation
    @Environment(\.colorScheme) private var scheme

    var body: some View {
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
        .accentColor(Theme.accent)
    }

    // MARK: - List

    private var streamingNotice: some View {
        HStack(spacing: 8) {
            Image(systemName: "hourglass")
                .font(.system(size: 12, weight: .semibold))
            Text("正在生成回复，暂时无法切换或删除对话。")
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
        guard !store.isStreaming else { return }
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
}
