import SwiftUI
import UIKit

/// A self-sizing UILabel wrapper for long attributed text.
///
/// Rendering a long answer through a single native TextKit label is much
/// cheaper than building dozens of SwiftUI `Text` views (one per Markdown
/// paragraph / list item) and lets UIKit lay out and draw just one text view.
struct NativeAttributedLabel: UIViewRepresentable {
    let attributedText: NSAttributedString
    let numberOfLines: Int
    let maxWidth: CGFloat
    var textAlignment: NSTextAlignment = .left

    func makeUIView(context: Context) -> UILabel {
        let label = UILabel()
        label.backgroundColor = .clear
        label.numberOfLines = numberOfLines
        label.lineBreakMode = .byWordWrapping
        label.textAlignment = textAlignment
        label.preferredMaxLayoutWidth = maxWidth
        label.setContentCompressionResistancePriority(.required, for: .vertical)
        label.setContentHuggingPriority(.required, for: .vertical)
        // 短消息传入按文本测量的宽度时，标签应贴合该宽度，而不是被拉伸到行宽。
        label.setContentHuggingPriority(.required, for: .horizontal)
        return label
    }

    func updateUIView(_ label: UILabel, context: Context) {
        var needsInvalidation = false

        if label.numberOfLines != numberOfLines {
            label.numberOfLines = numberOfLines
            needsInvalidation = true
        }
        if label.textAlignment != textAlignment {
            label.textAlignment = textAlignment
            needsInvalidation = true
        }
        if abs(label.preferredMaxLayoutWidth - maxWidth) > 0.5 {
            label.preferredMaxLayoutWidth = maxWidth
            needsInvalidation = true
        }
        if label.attributedText == nil || !label.attributedText!.isEqual(to: attributedText) {
            label.attributedText = attributedText
            needsInvalidation = true
        }

        if needsInvalidation {
            label.invalidateIntrinsicContentSize()
        }
    }
}

/// A self-sizing, selectable native text view for completed messages.
///
/// `UILabel` can draw attributed text efficiently but does not support text
/// selection. Using a non-editable, non-scrolling `UITextView` lets UIKit's
/// own selection gestures and copy menu handle partial selection on iOS 14,
/// while still rendering the whole message as one attributed string.
struct NativeSelectableTextView: UIViewRepresentable {
    let attributedText: NSAttributedString
    let maxWidth: CGFloat
    var textAlignment: NSTextAlignment = .left

    func makeUIView(context: Context) -> SelfSizingTextView {
        let view = SelfSizingTextView()
        view.backgroundColor = .clear
        view.isEditable = false
        view.isSelectable = true
        view.isScrollEnabled = false
        // UITextView 自身也是 UIScrollView。即使关闭了滚动，也显式关闭它的
        // 平移手势和文本拖拽，避免和外层聊天 ScrollView 的原生滑动抢触摸；
        // 长按选字、拖动选区手柄和复制菜单不受影响。
        view.isMultipleTouchEnabled = false
        view.panGestureRecognizer.isEnabled = false
        view.textDragInteraction?.isEnabled = false
        view.showsVerticalScrollIndicator = false
        view.showsHorizontalScrollIndicator = false
        view.textContainerInset = .zero
        view.textContainer.lineFragmentPadding = 0
        view.textContainer.widthTracksTextView = true
        view.textContainer.maximumNumberOfLines = 0
        view.textContainer.lineBreakMode = .byWordWrapping
        view.textAlignment = textAlignment
        view.dataDetectorTypes = []
        view.adjustsFontForContentSizeCategory = false
        view.setContentCompressionResistancePriority(.required, for: .vertical)
        view.setContentHuggingPriority(.required, for: .vertical)
        view.setContentHuggingPriority(.required, for: .horizontal)
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.measurementWidth = maxWidth
        return view
    }

    func updateUIView(_ view: SelfSizingTextView, context: Context) {
        view.measurementWidth = maxWidth

        if view.textAlignment != textAlignment {
            view.textAlignment = textAlignment
        }

        if view.attributedText == nil || !view.attributedText!.isEqual(to: attributedText) {
            view.attributedText = attributedText
            view.invalidateIntrinsicContentSize()
        }
    }
}

