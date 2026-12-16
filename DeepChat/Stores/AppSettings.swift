import Foundation
import Combine

final class AppSettings: ObservableObject {
    @Published var model: ChatModel {
        didSet { defaults.set(model.rawValue, forKey: Keys.model) }
    }

    @Published var webSearchEnabled: Bool {
        didSet { defaults.set(webSearchEnabled, forKey: Keys.webSearch) }
    }

    @Published var thinkingEnabled: Bool {
        didSet { defaults.set(thinkingEnabled, forKey: Keys.thinking) }
    }

    private let defaults: UserDefaults

    private enum Keys {
        static let model = "deepchat.model"
        static let webSearch = "deepchat.webSearch"
        static let thinking = "deepchat.thinking"
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        self.model = defaults.string(forKey: Keys.model)
            .flatMap(ChatModel.init(rawValue:)) ?? .flash
        self.webSearchEnabled = defaults.object(forKey: Keys.webSearch) == nil
            ? false
            : defaults.bool(forKey: Keys.webSearch)
        self.thinkingEnabled = defaults.object(forKey: Keys.thinking) == nil
            ? true
            : defaults.bool(forKey: Keys.thinking)
    }
}
