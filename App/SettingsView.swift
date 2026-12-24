import IllBeBackKit
import SwiftUI

struct SettingsView: View {
    let monitor: UsageMonitor
    @Environment(\.openWindow) private var openWindow

    @AppStorage(MenuBarPreferences.meterKey) private var menuBarMeter = MenuBarMeter.session
    @AppStorage(MenuBarPreferences.showsResetKey) private var showsReset = true
    @AppStorage(MenuBarPreferences.showsUsedKey) private var showsUsed = true
    @AppStorage(MenuBarPreferences.usedFormatKey) private var usedFormat = UsageFormat.percentage
    @AppStorage(MenuBarPreferences.showsProjectedKey) private var showsProjected = false
    @AppStorage(MenuBarPreferences.projectedFormatKey) private var projectedFormat = UsageFormat.percentage
    @AppStorage(MenuBarPreferences.providersKey) private var menuBarProvidersValue: String?

    private let calendar = Calendar.current

    var body: some View {
        Form {
            Section("Providers") {
                ForEach(ProviderID.allCases) { id in
                    providerRow(id)
                }
            }

            Section {
                HStack(spacing: 4) {
                    ForEach(weekdays, id: \.self) { weekday in
                        Toggle(calendar.shortWeekdaySymbols[weekday - 1], isOn: workingDayBinding(weekday))
                            .toggleStyle(.button)
                    }
                }
                HStack {
                    Button("Every Day") { monitor.workingDays = .everyDay }
                    Button("Monday to Friday") { monitor.workingDays = .mondayToFriday }
                }
                .controlSize(.small)
            } header: {
                Text("Working Days")
            } footer: {
                Text("Only working days count towards the daily rate and the projected usage. Usage on other days is still recorded.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("General") {
                Toggle("Launch at login", isOn: Binding(get: { monitor.launchesAtLogin }, set: { monitor.setLaunchesAtLogin($0) }))
            }

            Section {
                Picker("Show", selection: $menuBarMeter) {
                    ForEach(MenuBarMeter.allCases) { Text($0.title).tag($0) }
                }
                usageRow("Show current usage", isOn: $showsUsed, format: $usedFormat)
                usageRow("Show projected usage", isOn: $showsProjected, format: $projectedFormat)
                Toggle("Show time until the 5-hour limit resets", isOn: $showsReset)
                ForEach(ProviderID.allCases) { id in
                    Toggle("Show \(id.title)", isOn: menuBarBinding(id))
                        .disabled(!monitor.isEnabled(id))
                }
            } header: {
                Text("Menu Bar")
            } footer: {
                Text("Copilot has no 5-hour limit and always shows its monthly credits, as a percentage or in credits. Claude and ChatGPT only report percentages. \"Most urgent\" shows whichever limit is closest to running out.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .frame(width: 480)
        .fixedSize()
        .task {
            // The reason ChatGPT is not set up is not persisted; find it out.
            let chatGPT = monitor.state[.chatgpt]
            if chatGPT.isEnabled, chatGPT.status == .signedOut, monitor.setupIssues[.chatgpt] == nil {
                await monitor.refresh(.chatgpt)
            }
        }
    }

    @ViewBuilder
    private func providerRow(_ id: ProviderID) -> some View {
        let provider = monitor.state[id]
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Toggle(id.title, isOn: Binding(get: { provider.isEnabled }, set: { monitor.setEnabled(id, $0) }))
                Spacer()
                if provider.isEnabled {
                    actions(for: id, provider: provider)
                }
            }
            if provider.isEnabled {
                Text(statusText(for: provider))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private func actions(for id: ProviderID, provider: ProviderState) -> some View {
        if id == .copilot {
            if provider.status == .signedOut {
                Button("Sign In…") { openWindow(id: IllBeBackApp.signInWindowID) }
            } else {
                Button("Sign Out") { Task { await monitor.signOutOfGitHub() } }
            }
        }
        if id == .chatgpt {
            chatGPTActions(provider: provider)
        }
        Button("Refresh") { Task { await monitor.refresh(id) } }
            .disabled(monitor.refreshing.contains(id) || (id == .chatgpt && monitor.chatGPTSetup.isRunning))
    }

    @ViewBuilder
    private func chatGPTActions(provider: ProviderState) -> some View {
        if monitor.chatGPTSetup.isRunning {
            ProgressView().controlSize(.small)
            Button("Cancel") { monitor.cancelChatGPTSetup() }
        } else if provider.status == .signedOut {
            if monitor.setupIssues[.chatgpt] == .missingTool {
                Button("Install Codex…") { monitor.installCodex() }
            } else if monitor.setupIssues[.chatgpt] == .signedOut {
                Button("Sign In…") { monitor.signInToChatGPT() }
            }
        } else if provider.status == .ok {
            Button("Sign Out") { monitor.signOutOfChatGPT() }
        }
    }

    private func statusText(for provider: ProviderState) -> String {
        let source = switch provider.id {
        case .copilot: "Reads your AI credits from GitHub using the session of the sign-in window."
        case .claude: "Reads your plan limits through Claude Code (`claude -p /usage`), which uses no tokens."
        case .chatgpt: "Reads your Codex limits through the Codex CLI (`codex app-server`)."
        }

        if provider.id == .chatgpt, let text = chatGPTSetupText(provider) {
            return text
        }

        switch provider.status {
        case .signedOut:
            return "Not set up. \(provider.id.setupHint)"
        case let .failed(message):
            return "⚠︎ \(message)\n\(source)"
        case .ok:
            let plan = provider.plan.map { "Signed in (\($0.capitalized) plan). " } ?? "Signed in. "
            return plan + source
        }
    }

    private func chatGPTSetupText(_ provider: ProviderState) -> String? {
        switch monitor.chatGPTSetup {
        case .installing:
            return "Installing the Codex CLI with Homebrew (or npm). This can take a few minutes…"
        case .signingIn:
            return "Finish signing in with ChatGPT in your browser…"
        case .signingOut:
            return "Signing out…"
        case let .failed(message):
            return "⚠︎ \(message)"
        case .idle:
            guard provider.status == .signedOut else { return nil }
            switch monitor.setupIssues[.chatgpt] {
            case .missingTool:
                return "The Codex CLI is not installed. IllBeBack reads your Codex limits through it. Install it with Homebrew (`brew install codex`), or npm if Homebrew is missing."
            case .signedOut:
                return "Codex is not signed in with ChatGPT. Sign in to read your Codex limits."
            case nil:
                return "Checking the Codex CLI…"
            }
        }
    }

    /// Weekdays in the order of the user's calendar, e.g. Monday first.
    private var weekdays: [Int] {
        (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 }
    }

    private func workingDayBinding(_ weekday: Int) -> Binding<Bool> {
        Binding {
            monitor.workingDays.weekdays.contains(weekday)
        } set: { isOn in
            var weekdays = monitor.workingDays.weekdays
            if isOn { weekdays.insert(weekday) } else { weekdays.remove(weekday) }
            monitor.workingDays = WorkingDays(weekdays.isEmpty ? Set(1...7) : weekdays)
        }
    }

    private func menuBarBinding(_ id: ProviderID) -> Binding<Bool> {
        Binding {
            MenuBarPreferences.providers(from: menuBarProvidersValue).contains(id)
        } set: { isOn in
            var providers = MenuBarPreferences.providers(from: menuBarProvidersValue)
            if isOn { providers.insert(id) } else { providers.remove(id) }
            menuBarProvidersValue = MenuBarPreferences.value(for: providers)
        }
    }

    /// Only Copilot counts in credits; Claude and ChatGPT report percentages,
    /// so the format is only offered when Copilot is in the menu bar.
    private var showsCopilotInMenuBar: Bool {
        monitor.isEnabled(.copilot) && MenuBarPreferences.providers(from: menuBarProvidersValue).contains(.copilot)
    }

    private func usageRow(_ title: String, isOn: Binding<Bool>, format: Binding<UsageFormat>) -> some View {
        HStack {
            Toggle(title, isOn: isOn)
            Spacer()
            if showsCopilotInMenuBar {
                Picker("Copilot as", selection: format) {
                    ForEach(UsageFormat.allCases) { Text($0.title).tag($0) }
                }
                .fixedSize()
                .disabled(!isOn.wrappedValue)
                .help("Claude and ChatGPT only report percentages.")
            }
        }
    }
}