final class SelfSizingTextView: UITextView {
    var measurementWidth: CGFloat = 0 {
        didSet {
            if abs(oldValue - measurementWidth) > 0.5 {
                invalidateIntrinsicContentSize()
            }
        }
    }

    override var intrinsicContentSize: CGSize {
        guard measurementWidth > 0 else {
            return CGSize(width: UIView.noIntrinsicMetric, height: 0)
        }
        let fitting = sizeThatFits(
            CGSize(width: measurementWidth, height: CGFloat.greatestFiniteMagnitude)
        )
        return CGSize(width: UIView.noIntrinsicMetric, height: ceil(fitting.height))
    }
}

enum MarkdownTextRenderer {
    private static let accent = UIColor(red: 0.30, green: 0.42, blue: 1.00, alpha: 1.00)

    private static let lightCache = makeCache()
    private static let darkCache = makeCache()
    private static let inlineRegex: NSRegularExpression? = {
        let pattern = "(`[^`]+`|\\*\\*[^*]+\\*\\*|\\*[^*\\n]+\\*|_[^_\\n]+_|\\[[^\\]]+\\]\\([^)]+\\))"
        return try? NSRegularExpression(pattern: pattern)
    }()

    private static func makeCache() -> NSCache<NSString, NSAttributedString> {
        let cache = NSCache<NSString, NSAttributedString>()
        cache.countLimit = 80
        cache.totalCostLimit = 6_000_000
        return cache
    }

    static func primaryColor(_ scheme: ColorScheme) -> UIColor {
        scheme == .dark
            ? UIColor(white: 1.0, alpha: 0.94)
            : UIColor(red: 0.08, green: 0.09, blue: 0.12, alpha: 1.00)
    }

    static func subtleColor(_ scheme: ColorScheme) -> UIColor {
        scheme == .dark
            ? UIColor(white: 1.0, alpha: 0.55)
            : UIColor(white: 0.0, alpha: 0.50)
    }

    private static func codeBackgroundColor(_ scheme: ColorScheme) -> UIColor {
        scheme == .dark
            ? UIColor(red: 0.055, green: 0.065, blue: 0.09, alpha: 1.00)
            : UIColor(red: 0.945, green: 0.95, blue: 0.965, alpha: 1.00)
    }

    static func userText(_ text: String) -> NSAttributedString {
        let style = paragraphStyle(lineSpacing: 4, paragraphSpacing: 0)
        return NSAttributedString(
            string: text,
            attributes: [
                .font: UIFont.systemFont(ofSize: 16),
                .foregroundColor: UIColor.white,
                .paragraphStyle: style
            ]
        )
    }

    static func assistantStreamingText(_ text: String, scheme: ColorScheme) -> NSAttributedString {
        let style = paragraphStyle(lineSpacing: 5, paragraphSpacing: 0)
        return NSAttributedString(
            string: text,
            attributes: [
                .font: UIFont.systemFont(ofSize: 16),
                .foregroundColor: primaryColor(scheme),
                .paragraphStyle: style
            ]
        )
    }

    static func reasoningText(_ text: String, scheme: ColorScheme) -> NSAttributedString {
        let style = paragraphStyle(lineSpacing: 4, paragraphSpacing: 0)
        return NSAttributedString(
            string: text,
            attributes: [
                .font: UIFont.systemFont(ofSize: 13.5),
                .foregroundColor: subtleColor(scheme),
                .paragraphStyle: style
            ]
        )
    }

    /// Renders all Markdown blocks of a completed message as one attributed
    /// string. Results are cached by message id for the active color scheme.
    static func markdown(_ source: String, cacheKey: String, scheme: ColorScheme) -> NSAttributedString {
        let cache = scheme == .dark ? darkCache : lightCache
        let key = cacheKey as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }

