import Foundation

public extension Outlook {
    var title: String {
        switch self {
        case .creditsLeft: "On track"
        case .reachingQuota: "Reaching limit"
        case .shortage: "Shortage"
        }
    }

    var symbolName: String {
        switch self {
        case .creditsLeft: "arrow.down.right.circle.fill"
        case .reachingQuota: "arrow.right.circle.fill"
        case .shortage: "arrow.up.right.circle.fill"
        }
    }
}

public extension Forecast {
    /// Short explanation of the outlook, e.g. "Runs out Wed, Oct 21" or "4,200 left at reset Nov 1".
    func summary(resetDate: Date, unit: MeterUnit = .credits, withTime: Bool = false) -> String {
        if let depletionDay {
            return "Runs out \(depletionDay.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))"
        }
        return "\(unit.amount(projectedBalance)) left at reset \(resetDate.resetLabel(withTime: withTime))"
    }
}

public extension Date {
    /// "Nov 1" for monthly resets, or "Mon 17:00" for weekly and shorter windows.
    func resetLabel(withTime: Bool) -> String {
        withTime
            ? formatted(.dateTime.weekday(.abbreviated).hour().minute())
            : formatted(.dateTime.month(.abbreviated).day())
    }
}

public extension Date {
    /// "17:00".
    var timeLabel: String {
        formatted(.dateTime.hour().minute())
    }

    /// Time from `now` until this date, e.g. "2h 10m" or "45m".
    func durationLabel(from now: Date) -> String {
        TimeInterval.durationLabel(timeIntervalSince(now))
    }
}

public extension TimeInterval {
    /// E.g. "2h 10m" or "45m"; never negative.
    static func durationLabel(_ interval: TimeInterval) -> String {
        let minutes = Int((max(0, interval) / 60).rounded(.up))
        let (hours, rest) = minutes.quotientAndRemainder(dividingBy: 60)
        if hours == 0 { return "\(rest)m" }
        return rest == 0 ? "\(hours)h" : "\(hours)h \(rest)m"
    }
}

public extension SessionPace {
    /// E.g. "Runs out ~15:40, 1h 20m before reset" or "~75% at reset".
    var summary: String? {
        if let depletionDate {
            let early = resetDate.timeIntervalSince(depletionDate)
            return "Runs out ~\(depletionDate.timeLabel), \(TimeInterval.durationLabel(early)) before reset"
        }
        guard let projectedUsage else { return nil }
        return "~\(Int(min(projectedUsage, total).rounded()))% at reset"
    }
}

public extension MeterUnit {
    /// "12,600" credits or "42%".
    func amount(_ value: Double) -> String {
        switch self {
        case .credits: value.credits
        case .percent: "\(Int(value.rounded()))%"
        }
    }

    /// "12,600 of 30,000 credits" or "42% used".
    func usage(used: Double, total: Double) -> String {
        switch self {
        case .credits: "\(used.credits) of \(total.credits) credits"
        case .percent: "\(amount(used)) used"
        }
    }
}

public extension MeterState {
    /// Whether the period has a fixed length, such as a week, rather than a calendar month;
    /// its reset is shown with a time.
    var hasFixedPeriod: Bool { period != nil }

    /// Compact name, e.g. "5h", "Week", "Opus week" or "Month".
    var shortTitle: String {
        guard let period else { return "Month" }
        let hours = Int((period / 3600).rounded())
        let base = switch hours {
        case _ where period < 3600: "\(Int(period / 60))m"
        case 168: "Week"
        case ..<24: "\(hours)h"
        default: "\(hours / 24)d"
        }
        // Scoped limits, e.g. "Weekly Opus limit", keep their model name.
        let name = title
            .replacingOccurrences(of: "Weekly ", with: "")
            .replacingOccurrences(of: " limit", with: "")
        guard !["weekly", "session"].contains(id), !name.isEmpty, name != title, !name.contains("-") else { return base }
        return "\(name) \(base.lowercased())"
    }

    /// Usage now: zero for a short window that has reset since the last reading.
    func currentUsed(at now: Date) -> Double {
        hasReset(at: now) ? 0 : latest?.used ?? 0
    }

    func currentFraction(at now: Date) -> Double {
        guard let latest, latest.total > 0 else { return 0 }
        return currentUsed(at: now) / latest.total
    }

    /// When the meter resets, compactly: "2h 10m" for short windows, "Mon" for
    /// weekly limits and "Jan 1" for monthly ones; `nil` once a short window has reset.
    func resetShortLabel(at now: Date) -> String? {
        guard let latest else { return nil }
        if hasReset(at: now) { return nil }
        guard let period else { return latest.resetDate.formatted(.dateTime.month(.abbreviated).day()) }
        if period < 24 * 3600 { return latest.resetDate.durationLabel(from: now) }
        return latest.resetDate.formatted(.dateTime.weekday(.abbreviated))
    }
}

public extension ProviderState {
    /// The busiest short window, e.g. the 5-hour limit.
    func sessionMeter(at now: Date) -> MeterState? {
        activeMeters.filter { !$0.forecasts }.max { $0.currentFraction(at: now) < $1.currentFraction(at: now) }
    }
}

/// How usage is shown next to the menu bar icon.
public enum UsageFormat: String, CaseIterable, Identifiable, Sendable {
    case percentage
    case credits

    public var id: Self { self }

    public var title: String {
        switch self {
        case .percentage: "Percentage"
        case .credits: "Credits"
        }
    }

    /// Formats `value` as e.g. "42%" of `total`, or "12,600" credits. Meters
    /// counting in percent are always shown as a percentage.
    public func format(_ value: Double, total: Double, unit: MeterUnit = .credits) -> String {
        switch unit == .percent ? .percentage : self {
        case .percentage:
            guard total > 0 else { return "–" }
            return "\(Int((value / total * 100).rounded()))%"
        case .credits:
            return value.credits
        }
    }
}

public extension Double {
    var credits: String {
        Int(rounded()).formatted()
    }
}
