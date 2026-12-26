import Foundation
import Combine

final class ChatController: ObservableObject {
    @Published private(set) var conversations: [Conversation] = []
    @Published var current: Conversation = Conversation.fresh()
    @Published private(set) var isStreaming = false
    @Published private(set) var streamingMessageID: UUID?
    @Published var scrollTick = 0
    /// Set when the next scroll should focus a specific message (version switch)
    /// instead of the bottom of the conversation.
    @Published var scrollTargetID: UUID?
    @Published var alertMessage: String?

    private struct Draft {
        let messageID: UUID
        var content: String = ""
        var reasoningTopLevel: String = ""
        var reasoningLog: String = ""
        var status: String?
        var serverToolCallsJSON: String?
        var annotations: [Citation] = []
        var usage: TokenUsage?
        var finishReason: String?
    }

    private var client: DeepSeekClient?
    private var draft: Draft?
    private var pendingFlush: DispatchWorkItem?
    private var lastFlush = Date.distantPast
    private let flushInterval: TimeInterval = 0.06

    init() {
        let loaded = ConversationStore.loadAll()
        conversations = loaded
        if let first = loaded.first {
            current = first
        }
    }

    // MARK: - Sending

    func send(text: String,
              model: ChatModel,
              webSearch: Bool,
              thinking: Bool,
              apiKey: String) {
        guard !isStreaming else { return }
        let trimmed = text.trimmed
        guard !trimmed.isEmpty else { return }
        guard !apiKey.trimmed.isEmpty else {
            alertMessage = "请先在设置中填写 DeepSeek API Key"
            return
        }

        let now = Date()
        let userMessage = ChatMessage(role: .user,
                                      content: trimmed,
                                      model: model,
                                      webSearch: webSearch,
                                      thinking: thinking,
                                      createdAt: now)
        appendToActivePath(userMessage)
        refreshTitleFromActivePath()
        current.updatedAt = now
        startAssistantReply(parentUserID: userMessage.id,
                            model: model,
                            webSearch: webSearch,
                            thinking: thinking,
                            apiKey: apiKey)
    }

    /// Edit a user message. The edited message becomes a sibling version so the
    /// original message and all replies that followed it stay in the tree.
    func editUserMessage(messageID: UUID,
                         text: String,
                         model: ChatModel,
                         webSearch: Bool,
                         thinking: Bool,
                         apiKey: String) {
        guard !isStreaming else { return }
        let trimmed = text.trimmed
        guard !trimmed.isEmpty else { return }
        guard !apiKey.trimmed.isEmpty else {
            alertMessage = "请先在设置中填写 DeepSeek API Key"
            return
        }
        guard current.messages.contains(where: { $0.id == messageID }),
              let target = current.nodes.first(where: { $0.id == messageID }),
              target.message.role == .user else {
            return
        }
        guard target.message.content.trimmed != trimmed else { return }

        let now = Date()
        let message = ChatMessage(role: .user,
                                  content: trimmed,
                                  model: model,
                                  webSearch: webSearch,
                                  thinking: thinking,
                                  createdAt: now)

        if let parentID = target.parentID {
            guard current.addChild(message: message, to: parentID) != nil else {
                alertMessage = "无法修改这条消息：找不到对话位置。"
                return
            }
        } else {
            current.addRootVersion(message)
        }

        refreshTitleFromActivePath()
        current.updatedAt = now
        startAssistantReply(parentUserID: message.id,
                            model: model,
                            webSearch: webSearch,
                            thinking: thinking,
                            apiKey: apiKey)
    }

    /// Re-run an assistant reply as a new sibling version. The original reply and
    /// its continuation remain available from the version switcher.
    func regenerate(messageID: UUID,
                    model: ChatModel,
                    webSearch: Bool,
                    thinking: Bool,
                    apiKey: String) {
        guard !isStreaming else { return }
        guard !apiKey.trimmed.isEmpty else {
            alertMessage = "请先在设置中填写 DeepSeek API Key"
            return
        }
        guard current.messages.contains(where: { $0.id == messageID }),
              let target = current.nodes.first(where: { $0.id == messageID }),
              target.message.role == .assistant,
              let parentID = target.parentID,
              let parent = current.nodes.first(where: { $0.id == parentID }),
              parent.message.role == .user else {
            return
        }

        startAssistantReply(parentUserID: parentID,
                            model: model,
                            webSearch: webSearch,
                            thinking: thinking,
                            apiKey: apiKey)
    }