        let rendered = buildMarkdown(source, scheme: scheme)
        cache.setObject(rendered, forKey: key, cost: max(rendered.length, 1) * 4)
        return rendered
    }

    private static func buildMarkdown(_ source: String, scheme: ColorScheme) -> NSAttributedString {
        let blocks = MarkdownParser.parse(source)
        guard !blocks.isEmpty else { return NSAttributedString(string: "") }

        let output = NSMutableAttributedString()
        for (index, block) in blocks.enumerated() {
            let isLast = index == blocks.count - 1

            switch block.kind {
            case .paragraph(let content):
                let style = paragraphStyle(lineSpacing: 5, paragraphSpacing: 9)
                let font = UIFont.systemFont(ofSize: 16)
                appendInline(content, to: output, fontSize: 16, font: font, color: primaryColor(scheme), style: style)
                appendSeparator(to: output, isLast: isLast, style: style, font: font, color: primaryColor(scheme))

            case .heading(let level, let content):
                let size: CGFloat = level <= 1 ? 20 : (level == 2 ? 18 : 16)
                let font = UIFont.systemFont(ofSize: size, weight: .semibold)
                let style = paragraphStyle(lineSpacing: 4, paragraphSpacing: 9)
                appendInline(content, to: output, fontSize: size, font: font, color: primaryColor(scheme), style: style)
                appendSeparator(to: output, isLast: isLast, style: style, font: font, color: primaryColor(scheme))

            case .bullet(let content):
                let style = paragraphStyle(lineSpacing: 4, paragraphSpacing: 6, headIndent: 16, firstLineHeadIndent: 0)
                let font = UIFont.systemFont(ofSize: 16)
                let bulletFont = UIFont.systemFont(ofSize: 16, weight: .bold)
                output.append(NSAttributedString(
                    string: "•  ",
                    attributes: [.font: bulletFont, .foregroundColor: accent, .paragraphStyle: style]
                ))
                appendInline(content, to: output, fontSize: 16, font: font, color: primaryColor(scheme), style: style)
                appendSeparator(to: output, isLast: isLast, style: style, font: font, color: primaryColor(scheme))

            case .numbered(let number, let content):
                let style = paragraphStyle(lineSpacing: 4, paragraphSpacing: 6, headIndent: 20, firstLineHeadIndent: 0)
                let font = UIFont.systemFont(ofSize: 16)
                output.append(NSAttributedString(
                    string: "\(number).  ",
                    attributes: [
                        .font: UIFont.systemFont(ofSize: 15, weight: .semibold),
                        .foregroundColor: accent,
                        .paragraphStyle: style
                    ]
                ))
                appendInline(content, to: output, fontSize: 16, font: font, color: primaryColor(scheme), style: style)
                appendSeparator(to: output, isLast: isLast, style: style, font: font, color: primaryColor(scheme))

            case .quote(let content):
                let style = paragraphStyle(lineSpacing: 4, paragraphSpacing: 9, headIndent: 12, firstLineHeadIndent: 12)
                let font = UIFont.systemFont(ofSize: 15)
                appendInline(content, to: output, fontSize: 15, font: font, color: subtleColor(scheme), style: style)
                appendSeparator(to: output, isLast: isLast, style: style, font: font, color: subtleColor(scheme))

            case .code(_, let content):
                let style = paragraphStyle(lineSpacing: 2, paragraphSpacing: 10, headIndent: 8, firstLineHeadIndent: 8)
                let font = UIFont.monospacedSystemFont(ofSize: 12.5, weight: .regular)
                output.append(NSAttributedString(
                    string: content,
                    attributes: [
                        .font: font,
                        .foregroundColor: primaryColor(scheme),
                        .backgroundColor: codeBackgroundColor(scheme),
                        .paragraphStyle: style
                    ]
                ))
                appendSeparator(to: output, isLast: isLast, style: style, font: font, color: primaryColor(scheme))

            case .divider:
                let style = paragraphStyle(lineSpacing: 0, paragraphSpacing: 8)
                style.alignment = .center
                let font = UIFont.systemFont(ofSize: 12)
                output.append(NSAttributedString(
                    string: "────────",
                    attributes: [.font: font, .foregroundColor: subtleColor(scheme), .paragraphStyle: style]
                ))
                appendSeparator(to: output, isLast: isLast, style: style, font: font, color: subtleColor(scheme))
            }
        }
        return output
    }

    private static func appendSeparator(
        to output: NSMutableAttributedString,
        isLast: Bool,
        style: NSParagraphStyle,
        font: UIFont,
        color: UIColor
    ) {
        guard !isLast else { return }
        output.append(NSAttributedString(
            string: "\n",
            attributes: [.font: font, .foregroundColor: color, .paragraphStyle: style]
        ))
    }

    private static func paragraphStyle(
        lineSpacing: CGFloat,
        paragraphSpacing: CGFloat,
        headIndent: CGFloat = 0,
        firstLineHeadIndent: CGFloat = 0
    ) -> NSMutableParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.lineSpacing = lineSpacing
        style.paragraphSpacing = paragraphSpacing
        style.lineBreakMode = .byWordWrapping
        style.headIndent = headIndent
        style.firstLineHeadIndent = firstLineHeadIndent
        style.alignment = .left
        return style
    }

    private static func appendInline(
        _ content: String,
        to output: NSMutableAttributedString,
        fontSize: CGFloat,
        font: UIFont,
        color: UIColor,
        style: NSParagraphStyle
    ) {
        let baseAttributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: style
        ]
        guard let regex = inlineRegex else {
            output.append(NSAttributedString(string: content, attributes: baseAttributes))
            return
        }

        let source = content as NSString
        var cursor = 0
        let fullRange = NSRange(location: 0, length: source.length)
        for match in regex.matches(in: content, options: [], range: fullRange) {
            if match.range.location > cursor {
                let plainRange = NSRange(location: cursor, length: match.range.location - cursor)
                output.append(NSAttributedString(string: source.substring(with: plainRange), attributes: baseAttributes))
            }
            let token = source.substring(with: match.range)
            output.append(attributedToken(token, fontSize: fontSize, color: color, paragraphStyle: style))
            cursor = match.range.location + match.range.length
        }
        if cursor < source.length {
            output.append(NSAttributedString(string: source.substring(from: cursor), attributes: baseAttributes))
        }
    }

    private static func attributedToken(
        _ token: String,
        fontSize: CGFloat,
        color: UIColor,
        paragraphStyle: NSParagraphStyle
    ) -> NSAttributedString {
        var attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: fontSize),
            .foregroundColor: color,
            .paragraphStyle: paragraphStyle
        ]
        var text = token

        if token.hasPrefix("`") && token.hasSuffix("`") && token.count > 2 {
            text = String(token.dropFirst().dropLast())
            attributes[.font] = UIFont.monospacedSystemFont(ofSize: max(fontSize - 1.5, 11), weight: .regular)
            attributes[.foregroundColor] = accent
        } else if token.hasPrefix("**") && token.hasSuffix("**") && token.count > 4 {
            text = String(token.dropFirst(2).dropLast(2))
            attributes[.font] = UIFont.systemFont(ofSize: fontSize, weight: .semibold)
        } else if token.hasPrefix("*") && token.hasSuffix("*") && token.count > 2 {
            text = String(token.dropFirst().dropLast())
            attributes[.font] = UIFont.italicSystemFont(ofSize: fontSize)
        } else if token.hasPrefix("_") && token.hasSuffix("_") && token.count > 2 {
            text = String(token.dropFirst().dropLast())
            attributes[.font] = UIFont.italicSystemFont(ofSize: fontSize)
        } else if token.hasPrefix("["), let closing = token.range(of: "](") {
            let labelStart = token.index(after: token.startIndex)
            text = String(token[labelStart..<closing.lowerBound])
            attributes[.foregroundColor] = accent
            attributes[.underlineStyle] = NSUnderlineStyle.single.rawValue
        }

        return NSAttributedString(string: text, attributes: attributes)
    }
}
