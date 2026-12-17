import SwiftUI
import UIKit

struct MessageRow: View {
    @Environment(\.colorScheme) private var scheme

    let message: ChatMessage
    let versionInfo: MessageVersionInfo?
    let isInteractionDisabled: Bool
    let onEdit: () -> Void
    let onRegenerate: () -> Void
    let onShowUsage: () -> Void
    let onPreviousVersion: () -> Void
    let onNextVersion: () -> Void

    @State private var isReasoningExpanded: Bool

    init(message: ChatMessage,
         versionInfo: MessageVersionInfo?,
         isInteractionDisabled: Bool,
         onEdit: @escaping () -> Void,
         onRegenerate: @escaping () -> Void,
         onShowUsage: @escaping () -> Void,
         onPreviousVersion: @escaping () -> Void,
         onNextVersion: @escaping () -> Void) {
        self.message = message
        self.versionInfo = versionInfo
        self.isInteractionDisabled = isInteractionDisabled
        self.onEdit = onEdit
        self.onRegenerate = onRegenerate
        self.onShowUsage = onShowUsage
        self.onPreviousVersion = onPreviousVersion
        self.onNextVersion = onNextVersion
        _isReasoningExpanded = State(initialValue: message.isStreaming)
    }

    var body: some View {
        Group {
            if message.role == .user {
                userRow
            } else {
                assistantRow
            }
        }
        .onChange(of: message.isStreaming) { streaming in
            if !streaming {
                isReasoningExpanded = false
            }
        }
    }

    // MARK: - User

    private var userRow: some View {
        HStack(alignment: .top, spacing: 8) {
            Spacer(minLength: 44)
            VStack(alignment: .trailing, spacing: 6) {
                Text(message.content)
                    .font(.system(size: 16))
                    .foregroundColor(.white)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Theme.bubbleGradient)
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .contextMenu {
                        Button(action: copyContent) {
                            Label("复制", systemImage: "doc.on.doc")
                        }
                    }

                HStack(spacing: 6) {
                    if let info = versionInfo, info.total > 1 {
                        VersionSwitcher(info: info,
                                        isDisabled: isInteractionDisabled,
                                        onPrevious: onPreviousVersion,
                                        onNext: onNextVersion)
                    }
                    RowActionButton(icon: "pencil",
                                    title: "修改",
                                    isDisabled: isInteractionDisabled,
                                    action: onEdit)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
    }

    // MARK: - Assistant

    private var assistantRow: some View {
        VStack(alignment: .leading, spacing: 9) {
            if !message.displayReasoning.isEmpty {
                reasoningPanel
            }

            if !message.content.isEmpty {
                Group {
                    if message.isStreaming {
                        Text(message.content)
                            .font(.system(size: 16))
                            .foregroundColor(Theme.textPrimary(scheme))
                            .lineSpacing(5)
                            .fixedSize(horizontal: false, vertical: true)
                    } else {
                        MarkdownView(text: message.content)
                    }
                }
                .contextMenu {
                    Button(action: copyContent) {
                        Label("复制", systemImage: "doc.on.doc")
                    }
                }
            }

            if message.isStreaming &&
                (message.status != nil ||
                 (message.content.isEmpty && message.displayReasoning.isEmpty)) {
                statusRow
            }

            if let note = message.finishNote,
               message.errorMessage == nil,
               !message.isStreaming {
                Text(note)
                    .font(.system(size: 12))
                    .foregroundColor(Theme.warning)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let error = message.errorMessage {
                errorCard(error)
            }

            if !message.annotations.isEmpty {
                sourcesView
            }

            if !message.isStreaming {
                assistantActions
                footer
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var assistantActions: some View {
        HStack(spacing: 6) {
            if let info = versionInfo, info.total > 1 {
                VersionSwitcher(info: info,
                                isDisabled: isInteractionDisabled,
                                onPrevious: onPreviousVersion,
                                onNext: onNextVersion)
            }

            RowActionButton(icon: "arrow.clockwise",
                            title: "重新生成",
                            isDisabled: isInteractionDisabled,
                            action: onRegenerate)

            if let usage = message.usage, usage.totalOrComputed > 0 {
                RowActionButton(icon: "chart.bar",
                                title: "本轮用量",
                                isDisabled: isInteractionDisabled,
                                action: onShowUsage)
            }
        }
    }

    private var displayedReasoning: String {
        let full = message.displayReasoning
        guard message.isStreaming, full.count > 2000 else { return full }
        return "…\n" + String(full.suffix(2000))
    }

    private var reasoningPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button(action: {
                withAnimation(.easeInOut(duration: 0.18)) {
                    isReasoningExpanded.toggle()
                }
            }) {
                HStack(spacing: 7) {
                    Image(systemName: "lightbulb")
                        .font(.system(size: 12, weight: .semibold))
                    Text(message.isStreaming ? "正在思考" : "思考过程")
                        .font(.system(size: 13, weight: .medium))
                    Spacer(minLength: 6)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .semibold))
                        .rotationEffect(.degrees(isReasoningExpanded ? 180 : 0))
                }
                .foregroundColor(Theme.subtleText(scheme))
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
            }
            .buttonStyle(PlainButtonStyle())

            if isReasoningExpanded {
                Divider().opacity(0.4).padding(.horizontal, 12)
                Text(displayedReasoning)
                    .font(.system(size: 13.5))
                    .lineSpacing(4)
                    .foregroundColor(Theme.subtleText(scheme))
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
            }
        }
        .background(Theme.surfaceAlt(scheme))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var statusRow: some View {
        HStack(spacing: 7) {
            ProgressView()
                .progressViewStyle(CircularProgressViewStyle(tint: Theme.accent))
                .scaleEffect(0.7)
                .frame(width: 14, height: 14)
            Text(message.status ?? "正在生成…")
                .font(.system(size: 13))
                .foregroundColor(Theme.subtleText(scheme))
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func errorCard(_ error: String) -> some View {
        HStack(alignment: .top, spacing: 7) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 12))
                .foregroundColor(Theme.danger)
                .padding(.top, 2)
            Text(error)
                .font(.system(size: 13.5))
                .foregroundColor(Theme.danger)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.danger.opacity(0.08))
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 11, style: .continuous)
                .stroke(Theme.danger.opacity(0.25), lineWidth: 1)
        )
    }

