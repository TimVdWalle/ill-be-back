import Foundation

/// The AI services IllBeBack can monitor.
public enum ProviderID: String, Codable, CaseIterable, Identifiable, Sendable {
    case copilot
    case claude
    case chatgpt

    public var id: Self { self }

    public var title: String {
        switch self {
        case .copilot: "GitHub Copilot"
        case .claude: "Claude"
        case .chatgpt: "ChatGPT"
        }
    }

    /// Short name used where space is tight, e.g. in the menu bar.
    public var shortTitle: String {
        switch self {
        case .copilot: "Copilot"
        case .claude: "Claude"
        case .chatgpt: "ChatGPT"
        }
    }

    /// Prefix shown next to the menu bar icon.
    public var menuBarPrefix: String {
        switch self {
        case .copilot: "GH"
        case .claude: "CL"
        case .chatgpt: "GPT"
        }
    }
}

/// How a meter counts usage.
public enum MeterUnit: String, Codable, Sendable {
    /// Absolute credits, e.g. Copilot AI credits; `total` is the quota.
    case credits
    /// Percentage of the limit; `total` is 100.
    case percent
}

/// A single reading of a meter, as returned by a provider.
public struct MeterReading: Equatable, Sendable {
    public var id: String
    public var title: String
    public var unit: MeterUnit
    /// Length of the quota period in seconds; `nil` for a calendar month.
    public var period: TimeInterval?
    /// Whether usage is forecast until the reset; off for short windows.
    public var forecasts: Bool
    public var used: Double
    public var total: Double
    public var resetDate: Date

    public init(id: String, title: String, unit: MeterUnit, period: TimeInterval?, forecasts: Bool, used: Double, total: Double, resetDate: Date) {
        self.id = id
        self.title = title
        self.unit = unit
        self.period = period
        self.forecasts = forecasts
        self.used = used
        self.total = total
        self.resetDate = resetDate
    }
}

/// Everything a provider returned on a single refresh.
public struct ProviderReading: Equatable, Sendable {
    public var plan: String?
    public var meters: [MeterReading]

    public init(plan: String?, meters: [MeterReading]) {
        self.plan = plan
        self.meters = meters
    }
}

/// A usage limit of a provider, e.g. Copilot's monthly credits or Claude's weekly limit.
public struct MeterState: Codable, Equatable, Identifiable, Sendable {
    public var id: String
    public var title: String
    public var unit: MeterUnit
    public var period: TimeInterval?
    public var forecasts: Bool
    public var snapshots: [UsageSnapshot]

    public init(id: String, title: String, unit: MeterUnit, period: TimeInterval? = nil, forecasts: Bool = true, snapshots: [UsageSnapshot] = []) {
        self.id = id
        self.title = title
        self.unit = unit
        self.period = period
        self.forecasts = forecasts
        self.snapshots = snapshots
    }

    public var latest: UsageSnapshot? {
        snapshots.max { $0.date < $1.date }
    }

    /// Fraction of the limit used according to the latest snapshot.
    public var fractionUsed: Double {
        guard let latest, latest.total > 0 else { return 0 }
        return latest.used / latest.total
    }

    /// Appends a snapshot, keeping only the last snapshot of each past day (per
    /// quota period) and dropping snapshots older than `retentionDays`.
    public mutating func record(_ snapshot: UsageSnapshot, calendar: Calendar = .current, retentionDays: Int = 400) {
        let today = calendar.startOfDay(for: snapshot.date)
        let cutoff = calendar.date(byAdding: .day, value: -retentionDays, to: today)!

        struct Key: Hashable {
            var day: Date
            var resetHour: Int
        }

        var lastPerDay: [Key: UsageSnapshot] = [:]
        var todaySnapshots: [UsageSnapshot] = []
        for existing in snapshots + [snapshot] {
            let day = calendar.startOfDay(for: existing.date)
            if day < cutoff { continue }
            if day >= today {
                todaySnapshots.append(existing)
                continue
            }
            // A day can span two periods when a short window resets during it.
            let key = Key(day: day, resetHour: Int((existing.resetDate.timeIntervalSince1970 / 3600).rounded()))
            if existing.date >= (lastPerDay[key]?.date ?? .distantPast) {
                lastPerDay[key] = existing
            }
        }

        snapshots = (Array(lastPerDay.values) + todaySnapshots).sorted { $0.date < $1.date }
    }
}

/// Status and usage of a single provider.
public struct ProviderState: Codable, Equatable, Identifiable, Sendable {
    public enum Status: Codable, Equatable, Sendable {
        case ok
        case signedOut
        case failed(String)
    }

