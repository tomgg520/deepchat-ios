import Foundation

// MARK: - Errors

enum DeepSeekError: Error, LocalizedError {
    case api(status: Int?, message: String)
    case network(String)
    case invalidResponse(String)
    case decoding(String)
    case cancelled

    var errorDescription: String? {
        switch self {
        case .api(let status, let message):
            let base = DeepSeekClient.friendlyStatus(status)
            let detail = message.trimmed
            if detail.isEmpty { return base }
            if base.isEmpty { return detail }
            return "\(base)\n\(detail)"
        case .network(let message):
            return message
        case .invalidResponse(let message):
            return message
        case .decoding(let message):
            return "响应解析失败：\(message)"
        case .cancelled:
            return "已停止生成"
        }
    }
}

// MARK: - Stream types

struct DeepSeekStreamMeta {
    var finishReason: String?
    var serverToolCallsJSON: String?
    var annotations: [Citation]
    var usage: TokenUsage?

    init(finishReason: String? = nil,
         serverToolCallsJSON: String? = nil,
         annotations: [Citation] = [],
         usage: TokenUsage? = nil) {
        self.finishReason = finishReason
        self.serverToolCallsJSON = serverToolCallsJSON
        self.annotations = annotations
        self.usage = usage
    }
}

enum DeepSeekStreamEvent {
    case content(String)
    case reasoning(String)
    case stepReasoningDone
    case toolStatus(String)
    case finished(Result<DeepSeekStreamMeta, DeepSeekError>)
}

// MARK: - Client

final class DeepSeekClient: NSObject, URLSessionDataDelegate {
    static let baseURL = URL(string: "https://api.deepseek.com")!
    static let chatURL = URL(string: "https://api.deepseek.com/chat/completions")!
    static let balanceURL = URL(string: "https://api.deepseek.com/user/balance")!

    private static let maxHistoryMessages = 60
    private static let maxHistoryCharacters = 240_000

    private var session: URLSession!
    /// Guards fields touched from both the caller's thread (`start`/`cancel`)
    /// and the URLSession delegate queue (`finish`). Delegate-only parsing
    /// state stays on the serial delegate queue.
    private let stateLock = NSLock()
    private var task: URLSessionDataTask?
    private var onEvent: ((DeepSeekStreamEvent) -> Void)?

    private var httpStatus: Int?
    private var isJSONResponse = false
    private var isErrorResponse = false
    private var jsonBuffer = Data()
    private var errorBuffer = Data()

    private var finished = false
    private var lineBuffer = Data()
    private var eventDataLines: [String] = []
    private var meta = DeepSeekStreamMeta()

    override init() {
        super.init()
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 180
        configuration.timeoutIntervalForResource = 0
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.urlCache = nil

        let queue = OperationQueue()
        queue.maxConcurrentOperationCount = 1
        queue.qualityOfService = .utility

        session = URLSession(configuration: configuration, delegate: self, delegateQueue: queue)
    }

    func start(apiKey: String, body: Data, onEvent: @escaping (DeepSeekStreamEvent) -> Void) {
        stateLock.lock()
        guard task == nil, !finished else {
            stateLock.unlock()
            return
        }
        self.onEvent = onEvent

        var request = URLRequest(url: DeepSeekClient.chatURL)
        request.httpMethod = "POST"
        request.timeoutInterval = 180
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.httpBody = body

        let newTask = session.dataTask(with: request)
        task = newTask
        stateLock.unlock()
        newTask.resume()
    }

    func cancel() {
        stateLock.lock()
        let currentTask = task
        stateLock.unlock()
        currentTask?.cancel()
    }

    // MARK: URLSessionDataDelegate

