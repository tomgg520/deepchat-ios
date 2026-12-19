import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var apiKeys: APIKeyStore
    @EnvironmentObject private var settings: AppSettings
    @EnvironmentObject private var store: ChatController
    @Environment(\.presentationMode) private var presentation
    @Environment(\.colorScheme) private var scheme

    @State private var keyInput = ""
    @State private var keyMessage: String?
    @State private var keyMessageIsError = false
    @State private var balance: BalanceResponse?
    @State private var balanceError: String?
    @State private var isLoadingBalance = false
    @State private var balanceRequestID = UUID()
    @State private var showClearConfirmation = false

    private var isBusy: Bool { store.isStreaming }

    private var canSaveKey: Bool {
        !isBusy && !keyInput.trimmed.isEmpty
    }

    var body: some View {
        NavigationView {
            List {
                keySection
                balanceSection
                defaultsSection
                appearanceSection
                dataSection
                aboutSection
            }
            .listStyle(InsetGroupedListStyle())
            .background(Theme.background(scheme).edgesIgnoringSafeArea(.all))
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("完成") {
                        presentation.wrappedValue.dismiss()
                    }
                }
            }
            .onAppear(perform: loadBalanceIfNeeded)
            .alert(isPresented: $showClearConfirmation) {
                Alert(
                    title: Text("清空全部对话？"),
                    message: Text("将删除本机保存的所有对话记录，此操作不可恢复。"),
                    primaryButton: .destructive(Text("清空")) {
                        store.clearAllConversations()
                        Haptics.success()
                    },
                    secondaryButton: .cancel(Text("取消"))
                )
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .accentColor(Theme.accent)
    }

    // MARK: - API Key

    private var maskedKey: String {
        let key = apiKeys.apiKey
        if key.count <= 10 {
            return String(repeating: "•", count: max(key.count, 4))
        }
        return "\(key.prefix(4))••••••••\(key.suffix(4))"
    }

    private var keySection: some View {
        Section(
            header: Text("API Key"),
            footer: Text("API Key 只保存在本机，优先存入系统钥匙串；若系统钥匙串不可用，则存入应用私有存储。仅用于通过 HTTPS 访问 DeepSeek API。")
        ) {
            VStack(alignment: .leading, spacing: 11) {
                HStack {
                    Text("状态")
                        .font(.system(size: 14))
                        .foregroundColor(Theme.textPrimary(scheme))
                    Spacer()
                    Text(apiKeys.hasKey ? (apiKeys.usesFallback ? "已保存（应用私有存储）" : "已保存") : "未设置")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(apiKeys.hasKey ? (apiKeys.usesFallback ? Theme.warning : Theme.success) : Theme.subtleText(scheme))
                }

                if apiKeys.hasKey {
                    HStack {
                        Text("当前 Key")
                            .font(.system(size: 14))
                            .foregroundColor(Theme.textPrimary(scheme))
                        Spacer()
                        Text(maskedKey)
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundColor(Theme.subtleText(scheme))
                    }
                }

                HStack(spacing: 8) {
                    Image(systemName: "key.fill")
                        .font(.system(size: 13))
                        .foregroundColor(Theme.subtleText(scheme))
                    SecureField("输入新的 API Key", text: $keyInput)
                        .font(.system(size: 15))
                        .foregroundColor(Theme.textPrimary(scheme))
                        .keyboardType(.asciiCapable)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Theme.background(scheme))
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .stroke(Theme.border(scheme), lineWidth: 1)
                )

                if let message = keyMessage {
                    Text(message)
                        .font(.system(size: 12))
                        .foregroundColor(keyMessageIsError ? Theme.danger : Theme.success)
                        .fixedSize(horizontal: false, vertical: true)
                }

                HStack(spacing: 10) {
                    Button(action: saveKey) {
                        Text("保存 Key")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(canSaveKey ? Theme.accent : Theme.accent.opacity(0.4))
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(PlainButtonStyle())
                    .disabled(!canSaveKey)

                    if apiKeys.hasKey {
                        Button(action: clearKey) {
                            Text("移除")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundColor(Theme.danger)
                                .padding(.horizontal, 16)
                                .padding(.vertical, 10)
                                .background(Theme.danger.opacity(0.10))
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        }
                        .buttonStyle(PlainButtonStyle())
                        .disabled(isBusy)
                        .opacity(isBusy ? 0.4 : 1)
                    }
                }

                if isBusy {
                    Text("正在生成回复，暂时无法修改或移除 API Key。")
                        .font(.system(size: 11))
                        .foregroundColor(Theme.subtleText(scheme))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.vertical, 2)
        }
    }

    // MARK: - Balance

    private var balanceSection: some View {
        Section(header: Text("账户余额")) {
            balanceContent
        }
    }

    @ViewBuilder
    private var balanceContent: some View {
        if !apiKeys.hasKey {
            Text("保存 API Key 后可查询账户余额。")
                .font(.system(size: 13))
                .foregroundColor(Theme.subtleText(scheme))
        } else if let response = balance {
            if response.balanceInfos.isEmpty {
                Text("没有可用的余额信息。")
                    .font(.system(size: 13))
                    .foregroundColor(Theme.subtleText(scheme))
            }

            ForEach(response.balanceInfos) { info in
                balanceRow(info)
            }

            if response.isAvailable == false {
                HStack(alignment: .top, spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 11))
                        .padding(.top, 2)
                    Text("账户当前不可用，请检查余额或账户状态。")
                        .font(.system(size: 12))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundColor(Theme.warning)
                .padding(.vertical, 2)
            }

            if let error = balanceError {
                balanceErrorRow(error)
            }

            refreshBalanceButton
        } else if isLoadingBalance {
            HStack(spacing: 9) {
                ProgressView()
                    .scaleEffect(0.8)
                Text("正在查询余额…")
                    .font(.system(size: 13))
                    .foregroundColor(Theme.subtleText(scheme))
            }
            .padding(.vertical, 2)
        } else if let error = balanceError {
            VStack(alignment: .leading, spacing: 8) {
                balanceErrorRow(error)
                Button(action: loadBalance) {
                    Label("重试", systemImage: "arrow.clockwise")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(Theme.accent)
                }
                .buttonStyle(PlainButtonStyle())
            }
            .padding(.vertical, 2)
        } else {
            refreshBalanceButton
        }
    }

    private func balanceRow(_ info: BalanceInfo) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(info.currency.uppercased())
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Theme.subtleText(scheme))
                Spacer()
                Text(info.totalBalance)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(Theme.accent)
            }
            Text("充值余额 \(info.toppedUpBalance) · 赠送余额 \(info.grantedBalance)")
                .font(.system(size: 11))
                .foregroundColor(Theme.subtleText(scheme))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 2)
    }

    private func balanceErrorRow(_ message: String) -> some View {
        Text(message)
            .font(.system(size: 12))
            .foregroundColor(Theme.danger)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var refreshBalanceButton: some View {
        Button(action: loadBalance) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.clockwise")
                Text(isLoadingBalance ? "查询中…" : "刷新余额")
            }
            .font(.system(size: 13, weight: .medium))
            .foregroundColor(Theme.accent)
        }
        .buttonStyle(PlainButtonStyle())
        .disabled(isLoadingBalance)
        .opacity(isLoadingBalance ? 0.45 : 1)
    }

    // MARK: - Defaults

    private var defaultsSection: some View {
        Section(
            header: Text("默认设置"),
            footer: Text("这些设置会立即生效，并保存为下次启动时的默认值。")
        ) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("默认模型")
                        .font(.system(size: 14))
                        .foregroundColor(Theme.textPrimary(scheme))
                    Spacer()
                    Picker("默认模型", selection: $settings.model) {
                        ForEach(ChatModel.allCases) { model in
                            Text(model.displayName).tag(model)
                        }
                    }
                    .pickerStyle(MenuPickerStyle())
                    .labelsHidden()
                }

                Divider()

                Toggle(isOn: $settings.webSearchEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("联网模式")
                            .font(.system(size: 14))
                            .foregroundColor(Theme.textPrimary(scheme))
                        Text("由 DeepSeek 服务端搜索网页")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.subtleText(scheme))
                    }
                }
                .toggleStyle(SwitchToggleStyle())

                Divider()

                Toggle(isOn: $settings.thinkingEnabled) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("深度思考")
                            .font(.system(size: 14))
                            .foregroundColor(Theme.textPrimary(scheme))
                        Text("展示思考过程，提升复杂问题的回答质量")
                            .font(.system(size: 11))
                            .foregroundColor(Theme.subtleText(scheme))
                    }
                }
                .toggleStyle(SwitchToggleStyle())

                if settings.model == .pro && settings.webSearchEnabled {
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 11))
                            .padding(.top, 2)
                        Text("4 Pro 可能不支持联网工具，建议使用 4.1 Flash。")
                            .font(.system(size: 12))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .foregroundColor(Theme.warning)
                    .padding(9)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.warning.opacity(0.10))
                    .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
            }
            .padding(.vertical, 4)
        }
    }

    // MARK: - Appearance

    private var appearanceSection: some View {
        Section(
            header: Text("外观"),
            footer: Text("选择「跟随系统」时，会自动跟随 iOS 的浅色或深色模式。")
        ) {
            Picker("外观", selection: $settings.appearance) {
                ForEach(AppAppearance.allCases) { appearance in
                    Text(appearance.title).tag(appearance)
                }
            }
            .pickerStyle(SegmentedPickerStyle())
            .padding(.vertical, 4)
        }
    }

    // MARK: - Data

    private var dataSection: some View {
        Section(
            header: Text("数据"),
            footer: Text(isBusy ? "正在生成回复，暂时无法清空对话。" : "对话记录只保存在本机，清空后不可恢复。")
        ) {
            Button(action: { showClearConfirmation = true }) {
                HStack {
                    Text("清空全部对话")
                        .font(.system(size: 14))
                        .foregroundColor(Theme.danger)
                    Spacer()
                    Text("\(store.conversations.count) 个")
                        .font(.system(size: 12))
                        .foregroundColor(Theme.subtleText(scheme))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(PlainButtonStyle())
            .disabled(isBusy || store.conversations.isEmpty)
            .opacity(isBusy || store.conversations.isEmpty ? 0.4 : 1)
        }
    }

    // MARK: - About

    private var aboutSection: some View {
        Section(header: Text("关于")) {
            VStack(alignment: .leading, spacing: 10) {
                InfoRow(label: "版本", value: "1.4.3")
                InfoRow(label: "模型", value: "4.1 Flash / 4 Pro")
                InfoRow(label: "系统要求", value: "iOS 14.0 及以上")
                Text("DeepChat 直接连接 DeepSeek 官方 API。对话与 API Key 只保存在本机；联网由 DeepSeek 服务端工具完成，并在回答中标注来源。")
                    .font(.system(size: 11))
                    .foregroundColor(Theme.subtleText(scheme))
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, 2)
        }
    }

    // MARK: - Actions

    private func saveKey() {
        let key = keyInput.trimmed
        guard !key.isEmpty, !isBusy else { return }

        do {
            try apiKeys.save(key)
            keyInput = ""
            keyMessage = apiKeys.usesFallback ? "已保存到应用私有存储" : "已保存"
            keyMessageIsError = false
            balance = nil
            balanceError = nil
            Haptics.success()
            loadBalance()
        } catch {
            keyMessage = "保存失败：\(error.localizedDescription)"
            keyMessageIsError = true
            Haptics.warning()
        }
    }

    private func clearKey() {
        guard !isBusy else { return }
        balanceRequestID = UUID()
        isLoadingBalance = false
        apiKeys.clear()
        keyInput = ""
        keyMessage = "已移除 API Key"
        keyMessageIsError = false
        balance = nil
        balanceError = nil
        Haptics.light()
    }

    private func loadBalanceIfNeeded() {
        guard apiKeys.hasKey, balance == nil, !isLoadingBalance else { return }
        loadBalance()
    }

    private func loadBalance() {
        let key = apiKeys.apiKey.trimmed
        guard !key.isEmpty else { return }

        let requestID = UUID()
        balanceRequestID = requestID
        balance = nil
        isLoadingBalance = true
        balanceError = nil

        DeepSeekClient.fetchBalance(apiKey: key) { result in
            DispatchQueue.main.async {
                guard self.balanceRequestID == requestID else { return }
                self.isLoadingBalance = false
                switch result {
                case .success(let response):
                    self.balance = response
                    self.balanceError = nil
                case .failure(let error):
                    self.balance = nil
                    self.balanceError = error.errorDescription ?? "余额查询失败"
                }
            }
        }
    }
}
