import Foundation

/// DeepSeek API prices are published in CNY per one million tokens.
/// The values below were checked against the official pricing page on 2026-12-17.
struct TokenPrice {
    let cacheHitInput: Decimal
    let cacheMissInput: Decimal
    let output: Decimal
}

struct ModelPrice {
    let name: String
    let peak: TokenPrice
    let offPeak: TokenPrice
}

enum PriceTier {
    case peak
    case offPeak

    var title: String {
        switch self {
        case .peak: return "高峰时段"
        case .offPeak: return "空闲时段"
        }
    }
}

struct CostEstimate {
    let model: ChatModel
    let tier: PriceTier
    let pricedAt: Date
    let cacheHitTokens: Int
    let cacheMissTokens: Int
    let outputTokens: Int
    let inputCost: Decimal
    let outputCost: Decimal

    var totalCost: Decimal { inputCost + outputCost }
    var totalTokens: Int { cacheHitTokens + cacheMissTokens + outputTokens }
}

enum Pricing {
    /// Prices in CNY per million tokens.
    static let flashPrice = ModelPrice(
        name: "DeepSeek-V4.1-Flash",
        peak: TokenPrice(cacheHitInput: decimal("0.04"),
                         cacheMissInput: decimal("2"),
                         output: decimal("8")),
        offPeak: TokenPrice(cacheHitInput: decimal("0.02"),
                            cacheMissInput: decimal("1"),
                            output: decimal("4"))
    )

    static let proPrice = ModelPrice(
        name: "DeepSeek-V4-Pro",
        peak: TokenPrice(cacheHitInput: decimal("0.30"),
                         cacheMissInput: decimal("9"),
                         output: decimal("27")),
        offPeak: TokenPrice(cacheHitInput: decimal("0.15"),
                            cacheMissInput: decimal("4.5"),
                            output: decimal("13.5"))
    )

    static let scheduleNote = "高峰时段为北京时间工作日 9:00–12:00、14:00–18:00；周末为空闲时段。"
    static let pricingDateNote = "单价依据 DeepSeek 官方人民币价格页（2026-12-17 查询），联网工具调用目前不单独收费。"

    static func price(for model: ChatModel) -> ModelPrice {
        model == .flash ? flashPrice : proPrice
    }

    /// DeepSeek's peak-hours policy uses Beijing time and Monday–Friday.
    static func tier(for date: Date) -> PriceTier {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Shanghai") ?? .current
        let components = calendar.dateComponents([.weekday, .hour, .minute], from: date)
        let weekday = components.weekday ?? 1
        guard (2...6).contains(weekday) else { return .offPeak }

        let minutes = (components.hour ?? 0) * 60 + (components.minute ?? 0)
        let inMorningPeak = minutes >= 9 * 60 && minutes < 12 * 60
        let inAfternoonPeak = minutes >= 14 * 60 && minutes < 18 * 60
        return (inMorningPeak || inAfternoonPeak) ? .peak : .offPeak
    }

    static func rules(for tier: PriceTier, model: ChatModel) -> TokenPrice {
        let price = price(for: model)
        return tier == .peak ? price.peak : price.offPeak
    }

    /// Estimates one assistant turn from its returned usage.
    ///
    /// Reasoning tokens are part of `completionTokens`, so they are already in
    /// the output charge and must not be billed a second time. Web search tool
    /// calls have no separate charge at the time of writing.
    static func estimate(for message: ChatMessage) -> CostEstimate? {
        guard let usage = message.usage else { return nil }

        let promptTokens = max(usage.promptTokens, 0)
        let cacheHit = max(0, min(usage.cacheHitTokens, promptTokens))
        let cacheMiss = max(0, promptTokens - cacheHit)
        let output = max(usage.completionTokens, 0)
        let tier = tier(for: message.createdAt)
        let rule = rules(for: tier, model: message.model)

        let inputCost = cost(tokens: cacheHit, price: rule.cacheHitInput)
            + cost(tokens: cacheMiss, price: rule.cacheMissInput)
        let outputCost = cost(tokens: output, price: rule.output)

        return CostEstimate(model: message.model,
                            tier: tier,
                            pricedAt: message.createdAt,
                            cacheHitTokens: cacheHit,
                            cacheMissTokens: cacheMiss,
                            outputTokens: output,
                            inputCost: inputCost,
                            outputCost: outputCost)
    }

    private static func cost(tokens: Int, price: Decimal) -> Decimal {
        Decimal(max(tokens, 0)) * price / Decimal(1_000_000)
    }

    private static func decimal(_ value: String) -> Decimal {
        Decimal(string: value, locale: Locale(identifier: "en_US_POSIX")) ?? 0
    }
}
