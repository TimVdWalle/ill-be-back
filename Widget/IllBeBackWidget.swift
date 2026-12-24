import Charts
import IllBeBackKit
import SwiftUI
import WidgetKit

@main
struct IllBeBackWidgetBundle: WidgetBundle {
    var body: some Widget {
        UsageWidget()
    }
}

struct UsageWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "UsageWidget", provider: Provider()) { entry in
            UsageWidgetView(entry: entry)
                .containerBackground(.fill.tertiary, for: .widget)
        }
        .configurationDisplayName("AI Usage")
        .description("Monitors the usage limits of GitHub Copilot, Claude and ChatGPT, and forecasts whether they will last until they reset.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

/// The most important meter of a provider, with its forecast.
struct ProviderSummary: Identifiable {
    let provider: ProviderState
    let meter: MeterState?
    let latest: UsageSnapshot?
    let forecast: Forecast?
    let isStale: Bool
    let date: Date

    var id: ProviderID { provider.id }

    var tint: Color { meter?.tint(forecast: forecast, now: date) ?? .secondary }

    /// The busiest short window (e.g. the 5-hour limit), unless it is the main meter.
    var session: MeterState? {
        provider.activeMeters
            .filter { !$0.forecasts && $0.id != meter?.id }
            .max { $0.fractionUsed < $1.fractionUsed }
    }
}

struct Entry: TimelineEntry {
    let date: Date
    let summaries: [ProviderSummary]

    init(date: Date, state: SharedState) {
        self.date = date
        let forecaster = state.forecaster
        summaries = state.enabledProviders.map { provider in
            let meter = provider.primaryMeter
            return ProviderSummary(
                provider: provider,
                meter: meter,
                latest: meter?.latest,
                forecast: meter.flatMap { $0.forecasts ? forecaster.forecast(snapshots: $0.snapshots, now: date) : nil },
                isStale: provider.isStale(at: date),
                date: date
            )
        }
    }
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> Entry {
        Entry(date: .now, state: .preview)
    }

    func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
        let state = SharedStore.load()
        let hasData = state.enabledProviders.contains { $0.primaryMeter != nil }
        completion(Entry(date: .now, state: context.isPreview && !hasData ? .preview : state))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
        let now = Date.now
        let state = SharedStore.load()
        let entry = Entry(date: now, state: state)
        // Also refresh when a short window resets, so it no longer shows as used.
        let nextReset = state.enabledProviders
            .flatMap(\.activeMeters)
            .filter { !$0.forecasts }
            .compactMap(\.latest?.resetDate)
            .filter { $0 > now }
            .min()
        let next = min(now.addingTimeInterval(15 * 60), nextReset ?? .distantFuture)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

struct UsageWidgetView: View {
    let entry: Entry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        VStack(alignment: .leading, spacing: family == .systemSmall ? 6 : 8) {
            header
            if entry.summaries.isEmpty {
                Spacer()
                Text("Enable a provider in the IllBeBack settings.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Spacer(minLength: 0)
                ForEach(entry.summaries) { summary in
                    switch family {
                    case .systemSmall: compactRow(summary)
                    case .systemLarge: largeRow(summary)
                    default: detailedRow(summary)
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var header: some View {
        HStack(spacing: 4) {
            Image(systemName: "gauge.with.dots.needle.67percent")
            Text("IllBeBack")
            Spacer()
            if entry.summaries.contains(where: { $0.provider.status != .ok || $0.isStale }) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(.yellow)
            }
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(.secondary)
    }

    /// Provider name, usage and a bar.
    private func compactRow(_ summary: ProviderSummary) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline) {
                Text(summary.provider.id.shortTitle)
                    .font(.caption.weight(.semibold))
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(usedText(summary))
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(summary.tint)
            }
            bar(summary)
        }
    }

    /// Usage, bar and outlook of a provider.
    private func detailedRow(_ summary: ProviderSummary) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline) {
                Text(summary.provider.id.shortTitle)
                    .font(.caption.weight(.semibold))
                if let meter = summary.meter {
                    Text(meter.title)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                Text(usedText(summary))
                    .font(.caption.weight(.bold))
                    .monospacedDigit()
            }
            bar(summary)
            outlook(summary)
            if let session = summary.session, family == .systemLarge || entry.summaries.count <= 2 {
                sessionLine(session)
            }
        }
    }

    /// E.g. "5h 42% · out ~15:40, resets 17:00".
    @ViewBuilder
    private func sessionLine(_ meter: MeterState) -> some View {
        if let latest = meter.latest {
            let title = meter.shortTitle
            HStack(spacing: 4) {
                if meter.hasReset(at: entry.date) {
                    Text("\(title) reset")
                        .foregroundStyle(.secondary)
                } else {
                    Text("\(title) \(meter.unit.amount(latest.used))")
                        .fontWeight(.semibold)
                        .foregroundStyle(meter.tint(forecast: nil, now: entry.date))
                    Text(sessionDetail(meter, latest: latest))
                        .foregroundStyle(.secondary)
                }
            }
            .font(.caption2)
            .monospacedDigit()
            .lineLimit(1)
        }
    }

    private func sessionDetail(_ meter: MeterState, latest: UsageSnapshot) -> String {
        if let pace = meter.sessionPace(now: entry.date), let depletionDate = pace.depletionDate {
            return "· out ~\(depletionDate.timeLabel), resets \(latest.resetDate.timeLabel)"
        }
        return "· resets \(latest.resetDate.timeLabel)"
    }

    /// Like the detailed row, with a chart of the last 14 days.
    private func largeRow(_ summary: ProviderSummary) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            detailedRow(summary)
            if let forecast = summary.forecast {
                Chart(forecast.history, id: \.day) { usage in
                    BarMark(x: .value("Day", usage.day.formatted(.dateTime.month().day())), y: .value("Usage", usage.credits))
                        .foregroundStyle(usage.isWorkingDay ? summary.tint.gradient : Color.gray.gradient)
                        .opacity(usage.isEstimated ? 0.4 : 1)
                        .cornerRadius(2)
                    RuleMark(y: .value("Average", forecast.dailyRate))
                        .foregroundStyle(.secondary)
                        .lineStyle(StrokeStyle(lineWidth: 1, dash: [3, 3]))
                }
                .chartXAxis(.hidden)
                .chartYAxis(.hidden)
                .frame(height: 36)
            }
        }
    }

    @ViewBuilder
    private func outlook(_ summary: ProviderSummary) -> some View {
        if summary.provider.status == .signedOut {
            Text("Not set up")
                .font(.caption2)
                .foregroundStyle(.secondary)
        } else if let meter = summary.meter, let latest = summary.latest {
            HStack(spacing: 4) {
                if let forecast = summary.forecast {
                    Label(forecast.outlook.title, systemImage: forecast.outlook.symbolName)
                        .foregroundStyle(summary.tint)
                        .fontWeight(.semibold)
                    Text(forecast.summary(resetDate: latest.resetDate, unit: meter.unit, isShortPeriod: meter.isShortPeriod))
                        .foregroundStyle(.secondary)
                } else if let pace = meter.sessionPace(now: entry.date), let outlook = pace.outlook, let paceSummary = pace.summary {
                    Label(outlook.title, systemImage: outlook.symbolName)
                        .foregroundStyle(summary.tint)
                        .fontWeight(.semibold)
                    Text(paceSummary)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Resets \(latest.resetDate.resetLabel(isShortPeriod: meter.isShortPeriod))")
                        .foregroundStyle(.secondary)
                }
            }
            .font(.caption2)
            .lineLimit(1)
        }
    }

    private func bar(_ summary: ProviderSummary) -> some View {
        UsageBar(
            used: summary.latest?.used ?? 0,
            projected: summary.forecast?.projectedUsage,
            total: summary.latest?.total ?? 0,
            tint: summary.tint
        )
        .frame(height: 5)
    }

    private func usedText(_ summary: ProviderSummary) -> String {
        guard let meter = summary.meter, let latest = summary.latest else {
            return summary.provider.status == .signedOut ? "Set up" : "–"
        }
        return UsageFormat.percentage.format(latest.used, total: latest.total, unit: meter.unit)
    }
}

