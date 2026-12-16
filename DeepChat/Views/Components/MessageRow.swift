import SwiftUI
import UIKit

struct MessageRow: View {
    @Environment(\.colorScheme) private var scheme

    let message: ChatMessage
    let canRetry: Bool
    let onRetry: () -> Void

    @State private var isReasoningExpanded: Bool

    init(message: ChatMessage, canRetry: Bool, onRetry: @escaping () -> Void) {
        self.message = message
        self.canRetry = canRetry
        self.onRetry = onRetry
        _isReasoningExpanded = State(initialValue: message.isStreaming)
    }

    var body: some View {
        Group {
            if message.role == .user {
                userBubble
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

    private var userBubble: some View {
        HStack(alignment: .top, spacing: 8) {
            Spacer(minLength: 44)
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
                footer
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
        VStack(alignment: .leading, spacing: 8) {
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

            if canRetry {
                Button(action: {
                    Haptics.light()
                    onRetry()
                }) {
                    Label("重试", systemImage: "arrow.clockwise")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundColor(Theme.accent)
                }
                .buttonStyle(PlainButtonStyle())
            }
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
        VStack(alignment: .leading, spacing: 3) {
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

            if let usage = message.usage, usage.totalOrComputed > 0 {
                Text("输入 \(Format.tokens(usage.promptTokens)) · 输出 \(Format.tokens(usage.completionTokens)) · 缓存命中 \(Format.tokens(usage.cacheHitTokens)) · 思考 \(Format.tokens(usage.reasoningTokens))")
                    .font(.system(size: 10.5))
                    .foregroundColor(Theme.subtleText(scheme))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func copyContent() {
        guard !message.content.isEmpty else { return }
        UIPasteboard.general.string = message.content
        Haptics.light()
    }
}
