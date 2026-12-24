import Foundation

/// Rate limits of a Claude subscription, as reported in the `usage_report` of
/// Claude Code's `/usage` command (`claude -p /usage --output-format stream-json`).
/// See https://code.claude.com/docs/en/agent-sdk/typescript.
public struct ClaudeUsage: Decodable, Sendable {
    public struct RateLimits: Decodable, Sendable {
        public let limits: [Limit]?
    }

    public struct Limit: Decodable, Sendable {
        /// E.g. `session`, `weekly_all` or `weekly_scoped`.
        public let kind: String
        public let group: String?
        /// Percentage of the limit used, 0 to 100.
        public let percent: Double?
        public let resetsAt: String?
        public let scope: Scope?
    }

    public struct Scope: Decodable, Sendable {
        public let model: Model?

        public struct Model: Decodable, Sendable {
            public let id: String?
            public let displayName: String?
        }
    }

    public let rateLimits: RateLimits?

    public enum DecodingError: Error {
        case missingUsageReport
    }

    /// Decodes the `usage_report` from the stream-json output of Claude Code.
    public static func decode(streamJSON data: Data) throws -> ClaudeUsage {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase

        struct Message: Decodable {
            let usageReport: ClaudeUsage?
        }

        for line in data.split(separator: UInt8(ascii: "\n")) {
            guard line.contains(Array("usage_report".utf8)),
                  let report = try? decoder.decode(Message.self, from: Data(line)).usageReport
            else { continue }
            return report
        }
        throw DecodingError.missingUsageReport
    }

    /// The limits as meters. A limit without a reset date has not been used
    /// yet; it is assumed to start now.
    public func reading(now: Date) -> ProviderReading {
        let meters = (rateLimits?.limits ?? []).compactMap { limit -> MeterReading? in
            guard let percent = limit.percent else { return nil }

            let id: String
            let title: String
            let period: TimeInterval
            switch limit.kind {
            case "session":
                (id, title, period) = ("session", "5-hour limit", 5 * 60 * 60)
            case "weekly_all":
                (id, title, period) = ("weekly", "Weekly limit", 7 * 24 * 60 * 60)
            default:
                let name = limit.scope?.model?.displayName ?? limit.scope?.model?.id ?? limit.kind
                let isWeekly = limit.group == "weekly" || limit.kind.hasPrefix("weekly")
                (id, title, period) = (
                    "\(limit.kind)-\(limit.scope?.model?.id ?? "all")",
                    isWeekly ? "Weekly \(name) limit" : "\(name) limit",
                    isWeekly ? 7 * 24 * 60 * 60 : 5 * 60 * 60
                )
            }

            let resetDate = limit.resetsAt.flatMap(ISO8601.parse) ?? now.addingTimeInterval(period)
            return MeterReading(id: id, title: title, unit: .percent, period: period, forecasts: period >= 24 * 60 * 60, used: percent, total: 100, resetDate: resetDate)
        }
        return ProviderReading(plan: nil, meters: meters)
    }
}

enum ISO8601 {
    /// Parses ISO 8601 timestamps with or without fractional seconds of any
    /// precision, e.g. `2026-11-09T16:59:59.902585+00:00` or `2025-12-23T16:00:00.000Z`.
    static func parse(_ string: String) -> Date? {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]

        guard let dot = string.firstIndex(of: ".") else { return formatter.date(from: string) }
        let digits = string[string.index(after: dot)...].prefix { $0.isNumber }
        let fraction = Double("0." + digits) ?? 0
        let trimmed = String(string[..<dot]) + string[digits.endIndex...]
        return formatter.date(from: trimmed)?.addingTimeInterval(fraction)
    }
}