    /// Legacy retry entry point. New UI uses `regenerate(messageID:...)` with
    /// the current model and toggles.
    func retry(apiKey: String) {
        guard !isStreaming,
              let last = current.messages.last,
              last.role == .assistant,
              last.errorMessage != nil else {
            return
        }
        regenerate(messageID: last.id,
                   model: last.model,
                   webSearch: last.webSearch,
                   thinking: last.thinking,
                   apiKey: apiKey)
    }

    func stop() {
        guard isStreaming else { return }
        let id = draft?.messageID
        let activeClient = client
        client = nil
        activeClient?.cancel()

        if let id = id {
            finalize(messageID: id, errorMessage: nil, cancelled: true)
        } else {
            pendingFlush?.cancel()
            pendingFlush = nil
            draft = nil
            isStreaming = false
            streamingMessageID = nil
            scrollTick += 1
        }
    }

    // MARK: - Versions

    func versionInfo(for messageID: UUID) -> MessageVersionInfo? {
        current.versionInfo(for: messageID)
    }

    @discardableResult
    func selectVersion(of messageID: UUID, direction: Int) -> Bool {
        guard !isStreaming else { return false }
        guard let targetID = current.selectVersion(of: messageID, direction: direction) else {
            return false
        }
        refreshTitleFromActivePath()
        scrollTargetID = targetID
        scrollTick += 1
        persistCurrent(touch: false)
        return true
    }

    // MARK: - Reply streaming

    private func startAssistantReply(parentUserID: UUID,
                                     model: ChatModel,
                                     webSearch: Bool,
                                     thinking: Bool,
                                     apiKey: String) {
        let placeholderID = UUID()
        let statusText = webSearch ? "正在准备联网…" : (thinking ? "正在思考…" : "正在生成…")
        let placeholder = ChatMessage(id: placeholderID,
                                      role: .assistant,
                                      model: model,
                                      webSearch: webSearch,
                                      thinking: thinking,
                                      status: statusText,
                                      createdAt: Date(),
                                      isStreaming: true)

        guard current.addChild(message: placeholder, to: parentUserID) != nil else {
            alertMessage = "无法开始生成，请重试。"
            persistCurrent()
            return
        }

        isStreaming = true
        streamingMessageID = placeholderID
        draft = Draft(messageID: placeholderID, status: statusText)
        lastFlush = Date.distantPast
        scrollTargetID = nil
        scrollTick += 1

        let body: Data
        do {
            // The placeholder is filtered out by DeepSeekClient because it is
            // still streaming, so the request ends at the selected user node.
            body = try DeepSeekClient.makeRequestBody(messages: current.messages,
                                                      model: model,
                                                      webSearch: webSearch,
                                                      thinking: thinking)
        } catch {
            failReplyBeforeRequest(messageID: placeholderID)
            return
        }

        // Persist the user node and the selected assistant placeholder. If the
        // app is killed during generation, ConversationStore marks it interrupted.
        persistCurrent()

        let newClient = DeepSeekClient()
        client = newClient
        newClient.start(apiKey: apiKey.trimmed, body: body) { [weak self, weak newClient] event in
            guard let self = self,
                  let client = newClient,
                  self.client === client,
                  self.streamingMessageID == placeholderID else {
                return
            }
            self.handle(event, messageID: placeholderID)
        }
    }

    private func failReplyBeforeRequest(messageID: UUID) {
        pendingFlush?.cancel()
        pendingFlush = nil

        if let index = current.nodes.firstIndex(where: { $0.id == messageID }) {
            var message = current.nodes[index].message
            message.status = nil
            message.errorMessage = "请求构造失败，请重试。"
            message.finishReason = "error"
            message.isStreaming = false
            current.nodes[index].message = message
        }

        draft = nil
        client = nil
        isStreaming = false
        streamingMessageID = nil
        current.updatedAt = Date()
        persistCurrent()
    }

