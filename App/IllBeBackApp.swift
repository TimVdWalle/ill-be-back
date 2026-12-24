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
            MenuPanel(monitor: monitor)
        } label: {
            MenuBarLabel(monitor: monitor)
                .task { monitor.start() }
        }
        .menuBarExtraStyle(.window)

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
