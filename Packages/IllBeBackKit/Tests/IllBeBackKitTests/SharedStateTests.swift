import Foundation
import Testing
@testable import IllBeBackKit

struct SharedStateTests {
    private let calendar = Calendar.brussels

    private let resetDate = Date(timeIntervalSince1970: 1_793_491_200)

    private func date(day: Int, hour: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 10, day: day, hour: hour))!
    }

    private func snapshot(day: Int, hour: Int, used: Double, resetDate: Date? = nil) -> UsageSnapshot {
        UsageSnapshot(date: date(day: day, hour: hour), used: used, total: 30000, resetDate: resetDate ?? self.resetDate)
    }

    @Test func keepsLastSnapshotOfPastDaysAndAllOfToday() {
        var meter = MeterState(id: "monthly", title: "Monthly credits", unit: .credits)
        meter.record(snapshot(day: 5, hour: 9, used: 100), calendar: calendar)
        meter.record(snapshot(day: 5, hour: 17, used: 200), calendar: calendar)
        meter.record(snapshot(day: 6, hour: 9, used: 250), calendar: calendar)
        meter.record(snapshot(day: 6, hour: 10, used: 300), calendar: calendar)

        #expect(meter.snapshots.map(\.used) == [200, 250, 300])
        #expect(meter.latest?.used == 300)
    }

    @Test func keepsLastSnapshotOfEachPeriodOnADay() {
        let reset = date(day: 5, hour: 12)
        let nextReset = reset.addingTimeInterval(7 * 86400)

        var meter = MeterState(id: "weekly", title: "Weekly limit", unit: .percent, period: 7 * 86400)
        meter.record(snapshot(day: 5, hour: 9, used: 80, resetDate: reset), calendar: calendar)
        meter.record(snapshot(day: 5, hour: 11, used: 90, resetDate: reset), calendar: calendar)
        meter.record(snapshot(day: 5, hour: 17, used: 5, resetDate: nextReset), calendar: calendar)
        meter.record(snapshot(day: 6, hour: 9, used: 10, resetDate: nextReset), calendar: calendar)

        #expect(meter.snapshots.map(\.used) == [90, 5, 10])
    }

    @Test func dropsSnapshotsBeyondRetention() {
        var meter = MeterState(id: "monthly", title: "Monthly credits", unit: .credits)
        meter.record(snapshot(day: 1, hour: 9, used: 100), calendar: calendar)
        meter.record(snapshot(day: 6, hour: 9, used: 200), calendar: calendar, retentionDays: 3)

        #expect(meter.snapshots.map(\.used) == [200])
    }

    @Test func becomesStaleAfterAnHourWithoutSuccess() {
        let lastSuccess = Date(timeIntervalSince1970: 1_790_000_000)
        let provider = ProviderState(id: .copilot, status: .ok, lastSuccess: lastSuccess)

        #expect(!provider.isStale(at: lastSuccess.addingTimeInterval(60 * 60)))
        #expect(provider.isStale(at: lastSuccess.addingTimeInterval(60 * 60 + 1)))
        #expect(ProviderState(id: .copilot).isStale(at: lastSuccess))
    }

    @Test func appliesReadingsToMeters() {
        var provider = ProviderState(id: .claude, isEnabled: true)
        let reading = ProviderReading(plan: "max", meters: [
            MeterReading(id: "session", title: "5-hour limit", unit: .percent, period: 18000, forecasts: false, used: 20, total: 100, resetDate: resetDate),
            MeterReading(id: "weekly", title: "Weekly limit", unit: .percent, period: 604_800, forecasts: true, used: 40, total: 100, resetDate: resetDate),
            MeterReading(id: "weekly_scoped-opus", title: "Weekly Opus limit", unit: .percent, period: 604_800, forecasts: true, used: 10, total: 100, resetDate: resetDate),
        ])
        provider.apply(reading, at: date(day: 5, hour: 9), calendar: calendar)
        provider.apply(reading, at: date(day: 5, hour: 10), calendar: calendar)

        #expect(provider.status == .ok)
        #expect(provider.plan == "max")
        #expect(provider.meters.map(\.id) == ["session", "weekly", "weekly_scoped-opus"])
        #expect(provider.meters.map(\.snapshots.count) == [2, 2, 2])
        // The busiest forecast limit, even though the 5-hour limit is used less.
        #expect(provider.primaryMeter?.id == "weekly")
    }

    @Test func listsEveryProviderInFixedOrder() {
        var state = SharedState()
        state[.chatgpt].isEnabled = true

        #expect(state.allProviders.map(\.id) == [.copilot, .claude, .chatgpt])
        #expect(state.enabledProviders.map(\.id) == [.chatgpt])
    }

    @Test func roundTripsThroughDisk() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathComponent("state.json")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        var meter = MeterState(id: "monthly", title: "Monthly credits", unit: .credits)
        meter.record(snapshot(day: 6, hour: 9, used: 42), calendar: calendar)
        let state = SharedState(
            providers: [ProviderState(id: .copilot, isEnabled: true, status: .failed("Boom"), lastAttempt: Date(timeIntervalSince1970: 1_790_000_000), plan: "business", meters: [meter])],
            workingDays: .mondayToFriday
        )
        try SharedStore.save(state, to: url)

        #expect(SharedStore.load(from: url) == state)
    }
}