    private func handle(_ event: DeepSeekStreamEvent, messageID: UUID) {
        guard var copy = draft, copy.messageID == messageID else { return }

        switch event {
        case .content(let text):
            copy.content += text
            copy.status = nil
        case .reasoning(let text):
            copy.reasoningTopLevel += text
            copy.reasoningLog += text
            copy.status = "正在思考…"
        case .stepReasoningDone:
            // 最后一步的思考才会作为 reasoning_content 回传；这里只重置顶层值，展示用日志保留全部步骤。
            copy.reasoningTopLevel = ""
        case .toolStatus(let text):
            copy.status = text
        case .finished(let result):
            switch result {
            case .success(let meta):
                copy.serverToolCallsJSON = meta.serverToolCallsJSON
                copy.annotations = meta.annotations
                copy.usage = meta.usage
                copy.finishReason = meta.finishReason
                draft = copy
                finalize(messageID: messageID, errorMessage: nil, cancelled: false)
            case .failure(let error):
                draft = copy
                if case .cancelled = error {
                    finalize(messageID: messageID, errorMessage: nil, cancelled: true)
                } else {
                    finalize(messageID: messageID,
                             errorMessage: error.errorDescription ?? "请求失败",
                             cancelled: false)
                }
            }
            return
        }

        draft = copy
        scheduleFlush()
    }

    private func scheduleFlush() {
        let now = Date()
        let elapsed = now.timeIntervalSince(lastFlush)

        if elapsed >= flushInterval {
            pendingFlush?.cancel()
            pendingFlush = nil
            lastFlush = now
            flushDraft()
        } else if pendingFlush == nil {
            let delay = max(0.01, flushInterval - elapsed)
            let work = DispatchWorkItem { [weak self] in
                guard let self = self else { return }
                self.pendingFlush = nil
                self.lastFlush = Date()
                self.flushDraft()
            }
            pendingFlush = work
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
        }
    }

    private func flushDraft() {
        guard let draft = draft,
              let index = current.nodes.firstIndex(where: { $0.id == draft.messageID }) else {
            return
        }

        current.nodes[index].message.content = draft.content
        current.nodes[index].message.reasoning = draft.reasoningTopLevel
        current.nodes[index].message.reasoningLog = draft.reasoningLog
        current.nodes[index].message.status = draft.status
        current.nodes[index].message.serverToolCalls = draft.serverToolCallsJSON
        current.nodes[index].message.annotations = draft.annotations
        current.nodes[index].message.usage = draft.usage
        current.nodes[index].message.finishReason = draft.finishReason
        scrollTick += 1
    }

    private func finalize(messageID: UUID, errorMessage: String?, cancelled: Bool) {
        pendingFlush?.cancel()
        pendingFlush = nil

        guard let pending = draft, pending.messageID == messageID else {
            draft = nil
            client = nil
            isStreaming = false
            streamingMessageID = nil
            return
        }

        if let index = current.nodes.firstIndex(where: { $0.id == messageID }) {
            var message = current.nodes[index].message
            message.content = pending.content
            message.reasoning = pending.reasoningTopLevel
            message.reasoningLog = pending.reasoningLog
            message.status = nil
            message.serverToolCalls = pending.serverToolCallsJSON
            message.annotations = pending.annotations
            message.usage = pending.usage
            message.finishReason = cancelled ? "cancelled" : pending.finishReason
            message.isStreaming = false
            message.errorMessage = errorMessage

            if let finish = message.finishReason {
                switch finish {
                case "content_filter":
                    message.reasoning = ""
                    message.reasoningLog = ""
                    if message.errorMessage == nil {
                        message.errorMessage = "回复被安全策略拦截，未生成内容。"
                    }
                case "insufficient_system_resource":
                    if message.errorMessage == nil {
                        message.errorMessage = "服务器资源不足，生成中断，请稍后重试。"
                    }
                case "aborted":
                    if message.errorMessage == nil {
                        message.errorMessage = "生成已中止，请重试。"
                    }
                default:
                    break
                }
            }

            if message.errorMessage == nil,
               message.content.trimmed.isEmpty,
               message.displayReasoning.trimmed.isEmpty,
               message.serverToolCalls == nil,
               message.annotations.isEmpty,
               !cancelled {
                message.errorMessage = "未收到回复，请稍后重试。"
            }

            current.nodes[index].message = message
        }

        draft = nil
        client = nil
        isStreaming = false
        streamingMessageID = nil
        current.updatedAt = Date()
        scrollTick += 1
        persistCurrent()
    }

