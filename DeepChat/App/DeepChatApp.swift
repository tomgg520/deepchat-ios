import SwiftUI

@main
struct DeepChatApp: App {
    @StateObject private var apiKeys = APIKeyStore()
    @StateObject private var settings = AppSettings()
    @StateObject private var store = ChatController()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(apiKeys)
                .environmentObject(settings)
                .environmentObject(store)
                .accentColor(Theme.accent)
        }
    }
}
