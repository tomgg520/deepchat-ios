import Foundation
import Combine

final class ChatController: ObservableObject {
    @Published private(set) var conversations: [Conversation] = []
    @Published var current: Conversation = Conversation.fresh()
    @Published private(set) var isStreaming = false
    @Published private(set) var streamingMessageID: UUID?
    @Published var scrollTick = 0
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
        if current.title == "新对话" {
            current.title = ChatController.makeTitle(trimmed)
        }
        current.updatedAt = now
        current.messages.append(ChatMessage(role: .user,
                                            content: trimmed,
                                            model: model,
                                            webSearch: webSearch,
                                            thinking: thinking,
                                            createdAt: now))
        persistCurrent()

        let body: Data
        do {
            body = try DeepSeekClient.makeRequestBody(
                messages: current.messages,
                model: model,
                webSearch: webSearch,
                thinking: thinking
            )
        } catch {
            appendImmediateError("请求构造失败，请重试。",
                                 model: model,
                                 webSearch: webSearch,
                                 thinking: thinking)
            return
        }

        let placeholderID = UUID()
        let statusText = webSearch ? "正在准备联网…" : (thinking ? "正在思考…" : "正在生成…")
        current.messages.append(ChatMessage(id: placeholderID,
                                            role: .assistant,
                                            model: model,
                                            webSearch: webSearch,
                                            thinking: thinking,
                                            status: statusText,
                                            createdAt: Date(),
                                            isStreaming: true))
        isStreaming = true
        streamingMessageID = placeholderID
        draft = Draft(messageID: placeholderID, status: statusText)
        lastFlush = Date.distantPast
        scrollTick += 1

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

    func retry(apiKey: String) {
        guard !isStreaming,
              let last = current.messages.last,
              last.role == .assistant,
              last.errorMessage != nil,
              let userIndex = current.messages.lastIndex(where: { $0.role == .user }) else {
            return
        }
        guard !apiKey.trimmed.isEmpty else {
            alertMessage = "请先在设置中填写 DeepSeek API Key"
            return
        }

        let text = current.messages[userIndex].content
        let model = last.model
        let webSearch = last.webSearch
        let thinking = last.thinking

        current.messages.removeLast()
        current.messages.remove(at: userIndex)
        send(text: text,
             model: model,
             webSearch: webSearch,
             thinking: thinking,
             apiKey: apiKey)
    }

    // MARK: - Event handling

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

    private func appendImmediateError(_ message: String,
                                      model: ChatModel,
                                      webSearch: Bool,
                                      thinking: Bool) {
        let now = Date()
        current.messages.append(ChatMessage(role: .assistant,
                                            model: model,
                                            webSearch: webSearch,
                                            thinking: thinking,
                                            errorMessage: message,
                                            finishReason: "error",
                                            createdAt: now))
        current.updatedAt = now
        persistCurrent()
        scrollTick += 1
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
              let index = current.messages.firstIndex(where: { $0.id == draft.messageID }) else {
            return
        }

        current.messages[index].content = draft.content
        current.messages[index].reasoning = draft.reasoningTopLevel
        current.messages[index].reasoningLog = draft.reasoningLog
        current.messages[index].status = draft.status
        current.messages[index].serverToolCalls = draft.serverToolCallsJSON
        current.messages[index].annotations = draft.annotations
        current.messages[index].usage = draft.usage
        current.messages[index].finishReason = draft.finishReason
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

        if let index = current.messages.firstIndex(where: { $0.id == messageID }) {
            var message = current.messages[index]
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

            current.messages[index] = message
        }

        draft = nil
        client = nil
        isStreaming = false
        streamingMessageID = nil
        current.updatedAt = Date()
        scrollTick += 1
        persistCurrent()
    }

    // MARK: - Conversations

    func newConversation() {
        guard !isStreaming else { return }
        current = Conversation.fresh()
        scrollTick += 1
    }

    func switchConversation(_ id: UUID) {
        guard !isStreaming,
              let conversation = conversations.first(where: { $0.id == id }) else {
            return
        }
        if current.id != id {
            current = conversation
            scrollTick += 1
        }
    }

    func deleteConversation(_ id: UUID) {
        guard !isStreaming else { return }
        let wasCurrent = current.id == id
        conversations.removeAll { $0.id == id }
        ConversationStore.delete(id)

        if wasCurrent {
            current = conversations.first ?? Conversation.fresh()
            scrollTick += 1
        }
    }

    func clearAllConversations() {
        guard !isStreaming else { return }
        conversations.removeAll()
        current = Conversation.fresh()
        ConversationStore.deleteAll()
        scrollTick += 1
    }

    private func persistCurrent() {
        current.updatedAt = Date()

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

    private static func makeTitle(_ text: String) -> String {
        let collapsed = text.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        if collapsed.isEmpty { return "新对话" }
        if collapsed.count > 30 {
            return String(collapsed.prefix(30)) + "…"
        }
        return collapsed
    }
}
