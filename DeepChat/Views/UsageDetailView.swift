import SwiftUI
import Foundation

struct UsageDetailView: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.presentationMode) private var presentation

    let message: ChatMessage

    private var usage: TokenUsage? { message.usage }
    private var estimate: CostEstimate? { Pricing.estimate(for: message) }

    var body: some View {
        NavigationView {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let usage = usage, let estimate = estimate {
                        costCard(estimate)
                        tokenCard(usage, estimate: estimate)
                        priceCard(estimate)
                        footnote
                    } else {
                        noDataCard
                    }
                }
                .padding(16)
            }
            .background(Theme.background(scheme).edgesIgnoringSafeArea(.all))
            .navigationTitle("本轮用量")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("完成") {
                        presentation.wrappedValue.dismiss()
                    }
                }
            }
        }
        .navigationViewStyle(StackNavigationViewStyle())
        .accentColor(Theme.accent)
    }

    // MARK: - Cards

    private func costCard(_ estimate: CostEstimate) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("本轮回复预估消耗")
                .font(.system(size: 13, weight: .medium))
                .foregroundColor(Theme.subtleText(scheme))

            Text(Format.yuan(estimate.totalCost))
                .font(.system(size: 32, weight: .bold))
                .foregroundColor(Theme.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.6)

            HStack(spacing: 6) {
                Text(message.model.displayName)
                Text("·")
                Text(estimate.tier.title)
                Text("·")
                Text(Format.beijingTime(estimate.pricedAt))
            }
            .font(.system(size: 12))
            .foregroundColor(Theme.subtleText(scheme))
            .fixedSize(horizontal: false, vertical: true)

            Text("实际扣费以 DeepSeek 平台账单为准。")
                .font(.system(size: 11))
                .foregroundColor(Theme.subtleText(scheme))
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface(scheme))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Theme.border(scheme), lineWidth: 1)
        )
    }

    private func tokenCard(_ usage: TokenUsage, estimate: CostEstimate) -> some View {
        card(title: "Token 明细") {
            VStack(spacing: 9) {
                UsageBreakdownRow(label: "总 tokens",
                                  value: Format.wholeNumber(usage.totalOrComputed),
                                  emphasized: true)
                Divider().opacity(0.5)
                UsageBreakdownRow(label: "输入 tokens",
                                  value: Format.wholeNumber(usage.promptTokens))
                UsageBreakdownRow(label: "缓存命中",
                                  value: Format.wholeNumber(estimate.cacheHitTokens))
                UsageBreakdownRow(label: "缓存未命中",
                                  value: Format.wholeNumber(estimate.cacheMissTokens))
                Divider().opacity(0.5)
                UsageBreakdownRow(label: "输出 tokens",
                                  value: Format.wholeNumber(usage.completionTokens))
                if usage.reasoningTokens > 0 {
                    UsageBreakdownRow(label: "其中深度思考",
                                      value: Format.wholeNumber(usage.reasoningTokens),
                                      note: "已包含在输出 tokens 内，不重复计费")
                }
            }
        }
    }

    private func priceCard(_ estimate: CostEstimate) -> some View {
        card(title: "费用明细") {
            VStack(spacing: 9) {
                UsageBreakdownRow(label: "输入费用",
                                  value: Format.yuan(estimate.inputCost))
                UsageBreakdownRow(label: "输出费用",
                                  value: Format.yuan(estimate.outputCost))
                Divider().opacity(0.5)
                UsageBreakdownRow(label: "合计",
                                  value: Format.yuan(estimate.totalCost),
                                  emphasized: true)

                VStack(alignment: .leading, spacing: 6) {
                    Text("本次适用单价（\(estimate.tier.title)，人民币 / 百万 tokens）")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(Theme.subtleText(scheme))
                    priceLine("缓存命中输入", price: Pricing.rules(for: estimate.tier, model: message.model).cacheHitInput)
                    priceLine("缓存未命中输入", price: Pricing.rules(for: estimate.tier, model: message.model).cacheMissInput)
                    priceLine("输出", price: Pricing.rules(for: estimate.tier, model: message.model).output)
                }
                .padding(.top, 4)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func priceLine(_ title: String, price: Decimal) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text("¥\(NSDecimalNumber(decimal: price).stringValue) / 百万")
                .font(.system(size: 11.5).monospacedDigit())
        }
        .font(.system(size: 11.5))
        .foregroundColor(Theme.subtleText(scheme))
    }

    private var footnote: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(Pricing.scheduleNote)
            Text(Pricing.pricingDateNote)
            Text("费用按消息发起时间估算；服务器实际计费时间与最终金额以 DeepSeek 平台为准。")
        }
        .font(.system(size: 11))
        .foregroundColor(Theme.subtleText(scheme))
        .lineSpacing(3)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 2)
    }

    private var noDataCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "chart.bar")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(Theme.subtleText(scheme))
                Text("没有用量数据")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundColor(Theme.textPrimary(scheme))
            }

            Text("这条回复没有返回 usage，可能是在请求完成前被停止、请求失败，或接口没有提供用量。")
                .font(.system(size: 13))
                .foregroundColor(Theme.subtleText(scheme))
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface(scheme))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Theme.border(scheme), lineWidth: 1)
        )
    }

    private func card<Content: View>(title: String,
                                     @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Theme.textPrimary(scheme))
            content()
        }
        .padding(15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface(scheme))
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Theme.border(scheme), lineWidth: 1)
        )
    }
}

private struct UsageBreakdownRow: View {
    @Environment(\.colorScheme) private var scheme

    let label: String
    let value: String
    var note: String? = nil
    var emphasized: Bool = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.system(size: emphasized ? 14 : 13.5,
                                  weight: emphasized ? .semibold : .regular))
                    .foregroundColor(emphasized ? Theme.textPrimary(scheme) : Theme.textPrimary(scheme).opacity(0.82))
                if let note = note {
                    Text(note)
                        .font(.system(size: 10.5))
                        .foregroundColor(Theme.subtleText(scheme))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: emphasized ? 14 : 13.5,
                              weight: emphasized ? .semibold : .medium).monospacedDigit())
                .foregroundColor(emphasized ? Theme.accent : Theme.textPrimary(scheme))
                .multilineTextAlignment(.trailing)
        }
    }
}
