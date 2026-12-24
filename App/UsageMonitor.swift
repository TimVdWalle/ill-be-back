import AppKit
import IllBeBackKit
import Observation
import ServiceManagement
import WidgetKit

@MainActor
@Observable
final class UsageMonitor {
    static let refreshInterval: TimeInterval = 15 * 60

    private(set) var state = SharedStore.load()
    private(set) var refreshing: Set<ProviderID> = []

    private var refreshLoop: Task<Void, Never>?
    private var wakeObserver: NSObjectProtocol?

    init() {
        // Enable every provider on first launch; unused ones can be turned off in the settings.
        if state.providers.isEmpty {
            for id in ProviderID.allCases {
                state[id].isEnabled = true
            }
        }
    }

    var isRefreshing: Bool { !refreshing.isEmpty }

    var forecaster: Forecaster { state.forecaster }

    func forecast(for meter: MeterState) -> Forecast? {
        guard meter.forecasts else { return nil }
        return forecaster.forecast(snapshots: meter.snapshots, now: .now)
    }

    func dailyUsage(for meter: MeterState) -> [DailyUsage] {
        forecaster.dailyUsage(snapshots: meter.snapshots, now: .now)
    }

    var workingDays: WorkingDays {
        get { state.workingDays }
        set {
            state.workingDays = newValue
            persist()
        }
    }

    func isEnabled(_ id: ProviderID) -> Bool {
        state[id].isEnabled
    }

    func setEnabled(_ id: ProviderID, _ enabled: Bool) {
        state[id].isEnabled = enabled
        persist()
        if enabled {
            Task { await refresh(id) }
        }
    }

    private(set) var launchesAtLogin = SMAppService.mainApp.status == .enabled

    func setLaunchesAtLogin(_ enabled: Bool) {
        try? enabled ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
        launchesAtLogin = SMAppService.mainApp.status == .enabled
    }

    func start() {
        guard refreshLoop == nil else { return }

        refreshLoop = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refreshIfDue()
                guard let delay = self?.nextRefresh.timeIntervalSinceNow else { return }
                try? await Task.sleep(for: .seconds(max(delay, 1)))
            }
        }
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { await self?.refreshIfDue() }
        }
    }

    private func nextRefresh(for id: ProviderID) -> Date {
        (state[id].lastAttempt ?? .distantPast).addingTimeInterval(Self.refreshInterval)
    }

    private var nextRefresh: Date {
        state.enabledProviders.map { nextRefresh(for: $0.id) }.min() ?? .now.addingTimeInterval(Self.refreshInterval)
    }

    /// Refreshes every enabled provider whose last attempt was more than `refreshInterval` ago.
    func refreshIfDue() async {
        let due = state.enabledProviders.map(\.id).filter { Date.now >= nextRefresh(for: $0) }
        await refresh(due)
    }

    /// Refreshes every enabled provider.
    func refresh() async {
        await refresh(state.enabledProviders.map(\.id))
    }

    private func refresh(_ ids: [ProviderID]) async {
        await withTaskGroup(of: Void.self) { group in
            for id in ids {
                group.addTask { await self.refresh(id) }
            }
        }
    }

    func refresh(_ id: ProviderID) async {
        guard !refreshing.contains(id) else { return }
        refreshing.insert(id)
        defer { refreshing.remove(id) }

        let now = Date.now
        state[id].lastAttempt = now

        do {
            let reading = try await id.client.fetch(now: now)
            state[id].apply(reading, at: now)
        } catch is NotSetUpError {
            state[id].status = .signedOut
        } catch {
            state[id].status = .failed(error.localizedDescription)
        }

        persist()
    }

    func signOutOfGitHub() async {
        await GitHubSession.signOut()
        state[.copilot].status = .signedOut
        persist()
    }

    private func persist() {
        do {
            try SharedStore.save(state)
        } catch {
            for id in ProviderID.allCases where state[id].isEnabled {
                state[id].status = .failed("Could not save state: \(error.localizedDescription)")
            }
        }
        WidgetCenter.shared.reloadAllTimelines()
    }
}
