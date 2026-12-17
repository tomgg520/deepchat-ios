import Foundation
import Combine
import SwiftUI

enum AppAppearance: String, CaseIterable, Identifiable, Hashable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "跟随系统"
        case .light: return "浅色"
        case .dark: return "深色"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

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

    @Published var appearance: AppAppearance {
        didSet { defaults.set(appearance.rawValue, forKey: Keys.appearance) }
    }

    private let defaults: UserDefaults

    private enum Keys {
        static let model = "deepchat.model"
        static let webSearch = "deepchat.webSearch"
        static let thinking = "deepchat.thinking"
        static let appearance = "deepchat.appearance"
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
        self.appearance = defaults.string(forKey: Keys.appearance)
            .flatMap(AppAppearance.init(rawValue:)) ?? .system
    }
}
