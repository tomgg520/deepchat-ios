import SwiftUI

struct RootView: View {
    @EnvironmentObject private var apiKeys: APIKeyStore
    @EnvironmentObject private var settings: AppSettings

    var body: some View {
        Group {
            if apiKeys.hasKey {
                ChatView()
            } else {
                OnboardingView()
            }
        }
        .accentColor(Theme.accent)
        .preferredColorScheme(settings.appearance.colorScheme)
    }
}
