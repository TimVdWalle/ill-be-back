import Foundation

/// How fast a short rolling window (such as a 5-hour limit) is being used up,
/// extrapolated from the usage since the window started.
public struct SessionPace: Equatable, Sendable {
    public var used: Double
    public var total: Double
    public var resetDate: Date
    /// Usage expected at the reset at the current pace; `nil` early in the
    /// window, when the pace is not meaningful yet.
    public var projectedUsage: Double?
    /// When the limit is expected to be reached at the current pace, if before the reset.
    public var depletionDate: Date?

    /// Minimum time into the window before the pace is extrapolated.
    public static let minimumElapsed: TimeInterval = 10 * 60

    public var outlook: Outlook? {
        guard let projectedUsage else { return nil }
        if depletionDate != nil || projectedUsage > total { return .shortage }
        if projectedUsage >= total * 0.9 { return .reachingQuota }
        return .creditsLeft
    }
}

extension Outlook: Comparable {
    private var severity: Int {
        switch self {
        case .creditsLeft: 0
        case .reachingQuota: 1
        case .shortage: 2
        }
    }

    public static func < (lhs: Outlook, rhs: Outlook) -> Bool {
        lhs.severity < rhs.severity
    }
}

public extension MeterState {
    /// The pace of a short window that has not reset yet; `nil` for long
    /// periods, which are forecast instead, or when the window has ended.
    func sessionPace(now: Date) -> SessionPace? {
        guard !forecasts, let period, let latest, latest.resetDate > now, latest.total > 0 else { return nil }

        let start = latest.resetDate.addingTimeInterval(-period)
        let elapsed = min(period, max(0, latest.date.timeIntervalSince(start)))
        var pace = SessionPace(used: latest.used, total: latest.total, resetDate: latest.resetDate)

        guard elapsed >= SessionPace.minimumElapsed, latest.used > 0 else {
            if latest.used >= latest.total { pace.depletionDate = latest.date }
            return pace
        }

        let rate = latest.used / elapsed
        let remaining = max(0, latest.resetDate.timeIntervalSince(latest.date))
        let projected = latest.used + rate * remaining
        pace.projectedUsage = projected
        if projected > latest.total {
            pace.depletionDate = latest.date.addingTimeInterval(max(0, latest.total - latest.used) / rate)
        }
        return pace
    }

    /// Outlook of a meter without a forecast: the worse of its current usage
    /// (reaching the limit from 70%, short from 90%) and its pace.
    func usageOutlook(at now: Date) -> Outlook {
        let usage: Outlook = switch currentFraction(at: now) {
        case ..<0.7: .creditsLeft
        case ..<0.9: .reachingQuota
        default: .shortage
        }
        return max(usage, sessionPace(now: now)?.outlook ?? .creditsLeft)
    }

    /// Whether this is a short window whose reset has passed since the last
    /// reading, so its usage is back to zero.
    func hasReset(at now: Date) -> Bool {
        guard !forecasts, let latest else { return false }
        return latest.resetDate <= now
    }
}
