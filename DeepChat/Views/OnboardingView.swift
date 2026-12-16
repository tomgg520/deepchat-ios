import SwiftUI

struct OnboardingView: View {
    @EnvironmentObject private var apiKeys: APIKeyStore
    @Environment(\.colorScheme) private var scheme
    @State private var keyInput = ""
    @State private var errorMessage: String?

    private var trimmedKey: String { keyInput.trimmed }

    var body: some View {
        ZStack {
            Theme.background(scheme).edgesIgnoringSafeArea(.all)

            ScrollView {
                VStack(spacing: 18) {
                    BrandMark(size: 76)
                        .padding(.top, 36)

                    VStack(spacing: 7) {
                        Text("DeepChat")
                            .font(.system(size: 28, weight: .bold))
                            .foregroundColor(Theme.textPrimary(scheme))
                        Text("连接 DeepSeek，开始对话")
                            .font(.system(size: 15))
                            .foregroundColor(Theme.subtleText(scheme))
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("DeepSeek API Key")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Theme.subtleText(scheme))

                        HStack(spacing: 10) {
                            Image(systemName: "key.fill")
                                .font(.system(size: 14, weight: .medium))
                                .foregroundColor(Theme.subtleText(scheme))
                            SecureField("sk-...", text: $keyInput)
                                .font(.system(size: 16))
                                .foregroundColor(Theme.textPrimary(scheme))
                                .keyboardType(.asciiCapable)
                                .autocapitalization(.none)
                                .disableAutocorrection(true)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                        .background(Theme.background(scheme))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(Theme.border(scheme), lineWidth: 1)
                        )

                        Text("只保存在本机（优先使用系统钥匙串），仅用于请求 DeepSeek API。")
                            .font(.system(size: 12))
                            .foregroundColor(Theme.subtleText(scheme))
                            .fixedSize(horizontal: false, vertical: true)

                        if let errorMessage = errorMessage {
                            Text(errorMessage)
                                .font(.system(size: 13))
                                .foregroundColor(Theme.danger)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Button(action: save) {
                            Text("保存并开始")
                        }
                        .buttonStyle(PrimaryButtonStyle(enabled: !trimmedKey.isEmpty))
                        .disabled(trimmedKey.isEmpty)
                        .padding(.top, 2)
                    }
                    .padding(16)
                    .background(Theme.surface(scheme))
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(Theme.border(scheme), lineWidth: 1)
                    )

                    VStack(alignment: .leading, spacing: 14) {
                        OnboardingFeature(icon: "bolt.fill",
                                          title: "4.1 Flash 与 4 Pro",
                                          detail: "按需切换模型")
                        OnboardingFeature(icon: "globe",
                                          title: "联网搜索",
                                          detail: "自由开关，由 DeepSeek 服务端执行")
                        OnboardingFeature(icon: "lightbulb",
                                          title: "深度思考",
                                          detail: "自由开关，查看思考过程")
                    }
                    .padding(.horizontal, 4)
                    .padding(.top, 4)

                    if let url = URL(string: "https://platform.deepseek.com/api_keys") {
                        Link(destination: url) {
                            HStack(spacing: 6) {
                                Text("获取 DeepSeek API Key")
                                Image(systemName: "arrow.up.right")
                                    .font(.system(size: 11, weight: .semibold))
                            }
                            .font(.system(size: 14, weight: .medium))
                            .foregroundColor(Theme.accent)
                        }
                        .padding(.top, 4)
                    }

                    Text("支持 iOS 14 及以上")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.subtleText(scheme))
                        .padding(.top, 2)
                }
                .padding(.horizontal, 22)
                .padding(.bottom, 28)
                .frame(maxWidth: 520)
                .frame(maxWidth: .infinity)
            }
        }
        .accentColor(Theme.accent)
    }

    private func save() {
        let key = trimmedKey
        guard !key.isEmpty else { return }
        do {
            try apiKeys.save(key)
            keyInput = ""
            errorMessage = nil
            Haptics.success()
        } catch {
            errorMessage = "保存失败：\(error.localizedDescription)"
            Haptics.warning()
        }
    }
}

private struct OnboardingFeature: View {
    @Environment(\.colorScheme) private var scheme

    let icon: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .center, spacing: 11) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Theme.accent)
                .frame(width: 28, height: 28)
                .background(Theme.accent.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Theme.textPrimary(scheme))
                Text(detail)
                    .font(.system(size: 12))
                    .foregroundColor(Theme.subtleText(scheme))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
    }
}