    private var sourcesView: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("来源")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(Theme.subtleText(scheme))

            ForEach(Array(message.annotations.prefix(8))) { citation in
                if let url = URL(string: citation.url),
                   let scheme = url.scheme?.lowercased(),
                   scheme == "http" || scheme == "https" {
                    Link(destination: url) {
                        sourceLabel(citation)
                    }
                } else {
                    sourceLabel(citation)
                }
            }
        }
    }

    private func sourceLabel(_ citation: Citation) -> some View {
        HStack(spacing: 7) {
            Image(systemName: "globe")
                .font(.system(size: 11, weight: .medium))
            VStack(alignment: .leading, spacing: 1) {
                Text(citation.displayTitle)
                    .font(.system(size: 12.5, weight: .medium))
                    .lineLimit(1)
                if !citation.host.isEmpty && citation.host != citation.displayTitle {
                    Text(citation.host)
                        .font(.system(size: 11))
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 6)
            Image(systemName: "arrow.up.right")
                .font(.system(size: 10, weight: .semibold))
        }
        .foregroundColor(Theme.accent)
    }

    private var footer: some View {
        HStack(spacing: 8) {
            Text(message.model.displayName)
            if message.webSearch {
                Text("联网")
            }
            if message.thinking {
                Text("深度思考")
            }
            if let usage = message.usage, usage.totalOrComputed > 0 {
                Text("共 \(Format.tokens(usage.totalOrComputed)) tokens")
            }
        }
        .font(.system(size: 11))
        .foregroundColor(Theme.subtleText(scheme))
    }

    private func copyContent() {
        guard !message.content.isEmpty else { return }
        UIPasteboard.general.string = message.content
        Haptics.light()
    }
}

// MARK: - Row actions

private struct RowActionButton: View {
    @Environment(\.colorScheme) private var scheme

    let icon: String
    let title: String
    let isDisabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: {
            guard !isDisabled else { return }
            Haptics.light()
            action()
        }) {
            HStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 10.5, weight: .semibold))
                Text(title)
                    .font(.system(size: 11.5, weight: .medium))
            }
            .foregroundColor(Theme.subtleText(scheme).opacity(isDisabled ? 0.45 : 1))
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(Theme.surface(scheme))
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(Theme.border(scheme), lineWidth: 1)
            )
        }
        .buttonStyle(PlainButtonStyle())
        .disabled(isDisabled)
    }
}

private struct VersionSwitcher: View {
    @Environment(\.colorScheme) private var scheme

    let info: MessageVersionInfo
    let isDisabled: Bool
    let onPrevious: () -> Void
    let onNext: () -> Void

    private var previousDisabled: Bool {
        isDisabled || !info.canGoPrevious
    }

    private var nextDisabled: Bool {
        isDisabled || !info.canGoNext
    }

    var body: some View {
        HStack(spacing: 1) {
            Button(action: {
                guard !previousDisabled else { return }
                Haptics.light()
                onPrevious()
            }) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 10, weight: .semibold))
                    .frame(width: 26, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PlainButtonStyle())
            .disabled(previousDisabled)

            Text(info.displayText)
                .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                .frame(minWidth: 28)

            Button(action: {
                guard !nextDisabled else { return }
                Haptics.light()
                onNext()
            }) {
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .frame(width: 26, height: 26)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PlainButtonStyle())
            .disabled(nextDisabled)
        }
        .foregroundColor(Theme.subtleText(scheme))
        .padding(.horizontal, 3)
        .background(Theme.surface(scheme))
        .clipShape(Capsule())
        .overlay(
            Capsule()
                .stroke(Theme.border(scheme), lineWidth: 1)
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("消息版本 \(info.index)，共 \(info.total) 个"))
    }
}
