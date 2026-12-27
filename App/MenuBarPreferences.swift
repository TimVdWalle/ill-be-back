import IllBeBackKit
import SwiftUI

/// Which limit of each provider is shown next to the menu bar icon.
enum MenuBarMeter: String, CaseIterable, Identifiable {
    /// The 5-hour limit, or the main limit for providers without one (Copilot).
    case session
    /// The weekly or monthly limit.
    case main
    /// Whichever of the two looks worse.
    case urgent

    var id: Self { self }

    var title: String {
        switch self {
        case .session: "5-hour limit"
        case .main: "Weekly / monthly limit"
        case .urgent: "Most urgent limit"
        }
    }
}

/// `UserDefaults` keys of the usage shown next to the menu bar icon.
enum MenuBarPreferences {
    static let meterKey = "menuBar.meter"
    static let showsUsedKey = "menuBar.showsUsed"
    static let usedFormatKey = "menuBar.usedFormat"
    static let showsProjectedKey = "menuBar.showsProjected"
    static let projectedFormatKey = "menuBar.projectedFormat"
    static let showsResetKey = "menuBar.showsReset"
    /// Comma separated provider IDs shown in the menu bar; all when unset.
    static let providersKey = "menuBar.providers"

    static func providers(from value: String?) -> Set<ProviderID> {
        guard let value else { return Set(ProviderID.allCases) }
        return Set(value.split(separator: ",").compactMap { ProviderID(rawValue: String($0)) })
    }

    static func value(for providers: Set<ProviderID>) -> String {
        ProviderID.allCases.filter(providers.contains).map(\.rawValue).joined(separator: ",")
    }
}

/// Menu bar icon, followed by the usage of one limit of each provider when
/// enabled in the settings: the provider's logo, then e.g. "42% 2h10m".
struct MenuBarLabel: View {
    let monitor: UsageMonitor

    @AppStorage(MenuBarPreferences.meterKey) private var meterChoice = MenuBarMeter.session
    @AppStorage(MenuBarPreferences.showsUsedKey) private var showsUsed = true
    @AppStorage(MenuBarPreferences.usedFormatKey) private var usedFormat = UsageFormat.percentage
    @AppStorage(MenuBarPreferences.showsProjectedKey) private var showsProjected = false
    @AppStorage(MenuBarPreferences.projectedFormatKey) private var projectedFormat = UsageFormat.percentage
    @AppStorage(MenuBarPreferences.showsResetKey) private var showsReset = true
    @AppStorage(MenuBarPreferences.providersKey) private var providersValue: String?

    @Environment(\.displayScale) private var displayScale

    /// `MenuBarExtra` only draws a plain `Image` or `Text` label, so the
    /// countdowns are kept current with a timer rather than a `TimelineView`.
    @State private var now = Date.now

    var body: some View {
        Group {
            if let parts = parts(at: now), let image = render(parts) {
                Image(nsImage: image)
            } else {
                Image(systemName: Self.symbolName)
            }
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60 - Double(Calendar.current.component(.second, from: .now))))
                now = .now
            }
        }
    }

    private static let symbolName = "gauge.with.dots.needle.67percent"

    /// The usage of one provider, shown after its logo.
    private struct Part: Identifiable {
        var provider: ProviderID
        var text: String
        var id: ProviderID { provider }
    }

    /// Each provider's logo followed by its usage, e.g. "✳︎ 42% 2h10m  ◎ 8% 4h".
    /// The logos identify the app as well, so the gauge icon is left out.
    /// The menu bar lays out an icon and a title independently, which leaves
    /// the symbol smaller than and misaligned with the text, so both are
    /// rendered into a single template image on a shared baseline.
    @MainActor
    private func render(_ parts: [Part]) -> NSImage? {
        let font = NSFont.menuBarFont(ofSize: 0)
        let logoSize = (font.capHeight + 4).rounded()
        let content = HStack(spacing: 8) {
            ForEach(parts) { part in
                HStack(spacing: 3) {
                    Image(part.provider.logoName)
                        .resizable()
                        .renderingMode(.template)
                        .scaledToFit()
                        .frame(width: logoSize, height: logoSize)
                    Text(part.text).monospacedDigit()
                }
            }
        }
        .font(Font(font))

        let renderer = ImageRenderer(content: content)
        renderer.scale = displayScale
        let image = renderer.nsImage
        image?.isTemplate = true
        return image
    }

    private func meter(of provider: ProviderState, at now: Date) -> MeterState? {
        let main = provider.primaryMeter
        let session = provider.sessionMeter(at: now)
        switch meterChoice {
        case .main: return main
        case .session: return session ?? main
        case .urgent:
            guard let main, let session else { return main ?? session }
            return session.urgency(using: monitor.forecaster, now: now) > main.urgency(using: monitor.forecaster, now: now) ? session : main
        }
    }

    private func parts(at now: Date) -> [Part]? {
        guard showsUsed || showsProjected || showsReset else { return nil }

        let shown = MenuBarPreferences.providers(from: providersValue)
        let providers = monitor.state.enabledProviders.filter { shown.contains($0.id) && $0.primaryMeter != nil }
        let parts = providers.compactMap { provider -> Part? in
            guard let meter = meter(of: provider, at: now), let latest = meter.latest else { return nil }

            var values: [String] = []
            if showsUsed {
                values.append(usedFormat.format(meter.currentUsed(at: now), total: latest.total, unit: meter.unit))
            }
            if showsProjected, let projected = meter.projectedUsage(using: monitor.forecaster, now: now) {
                values.append(projectedFormat.format(projected, total: latest.total, unit: meter.unit))
            }
            var usage = values.joined(separator: "→")
            // The countdown only fits short windows; weekly and monthly resets are far away.
            if showsReset, meter.isShortWindow, let reset = meter.resetShortLabel(at: now) {
                usage += (usage.isEmpty ? "" : " ") + reset.replacingOccurrences(of: " ", with: "")
            }
            guard !usage.isEmpty else { return nil }

            return Part(provider: provider.id, text: usage)
        }
        return parts.isEmpty ? nil : parts
    }
}

extension MeterState {
    /// Windows shorter than a day, such as the 5-hour limits.
    var isShortWindow: Bool {
        (period ?? .infinity) < 24 * 3600
    }
}

extension ProviderID {
    /// Monochrome logo in the asset catalog, from Simple Icons (simpleicons.org).
    var logoName: String {
        switch self {
        case .copilot: "CopilotLogo"
        case .claude: "ClaudeLogo"
        case .chatgpt: "ChatGPTLogo"
        }
    }
}