extension SharedState {
    static var preview: SharedState {
        let calendar = Calendar.current
        let now = Date.now
        let monthlyReset = calendar.date(byAdding: .day, value: 20, to: now)!
        let weeklyReset = calendar.date(byAdding: .day, value: 3, to: now)!

        func meter(_ id: String, title: String, unit: MeterUnit, period: TimeInterval?, reset: Date, total: Double, perDay: Double) -> MeterState {
            let snapshots = (0..<5).reversed().map { daysAgo in
                UsageSnapshot(date: calendar.date(byAdding: .day, value: -daysAgo, to: now)!, used: perDay * Double(8 - daysAgo), total: total, resetDate: reset, period: period)
            }
            return MeterState(id: id, title: title, unit: unit, period: period, snapshots: snapshots)
        }

        return SharedState(providers: [
            ProviderState(id: .copilot, isEnabled: true, status: .ok, lastSuccess: now, meters: [
                meter("monthly", title: "Monthly credits", unit: .credits, period: nil, reset: monthlyReset, total: 30000, perDay: 1100),
            ]),
            ProviderState(id: .claude, isEnabled: true, status: .ok, lastSuccess: now, meters: [
                meter("weekly", title: "Weekly limit", unit: .percent, period: 7 * 86400, reset: weeklyReset, total: 100, perDay: 9),
            ]),
            ProviderState(id: .chatgpt, isEnabled: true, status: .ok, lastSuccess: now, meters: [
                meter("weekly", title: "Weekly limit", unit: .percent, period: 7 * 86400, reset: weeklyReset, total: 100, perDay: 4),
            ]),
        ])
    }
}
