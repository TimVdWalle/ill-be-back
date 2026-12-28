import Foundation

extension Calendar {
    /// A fixed calendar, so tests do not depend on the machine's time zone.
    static let brussels: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Brussels")!
        return calendar
    }()
}

/// 2026-12-24T13:46:40Z.
let christmasEve = Date(timeIntervalSince1970: 1_798_120_000)

/// The contents of a file in `Fixtures/`.
func fixture(_ name: String) throws -> Data {
    guard let url = Bundle.module.url(forResource: name, withExtension: nil, subdirectory: "Fixtures") else {
        throw CocoaError(.fileNoSuchFile)
    }
    return try Data(contentsOf: url)
}
