import SwiftUI
import UIKit

struct MessageRow: View {
    let message: ChatMessage
    let versionInfo: MessageVersionInfo?
    let isInteractionDisabled: Bool
    let scheme: ColorScheme
    let onEdit: () -> Void
    let onRegenerate: () -> Void
    let onShowUsage: () -> Void
    let onPreviousVersion: () -> Void
    let onNextVersion: () -> Void

    @State private var isReasoningExpanded: Bool
    @State private var isUserMessageExpanded = false

    init(message: ChatMessage,
         versionInfo: MessageVersionInfo?,
         isInteractionDisabled: Bool,
         scheme: ColorScheme,
         onEdit: @escaping () -> Void,
         onRegenerate: @escaping () -> Void,
         onShowUsage: @escaping () -> Void,
         onPreviousVersion: @escaping () -> Void,
         onNextVersion: @escaping () -> Void) {
        self.message = message
        self.versionInfo = versionInfo
        self.isInteractionDisabled = isInteractionDisabled
        self.scheme = scheme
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
        let layout = UserMessageTextLayout.layout(messageID: message.id, content: message.content)
        let isCollapsed = layout.isCollapsible && !isUserMessageExpanded
        let displayText = isCollapsed ? layout.collapsedPreview : message.content
        let stateKey = isCollapsed ? "c" : "e"
        let attributedText = UserMessageTextLayout.attributed(
            text: displayText,
            cacheKey: "\(message.id.uuidString)-\(stateKey)"
        )
        return userRowContent(layout: layout, isCollapsed: isCollapsed, attributedText: attributedText)
    }

