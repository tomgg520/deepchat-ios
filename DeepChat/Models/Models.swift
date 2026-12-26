import Foundation

// MARK: - Models

enum ChatModel: String, CaseIterable, Codable, Identifiable, Hashable {
    case flash = "deepseek-flash"
    case pro = "deepseek-v4-pro"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .flash: return "4.1 Flash"
        case .pro: return "4 Pro"
        }
    }

    var fullName: String {
        switch self {
        case .flash: return "DeepSeek 4.1 Flash"
        case .pro: return "DeepSeek 4 Pro"
        }
    }

    var modelDescription: String {
        switch self {
        case .flash: return "响应更快，支持联网与图片"
        case .pro: return "能力更强，适合复杂推理"
        }
    }

    /// DeepSeek 官方推荐联网工具使用 Flash；Pro 仍可打开，若服务端拒绝会直接显示错误。
    var supportsWebTools: Bool { self == .flash }
}

enum MessageRole: String, Codable {
    case user
    case assistant
}

// MARK: - Citations & usage

struct Citation: Identifiable, Codable, Equatable, Hashable {
    let url: String
    let title: String?

    var id: String { url }

    var displayTitle: String {
        if let title = title?.trimmed, !title.isEmpty {
            return title
        }
        return host.isEmpty ? url : host
    }

    var host: String {
        URL(string: url)?.host ?? ""
    }
}

struct TokenUsage: Codable, Equatable {
    var promptTokens: Int
    var completionTokens: Int
    var totalTokens: Int
    var cacheHitTokens: Int
    var cacheMissTokens: Int
    var reasoningTokens: Int
    var webSearchCalls: Int
    var webFetchCalls: Int
    var webImageSearchCalls: Int

    init(promptTokens: Int = 0,
         completionTokens: Int = 0,
         totalTokens: Int = 0,
         cacheHitTokens: Int = 0,
         cacheMissTokens: Int = 0,
         reasoningTokens: Int = 0,
         webSearchCalls: Int = 0,
         webFetchCalls: Int = 0,
         webImageSearchCalls: Int = 0) {
        self.promptTokens = promptTokens
        self.completionTokens = completionTokens
        self.totalTokens = totalTokens
        self.cacheHitTokens = cacheHitTokens
        self.cacheMissTokens = cacheMissTokens
        self.reasoningTokens = reasoningTokens
        self.webSearchCalls = webSearchCalls
        self.webFetchCalls = webFetchCalls
        self.webImageSearchCalls = webImageSearchCalls
    }

    var totalOrComputed: Int {
        totalTokens > 0 ? totalTokens : promptTokens + completionTokens
    }

    private enum CodingKeys: String, CodingKey {
        case promptTokens
        case completionTokens
        case totalTokens
        case cacheHitTokens
        case cacheMissTokens
        case reasoningTokens
        case webSearchCalls
        case webFetchCalls
        case webImageSearchCalls
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        promptTokens = try container.decodeIfPresent(Int.self, forKey: .promptTokens) ?? 0
        completionTokens = try container.decodeIfPresent(Int.self, forKey: .completionTokens) ?? 0
        totalTokens = try container.decodeIfPresent(Int.self, forKey: .totalTokens) ?? 0
        cacheHitTokens = try container.decodeIfPresent(Int.self, forKey: .cacheHitTokens) ?? 0
        cacheMissTokens = try container.decodeIfPresent(Int.self, forKey: .cacheMissTokens) ?? 0
        reasoningTokens = try container.decodeIfPresent(Int.self, forKey: .reasoningTokens) ?? 0
        webSearchCalls = try container.decodeIfPresent(Int.self, forKey: .webSearchCalls) ?? 0
        webFetchCalls = try container.decodeIfPresent(Int.self, forKey: .webFetchCalls) ?? 0
        webImageSearchCalls = try container.decodeIfPresent(Int.self, forKey: .webImageSearchCalls) ?? 0
    }
}

// MARK: - Messages

struct ChatMessage: Identifiable, Codable, Equatable {
    var id: UUID
    var role: MessageRole
    var content: String
    var reasoning: String
    var reasoningLog: String
    var model: ChatModel
    var webSearch: Bool
    var thinking: Bool
    var status: String?
    var errorMessage: String?
    var serverToolCalls: String?
    var annotations: [Citation]
    var usage: TokenUsage?
    var finishReason: String?
    var createdAt: Date
    var isStreaming: Bool