    func urlSession(_ session: URLSession,
                    dataTask: URLSessionDataTask,
                    didReceive response: URLResponse,
                    completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        if let http = response as? HTTPURLResponse {
            httpStatus = http.statusCode
            isErrorResponse = !(200..<300).contains(http.statusCode)
            let contentType = http.value(forHTTPHeaderField: "Content-Type")?.lowercased() ?? ""
            isJSONResponse = contentType.contains("application/json")
        } else {
            isJSONResponse = true
        }
        completionHandler(.allow)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        guard !finished else { return }
        if isErrorResponse {
            errorBuffer.append(data)
            return
        }
        if isJSONResponse || httpStatus == nil {
            jsonBuffer.append(data)
            return
        }
        processSSE(data)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard !finished else { return }

        if let error = error {
            if let urlError = error as? URLError, urlError.code == .cancelled {
                finish(.failure(.cancelled))
            } else {
                finish(.failure(.network(DeepSeekClient.networkMessage(error))))
            }
            return
        }

        if isErrorResponse {
            finish(.failure(DeepSeekClient.apiError(status: httpStatus ?? 0, body: errorBuffer)))
            return
        }

        if isJSONResponse || httpStatus == nil {
            handleJSONResponse()
        } else {
            flushRemainingSSE()
            finish(.success(meta))
        }
    }

    // MARK: Core state

    private func emit(_ event: DeepSeekStreamEvent) {
        stateLock.lock()
        let callback = finished ? nil : onEvent
        stateLock.unlock()
        guard let callback = callback else { return }
        DispatchQueue.main.async {
            callback(event)
        }
    }

    private func finish(_ result: Result<DeepSeekStreamMeta, DeepSeekError>) {
        stateLock.lock()
        guard !finished else {
            stateLock.unlock()
            return
        }
        finished = true
        let callback = onEvent
        onEvent = nil
        task = nil
        stateLock.unlock()
        session.finishTasksAndInvalidate()

        DispatchQueue.main.async {
            callback?(.finished(result))
        }
    }

    // MARK: SSE parsing

    private func processSSE(_ data: Data) {
        lineBuffer.append(data)
        let newline = UInt8(ascii: "\n")

        while let newlineIndex = lineBuffer.firstIndex(of: newline) {
            let start = lineBuffer.startIndex
            var lineData = lineBuffer[start..<newlineIndex]
            if lineData.last == UInt8(ascii: "\r") {
                lineData = lineData.dropLast()
            }
            let line = String(decoding: lineData, as: UTF8.self)
            lineBuffer.removeSubrange(start...newlineIndex)
            handleSSELine(line)
            if finished { return }
        }
    }

    private func flushRemainingSSE() {
        if !lineBuffer.isEmpty {
            var line = String(decoding: lineBuffer, as: UTF8.self)
            if line.hasSuffix("\r") { line.removeLast() }
            lineBuffer.removeAll()
            handleSSELine(line)
        }
        flushSSEEvent()
    }

    private func handleSSELine(_ rawLine: String) {
        if rawLine.isEmpty {
            flushSSEEvent()
            return
        }
        if rawLine.hasPrefix(":") {
            return
        }
        guard rawLine.hasPrefix("data:") else { return }

        var value = String(rawLine.dropFirst(5))
        if value.hasPrefix(" ") { value.removeFirst() }
        eventDataLines.append(value)
    }

    private func flushSSEEvent() {
        guard !finished, !eventDataLines.isEmpty else { return }
        let lines = eventDataLines
        eventDataLines.removeAll()
        let joined = lines.joined(separator: "\n")

        if joined.trimmed == "[DONE]" {
            finish(.success(meta))
            return
        }

        if let data = joined.data(using: .utf8),
           let raw = try? JSONSerialization.jsonObject(with: data),
           let object = raw as? [String: Any] {
            handleObject(object)
            return
        }

        // 少数网关会把多条 JSON 直接拼在同一个事件里，逐行再尝试一次。
        if lines.count > 1 {
            for line in lines {
                if line.trimmed == "[DONE]" {
                    finish(.success(meta))
                    return
                }
                guard let data = line.data(using: .utf8),
                      let raw = try? JSONSerialization.jsonObject(with: data),
                      let object = raw as? [String: Any] else {
                    continue
                }
                handleObject(object)
                if finished { return }
            }
        }
    }

