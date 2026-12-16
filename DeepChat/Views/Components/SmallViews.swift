import SwiftUI

struct BrandMark: View {
    let size: CGFloat

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                .fill(Theme.bubbleGradient)
                .frame(width: size, height: size)
                .shadow(color: Theme.accent.opacity(0.22), radius: 10, x: 0, y: 5)

            Image(systemName: "bubble.left.fill")
                .font(.system(size: size * 0.40, weight: .semibold))
                .foregroundColor(.white)
        }
    }
}

struct SuggestionRow: View {
    @Environment(\.colorScheme) private var scheme

    let icon: String
    let title: String
    let detail: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(Theme.accent)
                .frame(width: 30, height: 30)
                .background(Theme.accent.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Theme.textPrimary(scheme))
                Text(detail)
                    .font(.system(size: 13))
                    .foregroundColor(Theme.subtleText(scheme))
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)
        }
        .padding(12)
        .background(Theme.surface(scheme))
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Theme.border(scheme), lineWidth: 1)
        )
    }
}

struct ToggleChip: View {
    @Environment(\.colorScheme) private var scheme

    let icon: String
    let title: String
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: {
            Haptics.light()
            action()
        }) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                Text(title)
                    .font(.system(size: 13, weight: .medium))
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 7)
            .foregroundColor(isOn ? Theme.accent : Theme.subtleText(scheme))
            .background(isOn ? Theme.accent.opacity(0.14) : Theme.surface(scheme))
            .clipShape(Capsule())
            .overlay(
                Capsule()
                    .stroke(isOn ? Theme.accent.opacity(0.45) : Theme.border(scheme), lineWidth: 1)
            )
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text(isOn ? "已开启" : "已关闭"))
    }
}

struct InfoRow: View {
    @Environment(\.colorScheme) private var scheme

    let label: String
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label)
                .font(.system(size: 14))
                .foregroundColor(Theme.textPrimary(scheme))
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: 14))
                .foregroundColor(Theme.subtleText(scheme))
                .multilineTextAlignment(.trailing)
        }
    }
}
