import Foundation

/// Response of the private `https://github.com/github-copilot/chat/entitlement` endpoint.
/// Only the fields IllBeBack needs are decoded.
public struct Entitlement: Decodable, Sendable {
    public let plan: String?
    public let quotas: Quotas

    public struct Quotas: Decodable, Sendable {
        public let resetDate: String?
        public let resetDateUtc: String?
        public let premiumInteractionsQuota: Quota
    }

    public struct Quota: Decodable, Sendable {
        public let total: Double
        public let used: Double
        public let creditsUsed: Double?
    }

    public static func decode(from data: Data) throws -> Entitlement {
        try JSONDecoder().decode(Entitlement.self, from: data)
    }

    public var creditsUsed: Double {
        quotas.premiumInteractionsQuota.creditsUsed ?? quotas.premiumInteractionsQuota.used
    }

    public var creditsTotal: Double {
        quotas.premiumInteractionsQuota.total
    }

    public var resetDate: Date? {
        if let date = quotas.resetDateUtc.flatMap(ISO8601.parse) { return date }
        if let resetDate = quotas.resetDate {
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = [.withFullDate]
            return formatter.date(from: resetDate)
        }
        return nil
    }

    /// The monthly credits as a provider reading; `nil` without a reset date.
    public var reading: ProviderReading? {
        guard let resetDate else { return nil }
        return ProviderReading(plan: plan, meters: [
            MeterReading(id: "monthly", title: "Monthly credits", unit: .credits, period: nil, forecasts: true, used: creditsUsed, total: creditsTotal, resetDate: resetDate),
        ])
    }
}
