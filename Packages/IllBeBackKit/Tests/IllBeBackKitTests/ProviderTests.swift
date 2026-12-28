import Foundation
import Testing
@testable import IllBeBackKit

struct ProviderTests {
    private let now = christmasEve

    @Test func readsClaudeLimitsFromStreamJSON() throws {
        let reading = try ClaudeUsage.decode(streamJSON: fixture("claude-usage.jsonl")).reading(now: now)

        #expect(reading.meters.map(\.id) == ["session", "weekly", "weekly_scoped-opus"])
        #expect(reading.meters.map(\.title) == ["5-hour limit", "Weekly limit", "Weekly Opus limit"])
        #expect(reading.meters.map(\.used) == [20, 23, 7.5])
        #expect(reading.meters.map(\.forecasts) == [false, true, true])
        #expect(reading.meters[0].resetDate == Date(timeIntervalSince1970: 1_798_135_200))
        #expect(abs(reading.meters[2].resetDate.timeIntervalSince1970 - 1_798_329_600.123456) < 0.001)
        #expect(reading.meters.map(\.unit) == [.percent, .percent, .percent])
    }

    @Test func failsWithoutClaudeUsageReport() {
        #expect(throws: ClaudeUsage.DecodingError.self) {
            try ClaudeUsage.decode(streamJSON: Data(#"{"type":"result"}"#.utf8))
        }
    }

    @Test func readsCodexRateLimits() throws {
        let reading = try CodexUsage.decode(from: fixture("codex-rate-limits.json")).reading(now: now)

        #expect(reading.plan == "plus")
        #expect(reading.meters.map(\.id) == ["session", "weekly"])
        #expect(reading.meters.map(\.title) == ["5-hour limit", "Weekly limit"])
        #expect(reading.meters.map(\.used) == [25, 40])
        #expect(reading.meters.map(\.period) == [5 * 3600, 7 * 86400])
        #expect(reading.meters[1].resetDate == Date(timeIntervalSince1970: 1_798_329_600))
    }

    @Test func readsCopilotCredits() throws {
        let reading = try #require(try Entitlement.decode(from: fixture("entitlement.json")).reading)

        #expect(reading.plan == "business")
        #expect(reading.meters.count == 1)
        #expect(reading.meters[0].unit == .credits)
        #expect(reading.meters[0].period == nil)
        #expect(reading.meters[0].used == 5499)
        #expect(reading.meters[0].total == 30000)
        #expect(reading.meters[0].resetDate == Date(timeIntervalSince1970: 1_793_491_200))
    }

    @Test func fallsBackToUsedWithoutCreditsUsed() throws {
        let json = """
        {"quotas": {"resetDate": "2026-11-01", "premiumInteractionsQuota": {"total": 300, "used": 42.5}}}
        """
        let reading = try #require(try Entitlement.decode(from: Data(json.utf8)).reading)

        #expect(reading.meters[0].used == 42.5)
        #expect(reading.meters[0].resetDate == Date(timeIntervalSince1970: 1_793_491_200))
    }

    @Test func skipsCopilotWithoutResetDate() throws {
        let json = #"{"quotas": {"premiumInteractionsQuota": {"total": 300, "used": 1}}}"#
        #expect(try Entitlement.decode(from: Data(json.utf8)).reading == nil)
    }

    @Test func readsClaudeLimitsWithoutResetOrPercent() throws {
        let line = #"{"usage_report":{"rate_limits":{"limits":[{"kind":"session","percent":0},{"kind":"weekly_all"},{"kind":"daily_scoped","percent":5,"scope":{"model":{"display_name":"Sonnet"}}}]}}}"#
        let reading = try ClaudeUsage.decode(streamJSON: Data(line.utf8)).reading(now: now)

        // A limit without a percentage is left out; one without a reset starts now.
        #expect(reading.meters.map(\.id) == ["session", "daily_scoped-all"])
        #expect(reading.meters[0].resetDate == now.addingTimeInterval(5 * 3600))
        #expect(reading.meters[1].title == "Sonnet limit")
        #expect(reading.meters[1].forecasts == false)
    }

    @Test func namesCodexWindowsByLength() {
        #expect(CodexWindow(seconds: 30 * 60).title == "30-minute limit")
        #expect(CodexWindow(seconds: 30 * 60).id == "window-30m")
        #expect(CodexWindow(seconds: 3 * 86400).title == "3-day limit")
        #expect(CodexWindow(seconds: 3 * 86400).forecasts)
        #expect(!CodexWindow(seconds: 5 * 3600).forecasts)
    }
}
