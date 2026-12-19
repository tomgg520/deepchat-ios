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

/// 底部标记相对滚动视口底部的距离，用来判断用户是否停留在最新消息处。
private struct ChatBottomDistanceKey: PreferenceKey {
    static var defaultValue: CGFloat = .greatestFiniteMagnitude
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = min(value, nextValue())
    }
}

/// 不参与视图刷新的滚动状态；放在引用类型里避免拖动时每帧触发 SwiftUI 重绘。
private final class ChatScrollMetrics {
    var distanceToBottom: CGFloat = .greatestFiniteMagnitude
    var isBottomScrollScheduled = false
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
    /// 切换 / 首次显示对话时，先隐藏列表，等滚动到底部后再显示，避免先闪现顶部再跳到底部。
    @State private var isWindowPositioned = false

    // 生成时只有用户仍在底部才自动跟随新文字；用户上滑阅读历史时暂停跟随。
    private static let bottomFollowThreshold: CGFloat = 48
    @State private var autoFollowOutput = true
    @State private var isUserDragging = false
    @State private var scrollMetrics = ChatScrollMetrics()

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
        let contentReady = isWindowPositioned && windowConversationID == store.current.id

        return GeometryReader { viewport in
            ScrollViewReader { proxy in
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
                                scheme: scheme,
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
                            .equatable()
                            .id(message.id)
                        }

                        Color.clear
                            .frame(height: 1)
                            .id("bottom")
                            .background(
                                GeometryReader { marker in
                                    Color.clear.preference(
                                        key: ChatBottomDistanceKey.self,
                                        value: max(0, marker.frame(in: .named("chatScroll")).maxY - viewport.size.height)
                                    )
                                }
                            )
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 8)
                }
                .coordinateSpace(name: "chatScroll")
                .onAppear {
                    // onAppear 也会在空对话 -> 有消息、或从空对话切回已有对话时触发；
                    // 每次都重新定位到当前活动分支的底部。
                    prepareWindow(proxy)
                }
                .onChange(of: store.scrollTick) { _ in
                    handleScrollTick(proxy)
                }
                .onChange(of: store.current.id) { _ in
                    prepareWindow(proxy)
                }
                .onDisappear {
                    // 离开消息列表（例如切换到空对话）时取消未完成的定位，防止状态残留。
                    windowGeneration += 1
                    isWindowPositioned = false
                }
                .opacity(contentReady ? 1 : 0)
                .allowsHitTesting(contentReady)
                .contentShape(Rectangle())
                .simultaneousGesture(
                    TapGesture().onEnded {
                        hideKeyboard()
                    }
                )
                .simultaneousGesture(
                    DragGesture(minimumDistance: 4)
                        .onChanged(handleDragChanged)
                        .onEnded(handleDragEnded)
                )
                .onPreferenceChange(ChatBottomDistanceKey.self) { distance in
                    updateBottomDistance(distance)
                }
            }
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

        autoFollowOutput = true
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

        autoFollowOutput = true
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

        autoFollowOutput = true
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
        isWindowPositioned = false
        autoFollowOutput = true
        isUserDragging = false
        scrollMetrics.distanceToBottom = .greatestFiniteMagnitude
        scrollMetrics.isBottomScrollScheduled = false

        DispatchQueue.main.async {
            guard windowGeneration == generation, store.current.id == conversationID else { return }
            proxy.scrollTo("bottom", anchor: .bottom)

            // 等 SwiftUI 真正应用底部滚动后再显示列表，避免先闪现顶部内容。
            DispatchQueue.main.async {
                guard windowGeneration == generation, store.current.id == conversationID else { return }
                isWindowPositioned = true
            }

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

        if let target = target {
            DispatchQueue.main.async {
                guard store.current.messages.contains(where: { $0.id == target }) else { return }
                proxy.scrollTo(target, anchor: .center)
            }
            return
        }

        // 用户正在阅读历史时不再把列表拽回底部；只有仍停留在底部才跟随新内容。
        guard autoFollowOutput else { return }
        scheduleBottomScroll(proxy)
    }

    private func scheduleBottomScroll(_ proxy: ScrollViewProxy) {
        guard autoFollowOutput, !scrollMetrics.isBottomScrollScheduled else { return }
        scrollMetrics.isBottomScrollScheduled = true

        DispatchQueue.main.async {
            scrollMetrics.isBottomScrollScheduled = false
            guard autoFollowOutput else { return }
            proxy.scrollTo("bottom", anchor: .bottom)
        }
    }

    private func updateBottomDistance(_ distance: CGFloat) {
        guard distance.isFinite else { return }
        let previous = scrollMetrics.distanceToBottom
        scrollMetrics.distanceToBottom = distance

        // 用户向上拖动后，即使只移动了一小段，也不要自动跟回底部；
        // 只有当距离在减少（滑回底部）或首次定位时，才恢复跟随。
        guard !isUserDragging,
              !autoFollowOutput,
              distance <= Self.bottomFollowThreshold,
              previous == .greatestFiniteMagnitude || distance < previous - 0.5 else { return }
        autoFollowOutput = true
    }

    private func handleDragChanged(_ value: DragGesture.Value) {
        guard !isUserDragging, abs(value.translation.height) > 2 else { return }
        isUserDragging = true
        autoFollowOutput = false
    }

    private func handleDragEnded(_ value: DragGesture.Value) {
        guard isUserDragging else { return }
        isUserDragging = false

        // 手指向上移动（translation.height < 0）表示朝最新消息滚动；
        // 只有朝底部滚动并停在底部附近时才恢复自动跟随。
        if value.translation.height <= 2,
           scrollMetrics.distanceToBottom <= Self.bottomFollowThreshold {
            autoFollowOutput = true
        }
    }
}