    // MARK: JSON handling

    private func handleObject(_ object: [String: Any]) {
        if let errorValue = object["error"] {
            let message: String
            if let errorObject = errorValue as? [String: Any] {
                message = (errorObject["message"] as? String)?.trimmed ?? ""
            } else if let errorText = errorValue as? String {
                message = errorText.trimmed
            } else {
                message = ""
            }
            finish(.failure(.api(status: nil, message: message.isEmpty ? "服务返回了错误" : message)))
            return
        }

        if let usageObject = object["usage"] as? [String: Any] {
            meta.usage = DeepSeekClient.parseUsage(usageObject)
        }

        guard let choices = object["choices"] as? [[String: Any]],
              let first = choices.first else {
            return
        }

        if let delta = first["delta"] as? [String: Any] {
            handleDelta(delta)
        } else if let message = first["message"] as? [String: Any] {
            handleDelta(message)
        }

        if let reason = first["finish_reason"] as? String {
            meta.finishReason = reason
        }

        if let event = first["server_tool_event"] as? [String: Any] {
            handleToolEvent(event)
        }
    }

    private func handleDelta(_ delta: [String: Any]) {
        if let reasoning = delta["reasoning_content"] as? String, !reasoning.isEmpty {
            emit(.reasoning(reasoning))
        }
        if let content = delta["content"] as? String, !content.isEmpty {
            emit(.content(content))
        }
        if let rawCalls = delta["server_tool_calls"] {
            if let json = DeepSeekClient.serializeJSON(rawCalls), json != "[]", json != "null" {
                meta.serverToolCallsJSON = json
            }
        }
        if let rawAnnotations = delta["annotations"] {
            meta.annotations = DeepSeekClient.parseAnnotations(rawAnnotations)
        }
    }

    private func handleToolEvent(_ event: [String: Any]) {
        guard let type = event["type"] as? String else { return }
        switch type {
        case "step_reasoning_done":
            emit(.stepReasoningDone)
        case "call_started":
            let call = event["call"] as? [String: Any] ?? [:]
            emit(.toolStatus(DeepSeekClient.toolStatus(call, completed: false)))
        case "call_completed":
            let call = event["call"] as? [String: Any] ?? [:]
            emit(.toolStatus(DeepSeekClient.toolStatus(call, completed: true)))
        default:
            break
        }
    }

    private func handleJSONResponse() {
        if jsonBuffer.isEmpty {
            finish(.failure(.invalidResponse("服务返回了空响应")))
            return
        }
        guard let raw = try? JSONSerialization.jsonObject(with: jsonBuffer),
              let object = raw as? [String: Any] else {
            finish(.failure(.decoding("服务返回了无法解析的数据")))
            return
        }
        handleObject(object)
        if !finished {
            finish(.success(meta))
        }
    }

    // MARK: Request building

    static func makeRequestBody(messages: [ChatMessage],
                                model: ChatModel,
                                webSearch: Bool,
                                thinking: Bool) throws -> Data {
        let payloadMessages = makePayloadMessages(from: messages, toolsDeclared: webSearch)
        var body: [String: Any] = [
            "model": model.rawValue,
            "messages": payloadMessages,
            "stream": true,
            "stream_options": ["include_usage": true],
            "thinking": ["type": thinking ? "enabled" : "disabled"]
        ]

        if webSearch {
            body["tools"] = [
                ["type": "deepseek_web_search"],
                ["type": "deepseek_read_url"]
            ]
        }

        return try JSONSerialization.data(withJSONObject: body, options: [])
    }

