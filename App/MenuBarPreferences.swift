import IllBeBackKit
import SwiftUI

/// `UserDefaults` keys of the usage shown next to the menu bar icon.
enum MenuBarPreferences {
    static let showsUsedKey = "menuBar.showsUsed"
    static let usedFormatKey = "menuBar.usedFormat"
    static let showsProjectedKey = "menuBar.showsProjected"
    static let projectedFormatKey = "menuBar.projectedFormat"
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

/// Menu bar icon, followed by the current and/or projected usage of the most
/// important meter of each provider when enabled in the settings, e.g.
/// "GH 42%→98%  CL 23%→61%".
struct MenuBarLabel: View {
    let monitor: UsageMonitor

    @AppStorage(MenuBarPreferences.showsUsedKey) private var showsUsed = true
    @AppStorage(MenuBarPreferences.usedFormatKey) private var usedFormat = UsageFormat.percentage
    @AppStorage(MenuBarPreferences.showsProjectedKey) private var showsProjected = false
    @AppStorage(MenuBarPreferences.projectedFormatKey) private var projectedFormat = UsageFormat.percentage
    @AppStorage(MenuBarPreferences.providersKey) private var providersValue: String?

    @Environment(\.displayScale) private var displayScale

    /// The menu bar lays out an icon and a title independently, which leaves
    /// the symbol smaller than and misaligned with the text. Rendering both
    /// into a single template image keeps them aligned on a shared baseline.
    var body: some View {
        if let text, let image = render(text) {
            Image(nsImage: image)
        } else {
            Image(systemName: Self.symbolName)
        }
    }

    private static let symbolName = "gauge.with.dots.needle.67percent"

    @MainActor
    private func render(_ text: String) -> NSImage? {
        let content = HStack(alignment: .firstTextBaseline, spacing: 4) {
            Image(systemName: Self.symbolName)
            Text(text).monospacedDigit()
        }
        .font(Font(NSFont.menuBarFont(ofSize: 0)))

        let renderer = ImageRenderer(content: content)
        renderer.scale = displayScale
        let image = renderer.nsImage
        image?.isTemplate = true
        return image
    }

    private var text: String? {
        guard showsUsed || showsProjected else { return nil }

        let shown = MenuBarPreferences.providers(from: providersValue)
        let providers = monitor.state.enabledProviders.filter { shown.contains($0.id) && $0.primaryMeter != nil }
        let parts = providers.compactMap { provider -> String? in
            guard let meter = provider.primaryMeter, let latest = meter.latest else { return nil }

            var values: [String] = []
            if showsUsed {
                values.append(usedFormat.format(latest.used, total: latest.total, unit: meter.unit))
            }
            if showsProjected, let forecast = monitor.forecast(for: meter) {
                values.append(projectedFormat.format(forecast.projectedUsage, total: latest.total, unit: meter.unit))
            }
            guard !values.isEmpty else { return nil }

            let usage = values.joined(separator: "→")
            return providers.count > 1 ? "\(provider.id.menuBarPrefix) \(usage)" : usage
        }
        return parts.isEmpty ? nil : parts.joined(separator: "  ")
    }
}
