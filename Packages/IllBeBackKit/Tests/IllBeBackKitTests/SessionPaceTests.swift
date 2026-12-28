import Foundation
import Testing
@testable import IllBeBackKit

struct SessionPaceTests {
    private let period: TimeInterval = 5 * 3600
    private let start = christmasEve

    private func meter(used: Double, after elapsed: TimeInterval, forecasts: Bool = false) -> MeterState {
        let snapshot = UsageSnapshot(date: start.addingTimeInterval(elapsed), used: used, total: 100, resetDate: start.addingTimeInterval(period), period: period)
        return MeterState(id: "session", title: "5-hour limit", unit: .percent, period: period, forecasts: forecasts, snapshots: [snapshot])
    }

    @Test func projectsUsageAtReset() throws {
        // 30% after 2 hours: 15% per hour, 75% after 5 hours.
        let pace = try #require(meter(used: 30, after: 2 * 3600).sessionPace(now: start.addingTimeInterval(2 * 3600)))

        #expect(try abs(#require(pace.projectedUsage) - 75) < 0.001)
        #expect(pace.depletionDate == nil)
        #expect(pace.outlook == .creditsLeft)
        #expect(pace.summary == "~75% at reset")
    }

    @Test func predictsDepletionBeforeReset() throws {
        // 50% after 1 hour: runs out after 2 hours, 3 hours before the reset.
        let pace = try #require(meter(used: 50, after: 3600).sessionPace(now: start.addingTimeInterval(3600)))

        #expect(pace.depletionDate == start.addingTimeInterval(2 * 3600))
        #expect(pace.outlook == .shortage)
        #expect(pace.summary?.hasSuffix("3h before reset") == true)
    }

    @Test func doesNotExtrapolateEarlyInTheWindow() throws {
        let pace = try #require(meter(used: 10, after: 5 * 60).sessionPace(now: start.addingTimeInterval(5 * 60)))

        #expect(pace.projectedUsage == nil)
        #expect(pace.outlook == nil)
        #expect(pace.summary == nil)
    }

    @Test func ignoresEndedAndForecastWindows() {
        let ended = meter(used: 30, after: 3600)
        #expect(ended.sessionPace(now: start.addingTimeInterval(period + 1)) == nil)
        #expect(ended.hasReset(at: start.addingTimeInterval(period + 1)))
        #expect(!ended.hasReset(at: start.addingTimeInterval(3600)))

        #expect(meter(used: 30, after: 3600, forecasts: true).sessionPace(now: start.addingTimeInterval(3600)) == nil)
    }

    @Test func shortensTitles() {
        #expect(MeterState(id: "session", title: "5-hour limit", unit: .percent, period: period).shortTitle == "5h")
        #expect(MeterState(id: "window-30m", title: "30-minute limit", unit: .percent, period: 1800).shortTitle == "30m")
        #expect(MeterState(id: "weekly", title: "Weekly limit", unit: .percent, period: 7 * 86400).shortTitle == "Week")
        #expect(MeterState(id: "weekly_scoped-opus", title: "Weekly Opus limit", unit: .percent, period: 7 * 86400).shortTitle == "Opus week")
        #expect(MeterState(id: "monthly", title: "Monthly credits", unit: .credits).shortTitle == "Month")
    }

    @Test func treatsResetWindowsAsUnused() {
        let meter = meter(used: 30, after: 3600)
        #expect(meter.currentUsed(at: start.addingTimeInterval(3600)) == 30)
        #expect(meter.resetShortLabel(at: start.addingTimeInterval(3 * 3600)) == "2h")
        #expect(meter.currentUsed(at: start.addingTimeInterval(period + 1)) == 0)
        #expect(meter.resetShortLabel(at: start.addingTimeInterval(period + 1)) == nil)
    }

    @Test func picksBusiestSessionMeter() {
        let provider = ProviderState(id: .claude, meters: [
            MeterState(id: "quiet", title: "Quiet limit", unit: .percent, period: period, forecasts: false, snapshots: [
                UsageSnapshot(date: start, used: 10, total: 100, resetDate: start.addingTimeInterval(period), period: period),
            ]),
            meter(used: 30, after: 3600),
            // Busier, but it reset half an hour ago, so it is unused now.
            MeterState(id: "reset", title: "Reset limit", unit: .percent, period: 3600, forecasts: false, snapshots: [
                UsageSnapshot(date: start, used: 90, total: 100, resetDate: start.addingTimeInterval(1800), period: 3600),
            ]),
            MeterState(id: "weekly", title: "Weekly limit", unit: .percent, period: 7 * 86400, snapshots: [
                UsageSnapshot(date: start, used: 80, total: 100, resetDate: start.addingTimeInterval(86400)),
            ]),
        ])
        #expect(provider.sessionMeter(at: start.addingTimeInterval(3600))?.id == "session")
    }

    @Test func formatsDurations() {
        #expect(TimeInterval.durationLabel(45 * 60) == "45m")
        #expect(TimeInterval.durationLabel(2 * 3600 + 10 * 60) == "2h 10m")
        #expect(TimeInterval.durationLabel(3 * 3600) == "3h")
        #expect(TimeInterval.durationLabel(-60) == "0m")
    }
}
