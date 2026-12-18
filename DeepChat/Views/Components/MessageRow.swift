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
    @State private var isUserMessageExpanded = false

    private static let collapseCharacterThreshold = 600
    private static let collapseExplicitLineThreshold = 8
    private static let collapsedLineLimit = 12
    private static let userTextHorizontalChrome: CGFloat = 112
    private static let userLineCountCache = NSCache<NSString, NSNumber>()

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
                VStack(alignment: .leading, spacing: 6) {
                    Text(message.content)
                        .font(.system(size: 16))
                        .foregroundColor(.white)
                        .lineSpacing(4)
                        .lineLimit(shouldCollapseUserText && !isUserMessageExpanded ? Self.collapsedLineLimit : nil)
                        .truncationMode(.tail)
                        .fixedSize(horizontal: false, vertical: true)

                    if shouldCollapseUserText {
                        Button(action: toggleUserMessageExpansion) {
                            HStack(spacing: 4) {
                                Text(isUserMessageExpanded ? "收起" : "展开全文")
                                Image(systemName: isUserMessageExpanded ? "chevron.up" : "chevron.down")
                            }
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white.opacity(0.92))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(Color.white.opacity(0.16))
                            .clipShape(Capsule())
                        }
                        .buttonStyle(PlainButtonStyle())
                        .accessibilityLabel(Text(isUserMessageExpanded ? "收起消息" : "展开完整消息"))
                    }
                }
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

    private var shouldCollapseUserText: Bool {
        let content = message.content
        let explicitLineCount = content.components(separatedBy: .newlines).count
        guard content.count >= Self.collapseCharacterThreshold ||
              explicitLineCount >= Self.collapseExplicitLineThreshold else {
            return false
        }
        return renderedUserLineCount() > Self.collapsedLineLimit
    }

    private func toggleUserMessageExpansion() {
        Haptics.light()
        isUserMessageExpanded.toggle()
    }

    /// Counts the lines the user bubble would render on this screen width.
    /// Long-message rows are cached so streaming updates do not re-layout them repeatedly.
    private func renderedUserLineCount() -> Int {
        let content = message.content
        let width = max(UIScreen.main.bounds.width - Self.userTextHorizontalChrome, 80)
        let key = "\(message.id.uuidString)-\(Int(width))-\(content.hashValue)" as NSString

        if let cached = Self.userLineCountCache.object(forKey: key) {
            return cached.intValue
        }

        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 4
        paragraph.lineBreakMode = .byWordWrapping
        let attributed = NSAttributedString(
            string: content,
            attributes: [
                .font: UIFont.systemFont(ofSize: 16),
                .paragraphStyle: paragraph
            ]
        )

        let storage = NSTextStorage(attributedString: attributed)
        let layoutManager = NSLayoutManager()
        let container = NSTextContainer(
            size: CGSize(width: width, height: CGFloat.greatestFiniteMagnitude)
        )
        container.lineFragmentPadding = 0
        container.maximumNumberOfLines = 0
        container.lineBreakMode = .byWordWrapping
        layoutManager.addTextContainer(container)
        storage.addLayoutManager(layoutManager)
        layoutManager.ensureLayout(for: container)

        let glyphRange = layoutManager.glyphRange(for: container)
        let glyphEnd = NSMaxRange(glyphRange)
        var glyphIndex = glyphRange.location
        var lineCount = 0

        while glyphIndex < glyphEnd {
            var lineRange = NSRange(location: 0, length: 0)
            layoutManager.lineFragmentRect(forGlyphAt: glyphIndex, effectiveRange: &lineRange)
            if lineRange.length == 0 { break }
            lineCount += 1
            glyphIndex = NSMaxRange(lineRange)
        }

        Self.userLineCountCache.setObject(NSNumber(value: lineCount), forKey: key)
        return lineCount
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