    private func userRowContent(
        layout: UserMessageLayoutInfo,
        isCollapsed: Bool,
        attributedText: NSAttributedString
    ) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Spacer(minLength: 44)
            VStack(alignment: .trailing, spacing: 6) {
                VStack(alignment: .leading, spacing: 6) {
                    NativeAttributedLabel(
                        attributedText: attributedText,
                        numberOfLines: isCollapsed ? UserMessageTextLayout.collapsedLineLimit : 0,
                        maxWidth: layout.contentWidth,
                        textAlignment: .left
                    )
                    .frame(width: layout.contentWidth, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)

                    if layout.isCollapsible {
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

    private func toggleUserMessageExpansion() {
        Haptics.light()
        isUserMessageExpanded.toggle()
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
                        NativeAttributedLabel(
                            attributedText: MarkdownTextRenderer.assistantStreamingText(message.content, scheme: scheme),
                            numberOfLines: 0,
                            maxWidth: assistantTextWidth,
                            textAlignment: .left
                        )
                        .fixedSize(horizontal: false, vertical: true)
                    } else {
                        MarkdownView(text: message.content,
                                     maxWidth: assistantTextWidth,
                                     cacheKey: message.id.uuidString)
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

    private var assistantTextWidth: CGFloat {
        max(UIScreen.main.bounds.width - 32, 120)
    }

    private var reasoningTextWidth: CGFloat {
        max(UIScreen.main.bounds.width - 32 - 24, 80)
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
                NativeAttributedLabel(
                    attributedText: MarkdownTextRenderer.reasoningText(displayedReasoning, scheme: scheme),
                    numberOfLines: 0,
                    maxWidth: reasoningTextWidth,
                    textAlignment: .left
                )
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

// MARK: - Long user message layout

struct UserMessageLayoutInfo {
    let isCollapsible: Bool
    let collapsedPreview: String
    /// 文本自身的自然宽度（上限为气泡内可用的最大宽度），
    /// 用于短消息让气泡贴合内容，而不是被拉满整行。
    let contentWidth: CGFloat
}

private final class UserMessageLayoutBox {
    let info: UserMessageLayoutInfo

    init(_ info: UserMessageLayoutInfo) {
        self.info = info
    }
}

enum UserMessageTextLayout {
    static let collapsedLineLimit = 12
    private static let collapseCharacterThreshold = 600
    private static let collapseExplicitLineThreshold = 8
    private static let previewLineCount = 11

    static var width: CGFloat {
        max(UIScreen.main.bounds.width - 112, 80)
    }

    private static let layoutCache: NSCache<NSString, UserMessageLayoutBox> = {
        let cache = NSCache<NSString, UserMessageLayoutBox>()
        cache.countLimit = 120
        cache.totalCostLimit = 2_000_000
        return cache
    }()

    private static let attributedCache: NSCache<NSString, NSAttributedString> = {
        let cache = NSCache<NSString, NSAttributedString>()
        cache.countLimit = 80
        cache.totalCostLimit = 2_000_000
        return cache
    }()

    static func layout(messageID: UUID, content: String) -> UserMessageLayoutInfo {
        let width = self.width
        let key = "\(messageID.uuidString)-\(Int(width))" as NSString
        if let cached = layoutCache.object(forKey: key) {
            return cached.info
        }

        let info = computeLayout(content: content, width: width)
        layoutCache.setObject(UserMessageLayoutBox(info), forKey: key, cost: max(content.utf16.count, 1))
        return info
    }

    static func attributed(text: String, cacheKey: String) -> NSAttributedString {
        let key = cacheKey as NSString
        if let cached = attributedCache.object(forKey: key) {
            return cached
        }

        let attributed = MarkdownTextRenderer.userText(text)
        attributedCache.setObject(attributed, forKey: key, cost: max(text.utf16.count, 1) * 2)
        return attributed
    }

    private static func computeLayout(content: String, width: CGFloat) -> UserMessageLayoutInfo {
        let explicitLineCount = content.components(separatedBy: .newlines).count
        guard content.count >= collapseCharacterThreshold ||
              explicitLineCount >= collapseExplicitLineThreshold else {
            return UserMessageLayoutInfo(
                isCollapsible: false,
                collapsedPreview: content,
                contentWidth: naturalWidth(for: content, maxWidth: width)
            )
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
        // Only the first 13 lines are needed to decide whether the bubble is
        // taller than the 12-line limit and to build the collapsed preview.
        container.maximumNumberOfLines = 13
        container.lineBreakMode = .byWordWrapping
        layoutManager.addTextContainer(container)
        storage.addLayoutManager(layoutManager)
        layoutManager.ensureLayout(for: container)

        let glyphRange = layoutManager.glyphRange(for: container)
        let glyphEnd = NSMaxRange(glyphRange)
        var glyphIndex = glyphRange.location
        var lineCount = 0
        var previewEndGlyph = glyphEnd

        while glyphIndex < glyphEnd {
            var lineRange = NSRange(location: 0, length: 0)
            layoutManager.lineFragmentRect(forGlyphAt: glyphIndex, effectiveRange: &lineRange)
            if lineRange.length == 0 { break }
            lineCount += 1
            if lineCount == previewLineCount {
                previewEndGlyph = NSMaxRange(lineRange)
            }
            glyphIndex = NSMaxRange(lineRange)
        }

        guard lineCount > collapsedLineLimit else {
            return UserMessageLayoutInfo(
                isCollapsible: false,
                collapsedPreview: content,
                contentWidth: width
            )
        }

        let previewGlyphRange = NSRange(
            location: glyphRange.location,
            length: max(previewEndGlyph - glyphRange.location, 0)
        )
        let previewCharacterRange = layoutManager.characterRange(
            forGlyphRange: previewGlyphRange,
            actualGlyphRange: nil
        )
        let source = content as NSString
        let previewLimit = min(
            previewCharacterRange.location + previewCharacterRange.length,
            source.length
        )
        var preview = source.substring(to: previewLimit)
        while let last = preview.last, last.isWhitespace {
            preview.removeLast()
        }
        preview += "…"

        return UserMessageLayoutInfo(
            isCollapsible: true,
            collapsedPreview: preview,
            contentWidth: width
        )
    }

    private static func naturalWidth(for content: String, maxWidth: CGFloat) -> CGFloat {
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
        let rect = attributed.boundingRect(
            with: CGSize(width: maxWidth, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            context: nil
        )
        // 加一点余量，避免中文字形在边界处被判定为需要换行。
        return min(maxWidth, max(ceil(rect.width) + 2, 1))
    }
}

extension MessageRow: Equatable {
    static func == (lhs: MessageRow, rhs: MessageRow) -> Bool {
        lhs.message == rhs.message &&
            lhs.versionInfo == rhs.versionInfo &&
            lhs.isInteractionDisabled == rhs.isInteractionDisabled &&
            lhs.scheme == rhs.scheme
    }
}
