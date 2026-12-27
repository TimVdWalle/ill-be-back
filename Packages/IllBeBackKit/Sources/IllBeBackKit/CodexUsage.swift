import Foundation

/// Result of the `account/rateLimits/read` request of `codex app-server`, which
/// reports the Codex rate limits of a ChatGPT subscription.
/// See https://developers.openai.com/codex/app-server.
public struct CodexUsage: Decodable, Sendable {
    public struct Snapshot: Decodable, Sendable {
        public let primary: Window?
        public let secondary: Window?
        public let planType: String?
    }

    public struct Window: Decodable, Sendable {
        /// Percentage of the limit used, 0 to 100.
        public let usedPercent: Double
        public let windowDurationMins: Double?
        /// Unix timestamp in seconds.
        public let resetsAt: Double?
    }

    public let rateLimits: Snapshot?

    public static func decode(from data: Data) throws -> CodexUsage {
        try JSONDecoder().decode(CodexUsage.self, from: data)
    }

    public func reading(now: Date) -> ProviderReading {
        let windows = [rateLimits?.primary, rateLimits?.secondary].compactMap { $0 }
        let meters = windows.map { window in
            let period = (window.windowDurationMins ?? 7 * 24 * 60) * 60
            let resetDate = window.resetsAt.map(Date.init(timeIntervalSince1970:)) ?? now.addingTimeInterval(period)
            return CodexWindow(seconds: period).meter(used: window.usedPercent, resetDate: resetDate)
        }
        return ProviderReading(plan: rateLimits?.planType, meters: meters)
    }
}

/// A Codex rate limit window, named after its length.
public struct CodexWindow: Sendable {
    public var seconds: TimeInterval

    public init(seconds: TimeInterval) {
        self.seconds = seconds
    }

    public var id: String {
        switch seconds {
        case 7 * 24 * 60 * 60: "weekly"
        case 5 * 60 * 60: "session"
        default: "window-\(Int(seconds / 60))m"
        }
    }

    public var title: String {
        if seconds < 3600 { return "\(Int(seconds / 60))-minute limit" }
        let hours = Int((seconds / 3600).rounded())
        switch hours {
        case 168: return "Weekly limit"
        case ..<24: return "\(hours)-hour limit"
        default: return "\(hours / 24)-day limit"
        }
    }

    /// Short windows reset too quickly for a forecast to be useful.
    public var forecasts: Bool {
        seconds >= 24 * 60 * 60
    }

    public func meter(used: Double, resetDate: Date) -> MeterReading {
        MeterReading(id: id, title: title, unit: .percent, period: seconds, forecasts: forecasts, used: used, total: 100, resetDate: resetDate)
    }
}
