import IllBeBackKit
import SwiftUI

@main
struct IllBeBackApp: App {
    static let signInWindowID = "sign-in"
    static let settingsWindowID = "settings"
    static let historyWindowID = "history"

    @State private var monitor = UsageMonitor()

    var body: some Scene {
        MenuBarExtra {
            MenuContent(monitor: monitor)
        } label: {
            MenuBarLabel(monitor: monitor)
                .task { monitor.start() }
        }

        Window("Sign in to GitHub", id: Self.signInWindowID) {
            SignInView(monitor: monitor)
        }
        .windowResizability(.contentSize)

        Window("IllBeBack Settings", id: Self.settingsWindowID) {
            SettingsView(monitor: monitor)
        }
        .windowResizability(.contentSize)

        Window("Usage History", id: Self.historyWindowID) {
            HistoryView(monitor: monitor)
        }
    }
}

private struct MenuContent: View {
    let monitor: UsageMonitor
    @Environment(\.openWindow) private var openWindow
    @State private var menuOpenedAt = Date.now

    private static let relativeFormatter: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.dateTimeStyle = .named
        return formatter
    }()

    var body: some View {
        Group {
            if monitor.state.enabledProviders.isEmpty {
                Text("No providers enabled")
            }

            ForEach(monitor.state.enabledProviders) { provider in
                Section(header(for: provider)) {
                    switch provider.status {
                    case .signedOut:
                        Text("Not set up: \(provider.id.setupHint)")
                    case let .failed(message):
                        Text("⚠︎ \(message)")
                        meters(of: provider)
                    case .ok:
                        meters(of: provider)
                    }
                }
            }

            if let lastSuccess = monitor.state.enabledProviders.compactMap(\.lastSuccess).max() {
                Divider()
                Text("Updated \(Self.relativeFormatter.localizedString(for: lastSuccess, relativeTo: menuOpenedAt))")
                    .onReceive(NotificationCenter.default.publisher(for: NSMenu.didBeginTrackingNotification)) { _ in
                        menuOpenedAt = .now
                    }
            }
        }

        Divider()

        Button(monitor.isRefreshing ? "Refreshing…" : "Refresh Now") {
            Task { await monitor.refresh() }
        }
        .keyboardShortcut("r")
        .disabled(monitor.isRefreshing)

        if monitor.isEnabled(.copilot), monitor.state[.copilot].status == .signedOut {
            Button("Sign In to GitHub…") {
                open(IllBeBackApp.signInWindowID)
            }
        }

        Button("Show History…") {
            open(IllBeBackApp.historyWindowID)
        }
        .keyboardShortcut("y")

        Button("Settings…") {
            open(IllBeBackApp.settingsWindowID)
        }
        .keyboardShortcut(",")

        Divider()

        Button("Quit IllBeBack") {
            NSApp.terminate(nil)
        }
        .keyboardShortcut("q")
    }

    private func header(for provider: ProviderState) -> String {
        guard let plan = provider.plan, !plan.isEmpty else { return provider.id.title }
        return "\(provider.id.title) · \(plan.capitalized)"
    }

    private func open(_ windowID: String) {
        NSApp.activate()
        openWindow(id: windowID)
    }

    @ViewBuilder
    private func meters(of provider: ProviderState) -> some View {
        if provider.activeMeters.isEmpty {
            Text("No usage limits reported")
        }
        ForEach(provider.activeMeters) { meter in
            if let latest = meter.latest {
                Text("\(meter.title): \(meter.unit.usage(used: latest.used, total: latest.total)) · resets \(latest.resetDate.resetLabel(isShortPeriod: meter.isShortPeriod))")
                if let forecast = monitor.forecast(for: meter) {
                    Text("    \(forecast.outlook.title): \(forecast.summary(resetDate: latest.resetDate, unit: meter.unit, isShortPeriod: meter.isShortPeriod)) · \(meter.unit.amount(forecast.dailyRate)) per day")
                }
            }
        }
    }
}
