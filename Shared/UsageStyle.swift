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
    /// The outlook colour, or a colour based on the current usage for meters without a forecast.
    func tint(forecast: Forecast?) -> Color {
        if let forecast { return forecast.outlook.tint }
        switch fractionUsed {
        case ..<0.7: return .green
        case ..<0.9: return .orange
        default: return .red
        }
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
