import SwiftUI

private enum ChatSheet: Identifiable {
    case settings
    case conversations
    case edit(messageID: UUID, originalText: String)
    case usage(ChatMessage)

    var id: String {
        switch self {
        case .settings:
            return "settings"
        case .conversations:
            return "conversations"
        case .edit(let messageID, _):
            return "edit-\(messageID.uuidString)"
        case .usage(let message):
            return "usage-\(message.id.uuidString)"
        }
    }
}

struct ChatView: View {
    @EnvironmentObject private var apiKeys: APIKeyStore
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var store: ChatController
    @Environment(\.colorScheme) private var scheme

    @State private var input = ""
    @State private var activeSheet: ChatSheet?

    // Only a window of the active conversation path is kept in the view tree.
    // Older pages are appended when the user scrolls up to the top.
    private static let messagePageSize = 24
    @State private var windowConversationID: UUID?
    @State private var windowStartIndex = 0
    @State private var windowGeneration = 0
    @State private var canLoadEarlier = false
    @State private var isLoadingEarlier = false

    private var alertBinding: Binding<Bool> {
        Binding(
            get: { store.alertMessage != nil },
            set: { showing in
                if !showing {
                    store.alertMessage = nil
                }
            }
        )
    }

    var body: some View {
        ZStack {
            Theme.background(scheme)
                .edgesIgnoringSafeArea(.all)

            VStack(spacing: 0) {
                header

                Divider().opacity(0.5)

                if store.current.messages.isEmpty {
                    emptyState
                } else {
                    messageArea
                }

                Divider().opacity(0.5)

                Composer(
                    text: $input,
                    isStreaming: store.isStreaming,
                    onSend: send,
                    onStop: stop
                )
            }
        }
        .accentColor(Theme.accent)
        .sheet(item: $activeSheet) { sheet in
            sheetView(for: sheet)
                .preferredColorScheme(settings.appearance.colorScheme)
        }
        .alert(isPresented: alertBinding) {
            Alert(
                title: Text("提示"),
                message: Text(store.alertMessage ?? ""),
                dismissButton: .default(Text("知道了"))
            )
        }
        .onChange(of: store.current.id) { _ in
            input = ""
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 8) {
            ZStack {
                HStack {
                    Button(action: { activeSheet = .conversations }) {
                        Image(systemName: "list.bullet")
                            .font(.system(size: 17, weight: .medium))
                            .foregroundColor(Theme.textPrimary(scheme))
                            .frame(width: 40, height: 40)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PlainButtonStyle())
                    .disabled(store.isStreaming)
                    .opacity(store.isStreaming ? 0.35 : 1)
                    .accessibilityLabel(Text("对话记录"))

                    Spacer()

                    Button(action: { activeSheet = .settings }) {
                        Image(systemName: "gear")
                            .font(.system(size: 17, weight: .medium))
                            .foregroundColor(Theme.textPrimary(scheme))
                            .frame(width: 40, height: 40)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(PlainButtonStyle())
                    .accessibilityLabel(Text("设置"))
                }

                Menu {
                    ForEach(ChatModel.allCases) { model in
                        Button(action: {
                            settings.model = model
                            Haptics.light()
                        }) {
                            Text(model.displayName + (settings.model == model ? " ✓" : ""))
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(settings.model.displayName)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundColor(Theme.textPrimary(scheme))
                        Image(systemName: "chevron.down")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(Theme.subtleText(scheme))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .contentShape(Rectangle())
                }
                .accessibilityLabel(Text("切换模型，当前 \(settings.model.displayName)"))
            }

            HStack(spacing: 8) {
                ToggleChip(icon: "globe", title: "联网", isOn: settings.webSearchEnabled) {
                    settings.webSearchEnabled.toggle()
                }
                ToggleChip(icon: "lightbulb", title: "深度思考", isOn: settings.thinkingEnabled) {
                    settings.thinkingEnabled.toggle()
                }
                Spacer(minLength: 0)
            }

            if settings.model == .pro && settings.webSearchEnabled {
                Text("4 Pro 可能不支持联网工具，建议使用 4.1 Flash。")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.warning)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 7)
                    .background(Theme.warning.opacity(0.10))
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
        .padding(.bottom, 8)
        .contentShape(Rectangle())
        .simultaneousGesture(
            TapGesture().onEnded {
                hideKeyboard()
            }
        )
    }

    // MARK: - Sheets

    @ViewBuilder
    private func sheetView(for sheet: ChatSheet) -> some View {
        switch sheet {
        case .settings:
            SettingsView()
                .environmentObject(apiKeys)
                .environmentObject(settings)
                .environmentObject(store)
        case .conversations:
            ConversationListView()
                .environmentObject(store)
        case .edit(let messageID, let originalText):
            EditMessageView(initialText: originalText) { newText in
                submitEdit(messageID: messageID, text: newText)
            }
        case .usage(let message):
            UsageDetailView(message: message)
        }
    }

    // MARK: - Messages

    private var messageArea: some View {
        let messages = store.current.messages
        let start = windowStart(for: messages.count)
        let visibleMessages = start < messages.count ? Array(messages[start...]) : []
        let anchorID = start < messages.count ? messages[start].id : nil

        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    if start > 0,
                       canLoadEarlier,
                       windowConversationID == store.current.id,
                       let earlierAnchorID = anchorID {
                        earlierMessagesLoader(
                            proxy: proxy,
                            anchorID: earlierAnchorID,
                            currentStart: start
                        )
                        .id("load-earlier-\(start)")
                    }

                    ForEach(visibleMessages) { message in
                        MessageRow(
                            message: message,
                            versionInfo: store.versionInfo(for: message.id),
                            isInteractionDisabled: store.isStreaming,
                            onEdit: {
                                activeSheet = .edit(messageID: message.id, originalText: message.content)
                            },
                            onRegenerate: {
                                regenerate(message)
                            },
                            onShowUsage: {
                                activeSheet = .usage(message)
                            },
                            onPreviousVersion: {
                                _ = store.selectVersion(of: message.id, direction: -1)
                            },
                            onNextVersion: {
                                _ = store.selectVersion(of: message.id, direction: 1)
                            }
                        )
                        .id(message.id)
                    }

                    Color.clear
                        .frame(height: 1)
                        .id("bottom")
                }
                .padding(.horizontal, 16)
                .padding(.top, 14)
                .padding(.bottom, 8)
            }
            .onAppear {
                if windowConversationID != store.current.id {
                    prepareWindow(proxy)
                } else {
                    scrollToBottom(proxy)
                }
            }
            .onChange(of: store.scrollTick) { _ in
                handleScrollTick(proxy)
            }
            .onChange(of: store.current.id) { _ in
                prepareWindow(proxy)
            }
            .contentShape(Rectangle())
            .simultaneousGesture(
                TapGesture().onEnded {
                    hideKeyboard()
                }
            )
        }
    }

