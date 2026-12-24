import AppKit
import IllBeBackKit
import Observation
import ServiceManagement
import WidgetKit

/// A setup step running in the background, such as signing in.
enum SetupProgress: Equatable {
    case idle
    case installing
    case signingIn
    case signingOut
    case failed(String)

    var isRunning: Bool {
        switch self {
        case .installing, .signingIn, .signingOut: true
        case .idle, .failed: false
        }
    }
}

@MainActor
@Observable
final class UsageMonitor {
    static let refreshInterval: TimeInterval = 15 * 60

    private(set) var state = SharedStore.load()
    private(set) var refreshing: Set<ProviderID> = []
    /// Why providers that are not set up cannot be read; not persisted.
    private(set) var setupIssues: [ProviderID: SetupIssue] = [:]
    private(set) var chatGPTSetup = SetupProgress.idle
    private var chatGPTSetupTask: Task<Void, Never>?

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

    /// The forecast outlook, or the usage and pace of a short window.
    func outlook(of meter: MeterState, at now: Date) -> Outlook {
        forecast(for: meter)?.outlook ?? meter.usageOutlook(at: now)
    }

    /// How worrying a meter is, to pick the most urgent one: its outlook first, then its usage.
    func urgency(of meter: MeterState, at now: Date) -> Double {
        let outlook = outlook(of: meter, at: now)
        let rank: Double = outlook == .shortage ? 2 : outlook == .reachingQuota ? 1 : 0
        return rank + meter.currentFraction(at: now)
    }

    /// Usage expected at the reset: the forecast, or the pace of a short window.
    func projectedUsage(of meter: MeterState, at now: Date) -> Double? {
        forecast(for: meter)?.projectedUsage ?? meter.sessionPace(now: now)?.projectedUsage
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
            setupIssues[id] = nil
        } catch let error as NotSetUpError {
            state[id].status = .signedOut
            setupIssues[id] = error.issue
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

    // MARK: - ChatGPT setup

    /// Installs the Codex CLI, then refreshes ChatGPT.
    func installCodex() {
        runChatGPTSetup(.installing) {
            try await CodexClient.install()
        }
    }

    /// Opens the ChatGPT sign-in page in the browser and waits for it to complete.
    func signInToChatGPT() {
        runChatGPTSetup(.signingIn) {
            try await CodexClient.signIn()
        }
    }

    func signOutOfChatGPT() {
        runChatGPTSetup(.signingOut) {
            try await CodexClient.signOut()
        }
    }

    func cancelChatGPTSetup() {
        chatGPTSetupTask?.cancel()
    }

    private func runChatGPTSetup(_ progress: SetupProgress, _ operation: @escaping @Sendable () async throws -> Void) {
        guard chatGPTSetupTask == nil else { return }
        chatGPTSetup = progress
        chatGPTSetupTask = Task {
            do {
                try await operation()
                chatGPTSetup = .idle
            } catch is CancellationError {
                chatGPTSetup = .idle
            } catch {
                chatGPTSetup = Task.isCancelled ? .idle : .failed(error.localizedDescription)
            }
            chatGPTSetupTask = nil
            await refresh(.chatgpt)
        }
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