    private static func makePayloadMessages(from messages: [ChatMessage], toolsDeclared: Bool) -> [[String: Any]] {
        let eligible = messages.filter { message in
            if message.isStreaming { return false }
            if message.role == .assistant {
                if message.errorMessage != nil { return false }
                if message.content.trimmed.isEmpty &&
                    message.serverToolCalls == nil &&
                    message.reasoning.trimmed.isEmpty {
                    return false
                }
            }
            return true
        }

        var selected: [ChatMessage] = []
        var characters = 0

        for message in eligible.reversed() {
            let isNewest = selected.isEmpty
            let cost = message.content.count + message.reasoning.count + (message.serverToolCalls?.count ?? 0)

            if !isNewest && (selected.count >= maxHistoryMessages || characters + cost > maxHistoryCharacters) {
                break
            }
            selected.append(message)
            characters += cost
        }

        selected.reverse()

        while let first = selected.first, first.role == .assistant {
            selected.removeFirst()
        }

        var result: [[String: Any]] = []
        for message in selected {
            switch message.role {
            case .user:
                if let last = result.indices.last,
                   (result[last]["role"] as? String) == "user" {
                    // A failed/aborted assistant reply is filtered out above. When
                    // the user continues after such a reply, the two neighbouring
                    // user turns must be merged for DeepSeek's strict role
                    // alternation (successive user messages are rejected).
                    var payload = result[last]
                    let existing = payload["content"] as? String ?? ""
                    payload["content"] = existing + "\n\n" + message.content
                    result[last] = payload
                } else {
                    result.append([
                        "role": "user",
                        "content": message.content
                    ])
                }
            case .assistant:
                var payload: [String: Any] = [
                    "role": "assistant",
                    "content": message.content
                ]

                if toolsDeclared || !message.reasoning.isEmpty || message.serverToolCalls != nil {
                    payload["reasoning_content"] = message.reasoning
                }

                if let raw = message.serverToolCalls,
                   !raw.isEmpty,
                   let data = raw.data(using: .utf8),
                   let object = try? JSONSerialization.jsonObject(with: data) {
                    payload["server_tool_calls"] = object
                }

                result.append(payload)
            }
        }

        return result
    }

    // MARK: Balance