    init(id: UUID = UUID(),
         role: MessageRole,
         content: String = "",
         reasoning: String = "",
         reasoningLog: String = "",
         model: ChatModel = .flash,
         webSearch: Bool = false,
         thinking: Bool = true,
         status: String? = nil,
         errorMessage: String? = nil,
         serverToolCalls: String? = nil,
         annotations: [Citation] = [],
         usage: TokenUsage? = nil,
         finishReason: String? = nil,
         createdAt: Date = Date(),
         isStreaming: Bool = false) {
        self.id = id
        self.role = role
        self.content = content
        self.reasoning = reasoning
        self.reasoningLog = reasoningLog
        self.model = model
        self.webSearch = webSearch
        self.thinking = thinking
        self.status = status
        self.errorMessage = errorMessage
        self.serverToolCalls = serverToolCalls
        self.annotations = annotations
        self.usage = usage
        self.finishReason = finishReason
        self.createdAt = createdAt
        self.isStreaming = isStreaming
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case role
        case content
        case reasoning
        case reasoningLog
        case model
        case webSearch
        case thinking
        case status
        case errorMessage
        case serverToolCalls
        case annotations
        case usage
        case finishReason
        case createdAt
        case isStreaming
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        role = try container.decodeIfPresent(MessageRole.self, forKey: .role) ?? .user
        content = try container.decodeIfPresent(String.self, forKey: .content) ?? ""
        reasoning = try container.decodeIfPresent(String.self, forKey: .reasoning) ?? ""
        reasoningLog = try container.decodeIfPresent(String.self, forKey: .reasoningLog) ?? ""
        model = try container.decodeIfPresent(ChatModel.self, forKey: .model) ?? .flash
        webSearch = try container.decodeIfPresent(Bool.self, forKey: .webSearch) ?? false
        thinking = try container.decodeIfPresent(Bool.self, forKey: .thinking) ?? true
        status = try container.decodeIfPresent(String.self, forKey: .status)
        errorMessage = try container.decodeIfPresent(String.self, forKey: .errorMessage)
        serverToolCalls = try container.decodeIfPresent(String.self, forKey: .serverToolCalls)
        annotations = try container.decodeIfPresent([Citation].self, forKey: .annotations) ?? []
        usage = try container.decodeIfPresent(TokenUsage.self, forKey: .usage)
        finishReason = try container.decodeIfPresent(String.self, forKey: .finishReason)
        createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        isStreaming = try container.decodeIfPresent(Bool.self, forKey: .isStreaming) ?? false
    }

    /// 展示用：流式过程中记录所有步骤的思考；旧数据没有 reasoningLog 时回退到最后一步。
    var displayReasoning: String {
        reasoningLog.isEmpty ? reasoning : reasoningLog
    }

    var finishNote: String? {
        switch finishReason {
        case "length":
            return "回答达到长度上限，可能未写完"
        case "content_filter":
            return "回复被安全策略拦截"
        case "cancelled":
            return "已停止生成"
        case "insufficient_system_resource":
            return "服务器资源不足，生成中断"
        case "aborted":
            return "生成已中止"
        default:
            return nil
        }
    }
}

// MARK: - Conversations

/// Position of a message among its sibling versions.
struct MessageVersionInfo: Equatable {
    /// 1-based index of the currently selected version.
    let index: Int
    let total: Int

    var canGoPrevious: Bool { index > 1 }
    var canGoNext: Bool { index < total }
    var displayText: String { "\(index)/\(total)" }
}

/// One message in a conversation tree. The selected root and the active child of
/// each node form the visible linear conversation; other children are preserved
/// as editable / regenerated versions.
struct MessageNode: Codable, Equatable, Identifiable {
    var message: ChatMessage
    var parentID: UUID?
    var childIDs: [UUID]
    var activeChildID: UUID?

    var id: UUID { message.id }

    init(message: ChatMessage,
         parentID: UUID? = nil,
         childIDs: [UUID] = [],
         activeChildID: UUID? = nil) {
        self.message = message
        self.parentID = parentID
        self.childIDs = childIDs
        self.activeChildID = activeChildID
    }

