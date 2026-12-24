import Foundation
import Testing
@testable import IllBeBackKit

struct ProviderTests {
    private let now = Date(timeIntervalSince1970: 1_798_120_000) // 2026-12-24T13:46:40Z

    private func fixture(_ name: String) throws -> Data {
        let url = try #require(Bundle.module.url(forResource: name, withExtension: nil, subdirectory: "Fixtures"))
        return try Data(contentsOf: url)
    }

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
    }
}
