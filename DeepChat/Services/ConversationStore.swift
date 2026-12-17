import Foundation

final class ConversationStore {
    static let directoryName = "Conversations"

    static var directoryURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base
            .appendingPathComponent("DeepChat", isDirectory: true)
            .appendingPathComponent(directoryName, isDirectory: true)
    }

    static func ensureDirectory() throws {
        try FileManager.default.createDirectory(
            at: directoryURL,
            withIntermediateDirectories: true,
            attributes: nil
        )
    }

    static func fileURL(for id: UUID) -> URL {
        directoryURL.appendingPathComponent("\(id.uuidString).json", isDirectory: false)
    }

    static func save(_ conversation: Conversation) {
        do {
            try ensureDirectory()
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            let data = try encoder.encode(conversation)
            try data.write(to: fileURL(for: conversation.id), options: .atomic)
        } catch {
            NSLog("DeepChat: failed to save conversation \(conversation.id): \(error)")
        }
    }

    static func delete(_ id: UUID) {
        try? FileManager.default.removeItem(at: fileURL(for: id))
    }

    static func deleteAll() {
        try? FileManager.default.removeItem(at: directoryURL)
    }

    static func loadAll() -> [Conversation] {
        let manager = FileManager.default
        guard let urls = try? manager.contentsOfDirectory(
            at: directoryURL,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        var result: [Conversation] = []

        for url in urls where url.pathExtension.lowercased() == "json" {
            guard let data = try? Data(contentsOf: url),
                  let loaded = try? decoder.decode(Conversation.self, from: data) else {
                continue
            }
            var conversation = loaded
            var needsSave = false
            for index in conversation.nodes.indices {
                var cleaned = conversation.nodes[index].message
                let wasStreaming = cleaned.isStreaming
                let hadStatus = cleaned.status != nil
                cleaned.isStreaming = false
                cleaned.status = nil
                if wasStreaming || hadStatus { needsSave = true }

                // A reply that was still streaming when the app quit can never
                // continue; make it visibly resumable with the refresh action.
                if wasStreaming && cleaned.finishReason == nil {
                    cleaned.finishReason = "aborted"
                    if cleaned.errorMessage == nil {
                        cleaned.errorMessage = "上次生成已中断，可点击「重新生成」继续。"
                    }
                }
                conversation.nodes[index].message = cleaned
            }
            if needsSave {
                save(conversation)
            }
            result.append(conversation)
        }

        result.sort { $0.updatedAt > $1.updatedAt }
        return result
    }
}
