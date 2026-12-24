import IllBeBackKit
import SwiftUI

/// The panel that opens from the menu bar: one bar per limit, with a warning
/// line only for limits that are expected to run out.
struct MenuPanel: View {
    let monitor: UsageMonitor
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            VStack(alignment: .leading, spacing: 12) {
                if monitor.state.enabledProviders.isEmpty {
                    Text("No providers enabled")
                        .foregroundStyle(.secondary)
                }
                ForEach(monitor.state.enabledProviders) { provider in
                    providerSection(provider, now: context.date)
                }
                Divider()
                footer
            }
            .padding(14)
            .frame(width: 320)
        }
    }

    // MARK: - Providers

    private func providerSection(_ provider: ProviderState, now: Date) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(provider.id.title).font(.headline)
                if let plan = provider.plan, !plan.isEmpty {
                    Text(plan.capitalized).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if provider.isStale(at: now), provider.status == .ok {
                    Image(systemName: "clock.badge.exclamationmark")
                        .foregroundStyle(.secondary)
                        .help("Not updated in the last hour")
                }
            }

            switch provider.status {
            case .signedOut:
                HStack {
                    Text("Not set up").foregroundStyle(.secondary)
                    Spacer()
                    Button("Set Up…") { setUp(provider.id) }
                        .controlSize(.small)
                }
                .font(.callout)
            case let .failed(message):
                Label(message, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .lineLimit(2)
                meters(of: provider, now: now)
            case .ok:
                meters(of: provider, now: now)
            }
        }
    }

    @ViewBuilder
    private func meters(of provider: ProviderState, now: Date) -> some View {
        // Short windows first: they are the ones that block you right now.
        let meters = provider.activeMeters.sorted { ($0.period ?? .infinity) < ($1.period ?? .infinity) }
        if meters.isEmpty {
            Text("No usage limits reported").font(.callout).foregroundStyle(.secondary)
        } else {
            Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 5) {
                ForEach(meters) { meter in
                    meterRow(meter, now: now)
                }
            }
            ForEach(meters.compactMap { warning(for: $0, now: now) }, id: \.text) { warning in
                Label(warning.text, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(warning.outlook.tint)
            }
        }
    }

    private func meterRow(_ meter: MeterState, now: Date) -> some View {
        let total = meter.latest?.total ?? 0
        let tint = monitor.outlook(of: meter, at: now).tint
        return GridRow {
            Text(meter.shortTitle)
                .font(.callout)
                .foregroundStyle(.secondary)
                .frame(minWidth: 40, alignment: .leading)
            UsageBar(used: meter.currentUsed(at: now), projected: monitor.projectedUsage(of: meter, at: now), total: total, tint: tint)
                .frame(height: 6)
            Text(UsageFormat.percentage.format(meter.currentUsed(at: now), total: total, unit: meter.unit))
                .font(.callout.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(tint)
                .frame(width: 40, alignment: .trailing)
            Text(meter.resetShortLabel(at: now) ?? "reset")
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: 52, alignment: .trailing)
        }
        .help(tooltip(for: meter, now: now))
    }

    private struct Warning {
        var text: String
        var outlook: Outlook
    }

    /// A short line for limits that are not on track, e.g. "5h runs out ~15:40".
    private func warning(for meter: MeterState, now: Date) -> Warning? {
        guard let latest = meter.latest else { return nil }
        if let forecast = monitor.forecast(for: meter), forecast.outlook != .creditsLeft {
            if let day = forecast.depletionDay {
                return Warning(text: "\(meter.shortTitle) runs out \(day.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))", outlook: forecast.outlook)
            }
            return Warning(text: "\(meter.shortTitle): ~\(UsageFormat.percentage.format(forecast.projectedUsage, total: latest.total)) used at reset", outlook: forecast.outlook)
        }
        if let pace = meter.sessionPace(now: now), let outlook = pace.outlook, outlook != .creditsLeft {
            if let depletion = pace.depletionDate {
                return Warning(text: "\(meter.shortTitle) runs out ~\(depletion.timeLabel), \(TimeInterval.durationLabel(pace.resetDate.timeIntervalSince(depletion))) before reset", outlook: outlook)
            }
            if let projected = pace.projectedUsage {
                return Warning(text: "\(meter.shortTitle): ~\(Int(projected.rounded()))% used at reset", outlook: outlook)
            }
        }
        return nil
    }

    /// Details on hover, e.g. "Monthly credits: 16,500 of 30,000 credits · resets Jan 1".
    private func tooltip(for meter: MeterState, now: Date) -> String {
        guard let latest = meter.latest else { return meter.title }
        if meter.hasReset(at: now) { return "\(meter.title): reset at \(latest.resetDate.timeLabel)" }
        var text = "\(meter.title): \(meter.unit.usage(used: latest.used, total: latest.total)) · resets \(latest.resetDate.resetLabel(isShortPeriod: meter.isShortPeriod))"
        if meter.isShortWindow { text += " (\(latest.resetDate.timeLabel))" }
        if let forecast = monitor.forecast(for: meter) {
            text += "\n\(meter.unit.amount(forecast.dailyRate)) per day · \(forecast.summary(resetDate: latest.resetDate, unit: meter.unit, isShortPeriod: meter.isShortPeriod))"
        } else if let summary = meter.sessionPace(now: now)?.summary {
            text += "\nAt this pace: \(summary)"
        }
        return text
    }

    // MARK: - Footer

    private var footer: some View {
        HStack(spacing: 2) {
            if let lastSuccess = monitor.state.enabledProviders.compactMap(\.lastSuccess).max() {
                Text("Updated \(lastSuccess, style: .relative) ago")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if monitor.isRefreshing {
                ProgressView().controlSize(.small).frame(width: 26)
            } else {
                iconButton("Refresh Now", systemImage: "arrow.clockwise", key: "r") {
                    Task { await monitor.refresh() }
                }
            }
            iconButton("Show History", systemImage: "chart.bar.xaxis", key: "y") {
                open(IllBeBackApp.historyWindowID)
            }
            iconButton("Settings", systemImage: "gearshape", key: ",") {
                open(IllBeBackApp.settingsWindowID)
            }
            iconButton("Quit IllBeBack", systemImage: "power", key: "q") {
                NSApp.terminate(nil)
            }
        }
    }

    private func iconButton(_ title: String, systemImage: String, key: KeyEquivalent, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage).frame(width: 22, height: 22)
        }
        .buttonStyle(.borderless)
        .keyboardShortcut(key)
        .help(title)
    }

    private func setUp(_ id: ProviderID) {
        open(id == .copilot ? IllBeBackApp.signInWindowID : IllBeBackApp.settingsWindowID)
    }

    private func open(_ windowID: String) {
        // Close the panel; it would otherwise stay on top of the new window.
        NSApp.keyWindow?.close()
        NSApp.activate()
        openWindow(id: windowID)
    }
}
