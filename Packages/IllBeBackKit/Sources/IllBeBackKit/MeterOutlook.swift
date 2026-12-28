import Foundation

/// A short line for a limit that is not on track, e.g. "5h runs out ~15:40, 1h 20m before reset".
public struct MeterWarning: Equatable, Sendable {
    public var text: String
    public var outlook: Outlook
}

/// How a meter is expected to end its period: the forecast of a long period,
/// or the usage and pace of a short window. Shared by the app and the widget.
public extension MeterState {
    /// The forecast until the reset; `nil` for short windows, which use their pace instead.
    func forecast(using forecaster: Forecaster, now: Date) -> Forecast? {
        forecasts ? forecaster.forecast(snapshots: snapshots, now: now) : nil
    }

    func outlook(using forecaster: Forecaster, now: Date) -> Outlook {
        forecast(using: forecaster, now: now)?.outlook ?? usageOutlook(at: now)
    }

    /// Usage expected at the reset.
    func projectedUsage(using forecaster: Forecaster, now: Date) -> Double? {
        forecast(using: forecaster, now: now)?.projectedUsage ?? sessionPace(now: now)?.projectedUsage
    }

    /// How worrying the meter is, to pick the most urgent one: its outlook first, then its usage.
    func urgency(using forecaster: Forecaster, now: Date) -> Double {
        Double(outlook(using: forecaster, now: now).severity) + currentFraction(at: now)
    }

    /// A warning when the meter is not on track; `nil` when it is.
    func warning(using forecaster: Forecaster, now: Date) -> MeterWarning? {
        guard let latest else { return nil }
        if let forecast = forecast(using: forecaster, now: now), forecast.outlook != .creditsLeft {
            if let day = forecast.depletionDay {
                return MeterWarning(text: "\(shortTitle) runs out \(day.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day()))", outlook: forecast.outlook)
            }
            return MeterWarning(text: "\(shortTitle): ~\(UsageFormat.percentage.format(forecast.projectedUsage, total: latest.total)) used at reset", outlook: forecast.outlook)
        }
        guard let pace = sessionPace(now: now), let outlook = pace.outlook, outlook != .creditsLeft else { return nil }
        if let depletion = pace.depletionDate {
            return MeterWarning(text: "\(shortTitle) runs out ~\(depletion.timeLabel), \(TimeInterval.durationLabel(pace.resetDate.timeIntervalSince(depletion))) before reset", outlook: outlook)
        }
        guard let projected = pace.projectedUsage else { return nil }
        return MeterWarning(text: "\(shortTitle): ~\(Int(projected.rounded()))% used at reset", outlook: outlook)
    }
}
