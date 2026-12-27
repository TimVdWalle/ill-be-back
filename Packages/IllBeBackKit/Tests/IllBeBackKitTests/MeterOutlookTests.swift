import Foundation
import Testing
@testable import IllBeBackKit

struct MeterOutlookTests {
    private let period: TimeInterval = 5 * 3600
    private let start = christmasEve
    private let forecaster = Forecaster(calendar: .brussels)

    /// A 5-hour window with `used` percent after `elapsed` seconds.
    private func session(used: Double, after elapsed: TimeInterval) -> MeterState {
        let snapshot = UsageSnapshot(date: start.addingTimeInterval(elapsed), used: used, total: 100, resetDate: start.addingTimeInterval(period), period: period)
        return MeterState(id: "session", title: "5-hour limit", unit: .percent, period: period, forecasts: false, snapshots: [snapshot])
    }

    @Test func coloursShortWindowsByCurrentUsage() {
        // Five minutes in, before the pace counts: only the usage decides.
        let now = start.addingTimeInterval(5 * 60)
        #expect(session(used: 69, after: 5 * 60).outlook(using: forecaster, now: now) == .creditsLeft)
        #expect(session(used: 70, after: 5 * 60).outlook(using: forecaster, now: now) == .reachingQuota)
        #expect(session(used: 90, after: 5 * 60).outlook(using: forecaster, now: now) == .shortage)
    }

    @Test func coloursShortWindowsByPace() {
        // After one hour, 17% ends at 85% at the reset, 19% at 95%, and 30% runs out.
        let now = start.addingTimeInterval(3600)
        #expect(session(used: 17, after: 3600).outlook(using: forecaster, now: now) == .creditsLeft)
        #expect(session(used: 19, after: 3600).outlook(using: forecaster, now: now) == .reachingQuota)
        #expect(session(used: 30, after: 3600).outlook(using: forecaster, now: now) == .shortage)
    }

    @Test func warnsOnlyWhenNotOnTrack() throws {
        let now = start.addingTimeInterval(3600)
        #expect(session(used: 10, after: 3600).warning(using: forecaster, now: now) == nil)

        let reaching = try #require(session(used: 19, after: 3600).warning(using: forecaster, now: now))
        #expect(reaching == MeterWarning(text: "5h: ~95% used at reset", outlook: .reachingQuota))

        // 50% after one hour runs out after two hours, three hours before the reset.
        let short = try #require(session(used: 50, after: 3600).warning(using: forecaster, now: now))
        #expect(short.outlook == .shortage)
        #expect(short.text.hasPrefix("5h runs out ~"))
        #expect(short.text.hasSuffix(", 3h before reset"))
    }

    @Test func warnsAboutForecastLimits() throws {
        let reset = start.addingTimeInterval(4 * 86400)
        let weekly: TimeInterval = 7 * 86400
        // 20% a day since the period started three days ago: 140% by the reset.
        let meter = MeterState(id: "weekly", title: "Weekly limit", unit: .percent, period: weekly, snapshots: (0...3).map { day in
            UsageSnapshot(date: start.addingTimeInterval(Double(day - 3) * 86400), used: Double(day + 1) * 20, total: 100, resetDate: reset, period: weekly)
        })

        let warning = try #require(meter.warning(using: forecaster, now: start))
        #expect(warning.outlook == .shortage)
        #expect(warning.text.hasPrefix("Week runs out "))
        #expect(try #require(meter.projectedUsage(using: forecaster, now: start)) > 100)
    }

    @Test func ranksUrgencyByOutlookThenUsage() {
        let now = start.addingTimeInterval(3600)
        let quiet = session(used: 10, after: 3600)
        let busy = session(used: 15, after: 3600)
        let running = session(used: 30, after: 3600)

        #expect(quiet.urgency(using: forecaster, now: now) < busy.urgency(using: forecaster, now: now))
        #expect(busy.urgency(using: forecaster, now: now) < running.urgency(using: forecaster, now: now))
        #expect(running.urgency(using: forecaster, now: now) >= 2)
    }
}
