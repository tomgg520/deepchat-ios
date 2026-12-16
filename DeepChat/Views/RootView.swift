import SwiftUI

struct RootView: View {
    @EnvironmentObject private var apiKeys: APIKeyStore

    var body: some View {
        Group {
            if apiKeys.hasKey {
                ChatView()
            } else {
                OnboardingView()
            }
        }
        .accentColor(Theme.accent)
    }
}