    private func earlierMessagesLoader(
        proxy: ScrollViewProxy,
        anchorID: UUID,
        currentStart: Int
    ) -> some View {
        Button(action: {
            loadEarlierMessages(proxy: proxy, anchorID: anchorID, currentStart: currentStart)
        }) {
            HStack(spacing: 6) {
                ProgressView()
                    .progressViewStyle(
                        CircularProgressViewStyle(tint: Theme.subtleText(scheme))
                    )
                    .scaleEffect(0.65)
                Text("加载更早消息")
                    .font(.system(size: 12))
                    .foregroundColor(Theme.subtleText(scheme))
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(PlainButtonStyle())
        .accessibilityLabel(Text("加载更早消息"))
        .onAppear {
            loadEarlierMessages(proxy: proxy, anchorID: anchorID, currentStart: currentStart)
        }
    }

    private var emptyState: some View {
        ScrollView {
            VStack(spacing: 16) {
                BrandMark(size: 64)
                    .padding(.top, 34)

                Text("今天想聊些什么？")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(Theme.textPrimary(scheme))

                Text("输入问题开始对话。需要实时信息时打开联网，复杂问题可开启深度思考。")
                    .font(.system(size: 14))
                    .foregroundColor(Theme.subtleText(scheme))
                    .multilineTextAlignment(.center)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)

                VStack(spacing: 10) {
                    SuggestionRow(
                        icon: "globe",
                        title: "联网搜索",
                        detail: "打开上方的联网开关，让 DeepSeek 在服务端搜索网页并给出引用。"
                    )
                    SuggestionRow(
                        icon: "lightbulb",
                        title: "深度思考",
                        detail: "开启后会先展示思考过程，适合推理、写作与代码任务。"
                    )
                    SuggestionRow(
                        icon: "bolt.fill",
                        title: "切换模型",
                        detail: "点击顶部模型名称，在 4.1 Flash 与 4 Pro 之间切换。"
                    )
                    SuggestionRow(
                        icon: "arrow.clockwise",
                        title: "修改与重新生成",
                        detail: "点击自己消息下方的「修改」修订提问，点击回复下方的「重新生成」获得另一个答案，左右箭头可切换不同版本。"
                    )
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
            .frame(maxWidth: 520)
            .frame(maxWidth: .infinity)
        }
        .contentShape(Rectangle())
        .simultaneousGesture(
            TapGesture().onEnded {
                hideKeyboard()
            }
        )
    }

    // MARK: - Actions

    private func send() {
        let text = input.trimmed
        guard !text.isEmpty, !store.isStreaming else { return }

        let key = currentKey()
        guard !key.isEmpty else { return }

        input = ""
        store.send(
            text: text,
            model: settings.model,
            webSearch: settings.webSearchEnabled,
            thinking: settings.thinkingEnabled,
            apiKey: key
        )
    }

    private func submitEdit(messageID: UUID, text: String) {
        guard !store.isStreaming else { return }
        let key = currentKey()
        guard !key.isEmpty else { return }

        store.editUserMessage(
            messageID: messageID,
            text: text,
            model: settings.model,
            webSearch: settings.webSearchEnabled,
            thinking: settings.thinkingEnabled,
            apiKey: key
        )
    }

    private func regenerate(_ message: ChatMessage) {
        guard !store.isStreaming else { return }
        let key = currentKey()
        guard !key.isEmpty else { return }

        store.regenerate(
            messageID: message.id,
            model: settings.model,
            webSearch: settings.webSearchEnabled,
            thinking: settings.thinkingEnabled,
            apiKey: key
        )
    }

    private func currentKey() -> String {
        let key = apiKeys.apiKey.trimmed
        if key.isEmpty {
            store.alertMessage = "请先在设置中填写 DeepSeek API Key"
        }
        return key
    }

    private func stop() {
        store.stop()
    }

    private func windowStart(for messageCount: Int) -> Int {
        guard messageCount > 0 else { return 0 }
        let tailStart = max(0, messageCount - Self.messagePageSize)
        guard windowConversationID == store.current.id else { return tailStart }
        return min(max(windowStartIndex, 0), tailStart)
    }

    private func prepareWindow(_ proxy: ScrollViewProxy) {
        windowGeneration += 1
        let generation = windowGeneration
        let conversationID = store.current.id

        windowConversationID = conversationID
        windowStartIndex = max(0, store.current.messages.count - Self.messagePageSize)
        canLoadEarlier = false
        isLoadingEarlier = false

        DispatchQueue.main.async {
            guard windowGeneration == generation, store.current.id == conversationID else { return }
            proxy.scrollTo("bottom", anchor: .bottom)

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                guard windowGeneration == generation, store.current.id == conversationID else { return }
                canLoadEarlier = true
            }
        }
    }

    private func loadEarlierMessages(
        proxy: ScrollViewProxy,
        anchorID: UUID,
        currentStart: Int
    ) {
        guard canLoadEarlier,
              !isLoadingEarlier,
              currentStart > 0,
              windowConversationID == store.current.id else { return }

        let generation = windowGeneration
        let conversationID = store.current.id
        let newStart = max(0, currentStart - Self.messagePageSize)

        isLoadingEarlier = true
        windowStartIndex = newStart

        DispatchQueue.main.async {
            guard windowGeneration == generation,
                  windowConversationID == conversationID,
                  store.current.id == conversationID else {
                if windowGeneration == generation {
                    isLoadingEarlier = false
                }
                return
            }

            proxy.scrollTo(anchorID, anchor: .top)

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
                guard windowGeneration == generation, store.current.id == conversationID else { return }
                isLoadingEarlier = false
            }
        }
    }

    private func handleScrollTick(_ proxy: ScrollViewProxy) {
        let target = store.scrollTargetID
        if store.scrollTargetID != nil {
            store.scrollTargetID = nil
        }

        DispatchQueue.main.async {
            let conversationID = store.current.id
            let tailStart = max(0, store.current.messages.count - Self.messagePageSize)

            if let target = target {
                if windowStartIndex > tailStart {
                    windowStartIndex = tailStart
                }
                proxy.scrollTo(target, anchor: .center)
                return
            }

            guard windowConversationID == conversationID, windowStartIndex == tailStart else {
                windowGeneration += 1
                let generation = windowGeneration

                windowConversationID = conversationID
                windowStartIndex = tailStart
                canLoadEarlier = false
                isLoadingEarlier = false

                DispatchQueue.main.async {
                    guard windowGeneration == generation, store.current.id == conversationID else { return }
                    proxy.scrollTo("bottom", anchor: .bottom)

                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                        guard windowGeneration == generation, store.current.id == conversationID else { return }
                        canLoadEarlier = true
                    }
                }
                return
            }

            proxy.scrollTo("bottom", anchor: .bottom)
        }
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy) {
        DispatchQueue.main.async {
            proxy.scrollTo("bottom", anchor: .bottom)
        }
    }
}
