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

struct Conversation: Identifiable, Codable, Equatable {
    var id: UUID
    var title: String
    var createdAt: Date
    var updatedAt: Date
    var messages: [ChatMessage]

    init(id: UUID = UUID(),
         title: String = "新对话",
         createdAt: Date = Date(),
         updatedAt: Date = Date(),
         messages: [ChatMessage] = []) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.messages = messages
    }

    static func fresh() -> Conversation {
        Conversation()
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case title
        case createdAt
        case updatedAt
        case messages
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try container.decodeIfPresent(String.self, forKey: .title) ?? "新对话"
        createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()
        updatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? createdAt
        messages = try container.decodeIfPresent([ChatMessage].self, forKey: .messages) ?? []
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
