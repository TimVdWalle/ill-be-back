import Foundation
import Testing
@testable import IllBeBackKit

struct PresentationTests {
    @Test func formatsUsage() {
        #expect(UsageFormat.percentage.format(12_600, total: 30_000) == "42%")
        #expect(UsageFormat.percentage.format(1, total: 0) == "–")
        // Percentage meters are never shown in credits.
        #expect(UsageFormat.credits.format(42, total: 100, unit: .percent) == "42%")
    }
}