    static func fetchBalance(apiKey: String,
                             completion: @escaping (Result<BalanceResponse, DeepSeekError>) -> Void) {
        var request = URLRequest(url: balanceURL)
        request.httpMethod = "GET"
        request.timeoutInterval = 20
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")

        URLSession.shared.dataTask(with: request) { data, response, error in
            var result: Result<BalanceResponse, DeepSeekError>

            if let error = error {
                result = .failure(.network(networkMessage(error)))
            } else if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
                result = .failure(apiError(status: http.statusCode, body: data ?? Data()))
            } else if let data = data, !data.isEmpty {
                do {
                    let decoded = try JSONDecoder().decode(BalanceResponse.self, from: data)
                    result = .success(decoded)
                } catch {
                    result = .failure(.decoding("余额数据格式不正确"))
                }
            } else {
                result = .failure(.invalidResponse("余额服务返回了空响应"))
            }

            DispatchQueue.main.async {
                completion(result)
            }
        }.resume()
    }

    // MARK: Helpers

    static func friendlyStatus(_ status: Int?) -> String {
        guard let status = status else { return "生成中断" }
        switch status {
        case 400:
            return "请求有误（400）"
        case 401:
            return "API Key 无效或已过期（401），请在设置中检查"
        case 402:
            return "账户余额不足（402），请充值后重试"
        case 403:
            return "没有权限访问该服务（403）"
        case 404:
            return "接口或模型不存在（404）"
        case 422:
            return "请求参数有误（422）"
        case 429:
            return "请求过于频繁（429），请稍后重试"
        case 500...599:
            return "DeepSeek 服务器暂时不可用（\(status)），请稍后重试"
        default:
            return "请求失败（\(status)）"
        }
    }

    private static func apiError(status: Int, body: Data) -> DeepSeekError {
        if let raw = try? JSONSerialization.jsonObject(with: body),
           let object = raw as? [String: Any],
           let errorObject = object["error"] as? [String: Any],
           let message = errorObject["message"] as? String {
            return .api(status: status, message: message)
        }
        let text = String(data: body, encoding: .utf8)?.trimmed ?? ""
        return .api(status: status, message: text.isEmpty ? "HTTP \(status)" : text.truncated(to: 240))
    }

    private static func networkMessage(_ error: Error) -> String {
        if let urlError = error as? URLError {
            switch urlError.code {
            case .notConnectedToInternet:
                return "网络连接不可用，请检查网络后重试"
            case .timedOut:
                return "请求超时，请检查网络后重试"
            case .cannotFindHost, .cannotConnectToHost:
                return "无法连接到 DeepSeek 服务，请检查网络后重试"
            case .secureConnectionFailed, .serverCertificateUntrusted, .serverCertificateHasBadDate:
                return "无法建立安全连接，请检查网络或系统时间"
            case .networkConnectionLost:
                return "网络连接中断，请重试"
            case .cancelled:
                return "已停止生成"
            default:
                return "网络错误：\(urlError.localizedDescription)"
            }
        }
        return "网络错误：\(error.localizedDescription)"
    }

    private static func parseUsage(_ object: [String: Any]) -> TokenUsage {
        var usage = TokenUsage()
        usage.promptTokens = intValue(object["prompt_tokens"])
        usage.completionTokens = intValue(object["completion_tokens"])
        usage.totalTokens = intValue(object["total_tokens"])
        usage.cacheHitTokens = intValue(object["prompt_cache_hit_tokens"])
        usage.cacheMissTokens = intValue(object["prompt_cache_miss_tokens"])

        if let details = object["completion_tokens_details"] as? [String: Any] {
            usage.reasoningTokens = intValue(details["reasoning_tokens"])
        }
        if let server = object["server_tool_use"] as? [String: Any] {
            usage.webSearchCalls = intValue(server["tool_search"])
            usage.webFetchCalls = intValue(server["tool_fetch"])
            usage.webImageSearchCalls = intValue(server["tool_image_search"])
        }
        return usage
    }

    private static func intValue(_ value: Any?) -> Int {
        if let int = value as? Int { return int }
        if let number = value as? NSNumber { return number.intValue }
        if let string = value as? String { return Int(string) ?? 0 }
        return 0
    }

    private static func parseAnnotations(_ raw: Any) -> [Citation] {
        guard let array = raw as? [Any] else { return [] }
        var result: [Citation] = []
        var seen = Set<String>()

        for item in array {
            guard let object = item as? [String: Any] else { continue }
            let nested = object["url_citation"] as? [String: Any]
            let source = nested ?? object
            guard let url = (source["url"] as? String)?.trimmed, !url.isEmpty else { continue }
            if seen.contains(url) { continue }
            seen.insert(url)

            let title = (source["title"] as? String)?.trimmed
            result.append(Citation(url: url, title: (title?.isEmpty ?? true) ? nil : title))
        }
        return result
    }

    private static func serializeJSON(_ value: Any) -> String? {
        if let string = value as? String {
            let trimmed = string.trimmed
            return trimmed.isEmpty ? nil : trimmed
        }
        guard JSONSerialization.isValidJSONObject(value),
              let data = try? JSONSerialization.data(withJSONObject: value, options: []) else {
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    private static func toolStatus(_ call: [String: Any], completed: Bool) -> String {
        let action = call["action"] as? [String: Any] ?? [:]
        let actionType = (action["type"] as? String) ?? ""
        let kind = (call["kind"] as? String) ?? ""
        let status = (call["status"] as? String) ?? ""

        if completed {
            if status == "failed" || call["error"] != nil {
                return "网页操作失败，继续生成…"
            }
            switch actionType {
            case "search":
                return "已获取搜索结果"
            case "open_page", "read_link":
                return "已读取网页内容"
            case "find_in_page":
                return "已完成页内查找"
            default:
                return "已完成网页操作"
            }
        }

        if kind == "image_search" || kind == "deep_image_search" {
            return "正在搜索图片…"
        }
        switch actionType {
        case "search":
            return kind == "deep_search" ? "正在进行深度搜索…" : "正在搜索网页…"
        case "open_page", "read_link":
            return "正在读取网页…"
        case "find_in_page":
            return "正在页内查找…"
        default:
            return "正在使用联网工具…"
        }
    }
}