    private enum CodingKeys: String, CodingKey {
        case message
        case parentID
        case childIDs
        case activeChildID
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        message = try container.decode(ChatMessage.self, forKey: .message)
        parentID = try container.decodeIfPresent(UUID.self, forKey: .parentID)
        childIDs = try container.decodeIfPresent([UUID].self, forKey: .childIDs) ?? []
        activeChildID = try container.decodeIfPresent(UUID.self, forKey: .activeChildID)
    }
}

struct Conversation: Identifiable, Codable, Equatable {
    var id: UUID
    var title: String
    /// True after the user renames this conversation manually. Automatic
    /// titles must not overwrite a title the user chose.
    var isTitleCustom: Bool
    var createdAt: Date
    var updatedAt: Date
    var nodes: [MessageNode]
    var rootVersionIDs: [UUID]
    var activeRootVersionID: UUID?

    init(id: UUID = UUID(),
         title: String = "新对话",
         isTitleCustom: Bool = false,
         createdAt: Date = Date(),
         updatedAt: Date = Date(),
         messages: [ChatMessage] = []) {
        self.id = id
        self.title = title
        self.isTitleCustom = isTitleCustom
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.nodes = Conversation.makeLinearNodes(from: messages)
        self.rootVersionIDs = messages.first.map { [$0.id] } ?? []
        self.activeRootVersionID = messages.first?.id
    }

