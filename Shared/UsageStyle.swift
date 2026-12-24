import IllBeBackKit
import SwiftUI

extension Outlook {
    var tint: Color {
        switch self {
        case .creditsLeft: .green
        case .reachingQuota: .orange
        case .shortage: .red
        }
    }
}

extension MeterState {
    /// The outlook colour or, for meters without a forecast, the worse of the
    /// current usage and the pace of the window.
    func tint(forecast: Forecast?, now: Date = .now) -> Color {
        (forecast?.outlook ?? usageOutlook(at: now)).tint
    }
}

/// Horizontal bar showing used credits, with a lighter extension up to the projected usage.
struct UsageBar: View {
    let used: Double
    let projected: Double?
    let total: Double
    let tint: Color

    var body: some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            ZStack(alignment: .leading) {
                Capsule().fill(.quaternary)
                if let projected {
                    Capsule().fill(tint.opacity(0.35))
                        .frame(width: width * fraction(projected))
                }
                Capsule().fill(tint)
                    .frame(width: width * fraction(used))
            }
        }
    }

    private func fraction(_ value: Double) -> Double {
        guard total > 0 else { return 0 }
        return min(1, max(0, value / total))
    }
}
