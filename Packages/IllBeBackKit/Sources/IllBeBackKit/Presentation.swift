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
    /// Short explanation of the outlook, e.g. "Runs out Oct 21" or "4,200 left on Nov 1".
    func summary(resetDate: Date, unit: MeterUnit = .credits, isShortPeriod: Bool = false) -> String {
        if let depletionDay {
            return "Runs out \(depletionDay.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))"
        }
        return "\(unit.amount(projectedBalance)) left at reset \(resetDate.resetLabel(isShortPeriod: isShortPeriod))"
    }
}

public extension Date {
    /// "Nov 1" for monthly resets, or "Mon 17:00" for weekly and shorter windows.
    func resetLabel(isShortPeriod: Bool) -> String {
        isShortPeriod
            ? formatted(.dateTime.weekday(.abbreviated).hour().minute())
            : formatted(.dateTime.month(.abbreviated).day())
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
    var isShortPeriod: Bool { period != nil }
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