    public var id: ProviderID
    public var isEnabled: Bool
    public var status: Status
    public var lastAttempt: Date?
    public var lastSuccess: Date?
    public var plan: String?
    public var meters: [MeterState]

    public init(id: ProviderID, isEnabled: Bool = false, status: Status = .signedOut, lastAttempt: Date? = nil, lastSuccess: Date? = nil, plan: String? = nil, meters: [MeterState] = []) {
        self.id = id
        self.isEnabled = isEnabled
        self.status = status
        self.lastAttempt = lastAttempt
        self.lastSuccess = lastSuccess
        self.plan = plan
        self.meters = meters
    }

    /// Whether the usage has not been fetched successfully within `interval`,
    /// e.g. because the app is not running or fetching keeps failing.
    public func isStale(at now: Date, interval: TimeInterval = 60 * 60) -> Bool {
        guard let lastSuccess else { return true }
        return now.timeIntervalSince(lastSuccess) > interval
    }

    /// Meters with at least one snapshot.
    public var activeMeters: [MeterState] {
        meters.filter { $0.latest != nil }
    }

    /// The meter that matters most: the forecast one with the highest usage,
    /// falling back to any meter.
    public var primaryMeter: MeterState? {
        let candidates = activeMeters.filter(\.forecasts)
        return (candidates.isEmpty ? activeMeters : candidates).max { $0.fractionUsed < $1.fractionUsed }
    }

    /// Records a successful refresh.
    public mutating func apply(_ reading: ProviderReading, at now: Date, calendar: Calendar = .current) {
        plan = reading.plan
        status = .ok
        lastSuccess = now

        for meterReading in reading.meters {
            let snapshot = UsageSnapshot(date: now, used: meterReading.used, total: meterReading.total, resetDate: meterReading.resetDate, period: meterReading.period)
            if let index = meters.firstIndex(where: { $0.id == meterReading.id }) {
                meters[index].title = meterReading.title
                meters[index].unit = meterReading.unit
                meters[index].period = meterReading.period
                meters[index].forecasts = meterReading.forecasts
                meters[index].record(snapshot, calendar: calendar)
            } else {
                var meter = MeterState(id: meterReading.id, title: meterReading.title, unit: meterReading.unit, period: meterReading.period, forecasts: meterReading.forecasts)
                meter.record(snapshot, calendar: calendar)
                meters.append(meter)
            }
        }
    }
}

/// State shared between the menu bar app (writer) and the widget (reader).
public struct SharedState: Codable, Equatable, Sendable {
    public var providers: [ProviderState]
    public var workingDays: WorkingDays

    public init(providers: [ProviderState] = [], workingDays: WorkingDays = .everyDay) {
        self.providers = providers
        self.workingDays = workingDays
    }

    /// The state of every provider, in a fixed order; missing ones are added disabled.
    public var allProviders: [ProviderState] {
        ProviderID.allCases.map { id in providers.first { $0.id == id } ?? ProviderState(id: id) }
    }

    public var enabledProviders: [ProviderState] {
        allProviders.filter(\.isEnabled)
    }

    public subscript(id: ProviderID) -> ProviderState {
        get { providers.first { $0.id == id } ?? ProviderState(id: id) }
        set {
            if let index = providers.firstIndex(where: { $0.id == id }) {
                providers[index] = newValue
            } else {
                providers.append(newValue)
            }
        }
    }

    public var forecaster: Forecaster {
        Forecaster(workingDays: workingDays)
    }
}

public enum SharedStore {
    /// `~/Library/Application Support/IllBeBack`, resolved outside of any
    /// sandbox container so the app and the sandboxed widget see the same file.
    public static var directory: URL {
        let home = getpwuid(getuid()).flatMap { String(validatingCString: $0.pointee.pw_dir) } ?? NSHomeDirectory()
        return URL(fileURLWithPath: home)
            .appendingPathComponent("Library/Application Support/IllBeBack", isDirectory: true)
    }

    public static var fileURL: URL {
        directory.appendingPathComponent("state.json")
    }

    public static func load(from url: URL = fileURL) -> SharedState {
        guard let data = try? Data(contentsOf: url) else { return SharedState() }
        return (try? decoder.decode(SharedState.self, from: data)) ?? SharedState()
    }

    public static func save(_ state: SharedState, to url: URL = fileURL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode(state).write(to: url, options: .atomic)
    }

    private static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }

    private static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