    static func fresh() -> Conversation {
        Conversation()
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case title
        case isTitleCustom
        case createdAt
        case updatedAt
        case nodes
        case rootVersionIDs
        case activeRootVersionID
        case messages
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try container.decodeIfPresent(String.self, forKey: .title) ?? "新对话"
        isTitleCustom = try container.decodeIfPresent(Bool.self, forKey: .isTitleCustom) ?? false
        createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? createdAt

        if let decodedNodes = try container.decodeIfPresent([MessageNode].self, forKey: .nodes) {
            nodes = decodedNodes
            rootVersionIDs = try container.decodeIfPresent([UUID].self, forKey: .rootVersionIDs) ?? []
            activeRootVersionID = try container.decodeIfPresent(UUID.self, forKey: .activeRootVersionID)
        } else {
            // Migrate the v1.0 linear format (messages only) into a tree.
            let legacyMessages = try container.decodeIfPresent([ChatMessage].self, forKey: .messages) ?? []
            nodes = Conversation.makeLinearNodes(from: legacyMessages)
            rootVersionIDs = legacyMessages.first.map { [$0.id] } ?? []
            activeRootVersionID = legacyMessages.first?.id
        }

        if rootVersionIDs.isEmpty {
            rootVersionIDs = nodes.filter { $0.parentID == nil }.map { $0.id }
        }
        if let active = activeRootVersionID, rootVersionIDs.contains(active) {
            // Keep the saved active root.
        } else {
            activeRootVersionID = rootVersionIDs.last
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(title, forKey: .title)
        try container.encode(isTitleCustom, forKey: .isTitleCustom)
        try container.encode(createdAt, forKey: .createdAt)
        try container.encode(updatedAt, forKey: .updatedAt)
        try container.encode(nodes, forKey: .nodes)
        try container.encode(rootVersionIDs, forKey: .rootVersionIDs)
        try container.encodeIfPresent(activeRootVersionID, forKey: .activeRootVersionID)
    }

    private static func makeLinearNodes(from messages: [ChatMessage]) -> [MessageNode] {
        var result: [MessageNode] = []
        for (index, message) in messages.enumerated() {
            let parentID = index > 0 ? messages[index - 1].id : nil
            let nextID = index + 1 < messages.count ? messages[index + 1].id : nil
            result.append(MessageNode(message: message,
                                      parentID: parentID,
                                      childIDs: nextID.map { [$0] } ?? [],
                                      activeChildID: nextID))
        }
        return result
    }

    /// Messages on the currently selected root-to-leaf path.
    var messages: [ChatMessage] {
        var nodesByID: [UUID: MessageNode] = [:]
        nodesByID.reserveCapacity(nodes.count)
        for node in nodes where nodesByID[node.id] == nil {
            nodesByID[node.id] = node
        }

        var pathNodes: [MessageNode] = []
        var seen = Set<UUID>()
        var nextID = activeRootVersionID ?? rootVersionIDs.last

        while let id = nextID,
              !seen.contains(id),
              let node = nodesByID[id] {
            seen.insert(id)
            pathNodes.append(node)
            nextID = node.activeChildID
        }
        return pathNodes.map { $0.message }
    }

    var previewText: String {
        guard let last = messages.last else { return "还没有消息" }
        let text: String
        if last.role == .user {
            text = last.content
        } else if !last.content.trimmed.isEmpty {
            text = last.content
        } else {
            text = last.displayReasoning
        }
        let clean = text.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        return clean.isEmpty ? "还没有消息" : String(clean.prefix(80))
    }

    var lastMessageDate: Date {
        messages.last?.createdAt ?? updatedAt
    }

    // MARK: Versions

    func versionInfo(for messageID: UUID) -> MessageVersionInfo? {
        guard let node = nodes.first(where: { $0.id == messageID }) else { return nil }
        let siblings: [UUID]
        if let parentID = node.parentID {
            guard let parent = nodes.first(where: { $0.id == parentID }) else { return nil }
            siblings = parent.childIDs
        } else {
            siblings = rootVersionIDs
        }
        guard let position = siblings.firstIndex(of: messageID) else { return nil }
        return MessageVersionInfo(index: position + 1, total: siblings.count)
    }

    // MARK: Mutations

    @discardableResult
    mutating func addRootVersion(_ message: ChatMessage) -> UUID {
        nodes.append(MessageNode(message: message, parentID: nil))
        rootVersionIDs.append(message.id)
        activeRootVersionID = message.id
        return message.id
    }

    @discardableResult
    mutating func addChild(message: ChatMessage, to parentID: UUID) -> UUID? {
        guard let parentIndex = nodes.firstIndex(where: { $0.id == parentID }) else { return nil }
        nodes.append(MessageNode(message: message, parentID: parentID))
        nodes[parentIndex].childIDs.append(message.id)
        nodes[parentIndex].activeChildID = message.id
        return message.id
    }

    @discardableResult
    mutating func selectVersion(of messageID: UUID, direction: Int) -> UUID? {
        guard let node = nodes.first(where: { $0.id == messageID }) else { return nil }
        if let parentID = node.parentID {
            guard let parentIndex = nodes.firstIndex(where: { $0.id == parentID }) else { return nil }
            let siblings = nodes[parentIndex].childIDs
            guard let position = siblings.firstIndex(of: messageID) else { return nil }
            let targetPosition = position + direction
            guard siblings.indices.contains(targetPosition) else { return nil }
            let targetID = siblings[targetPosition]
            nodes[parentIndex].activeChildID = targetID
            return targetID
        } else {
            guard let position = rootVersionIDs.firstIndex(of: messageID) else { return nil }
            let targetPosition = position + direction
            guard rootVersionIDs.indices.contains(targetPosition) else { return nil }
            let targetID = rootVersionIDs[targetPosition]
            activeRootVersionID = targetID
            return targetID
        }
    }
}

// MARK: - Balance

struct BalanceInfo: Codable, Equatable, Identifiable {
    var currency: String
    var totalBalance: String
    var grantedBalance: String
    var toppedUpBalance: String

    var id: String { currency }

    private enum CodingKeys: String, CodingKey {
        case currency
        case totalBalance = "total_balance"
        case grantedBalance = "granted_balance"
        case toppedUpBalance = "topped_up_balance"
    }
}

struct BalanceResponse: Codable, Equatable {
    var isAvailable: Bool?
    var balanceInfos: [BalanceInfo]

    init(isAvailable: Bool? = nil, balanceInfos: [BalanceInfo] = []) {
        self.isAvailable = isAvailable
        self.balanceInfos = balanceInfos
    }

    private enum CodingKeys: String, CodingKey {
        case isAvailable = "is_available"
        case balanceInfos = "balance_infos"
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        isAvailable = try container.decodeIfPresent(Bool.self, forKey: .isAvailable)
        balanceInfos = try container.decodeIfPresent([BalanceInfo].self, forKey: .balanceInfos) ?? []
    }
}