    // MARK: - Helpers

    private func appendToActivePath(_ message: ChatMessage) {
        if let last = current.messages.last {
            if current.addChild(message: message, to: last.id) != nil {
                return
            }
        }
        current.addRootVersion(message)
    }

    private func refreshTitleFromActivePath() {
        guard !current.isTitleCustom else { return }
        guard let firstUser = current.messages.first(where: { $0.role == .user }) else { return }
        let title = ChatController.makeTitle(firstUser.content)
        if current.title != title {
            current.title = title
        }
    }

    // MARK: - Conversations

    func newConversation() {
        guard !isStreaming else { return }
        current = Conversation.fresh()
        scrollTargetID = nil
        // 视图通过 current.id 的变化重新定位到底部，无需再触发一次 scrollTick。
    }

    func switchConversation(_ id: UUID) {
        guard !isStreaming,
              let conversation = conversations.first(where: { $0.id == id }) else {
            return
        }
        if current.id != id {
            current = conversation
            scrollTargetID = nil
            // 视图通过 current.id 的变化重新定位到底部，避免与 scrollTick 双触发。
        }
    }

    func deleteConversation(_ id: UUID) {
        guard !isStreaming else { return }
        let wasCurrent = current.id == id
        conversations.removeAll { $0.id == id }
        ConversationStore.delete(id)

        if wasCurrent {
            current = conversations.first ?? Conversation.fresh()
            scrollTargetID = nil
            // 当前对话变化后由视图负责重新定位。
        }
    }

    func clearAllConversations() {
        guard !isStreaming else { return }
        conversations.removeAll()
        current = Conversation.fresh()
        scrollTargetID = nil
        ConversationStore.deleteAll()
    }

    /// Rename a conversation from the sidebar. Works for any saved
    /// conversation, not just the one currently on screen, and leaves its
    /// `updatedAt` untouched so the list keeps its existing order.
    func renameConversation(_ id: UUID, title: String) {
        guard !isStreaming else { return }
        let cleaned = ChatController.collapsedText(title)
        guard !cleaned.isEmpty else { return }

        if current.id == id {
            current.title = cleaned
            current.isTitleCustom = true
            persistCurrent(touch: false)
            return
        }

        guard let index = conversations.firstIndex(where: { $0.id == id }) else { return }
        conversations[index].title = cleaned
        conversations[index].isTitleCustom = true
        ConversationStore.save(conversations[index])
    }

    private func persistCurrent(touch: Bool = true) {
        if touch {
            current.updatedAt = Date()
        }

        if current.messages.isEmpty {
            let id = current.id
            conversations.removeAll { $0.id == id }
            ConversationStore.delete(id)
            return
        }

        let saved = current
        var updated = conversations
        if let index = updated.firstIndex(where: { $0.id == saved.id }) {
            updated[index] = saved
        } else {
            updated.append(saved)
        }
        updated.sort { $0.updatedAt > $1.updatedAt }
        conversations = updated
        ConversationStore.save(saved)
    }

    private static func collapsedText(_ text: String) -> String {
        text.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }

    private static func makeTitle(_ text: String) -> String {
        let collapsed = collapsedText(text)
        if collapsed.isEmpty { return "新对话" }
        if collapsed.count > 30 {
            return String(collapsed.prefix(30)) + "…"
        }
        return collapsed
    }
}
