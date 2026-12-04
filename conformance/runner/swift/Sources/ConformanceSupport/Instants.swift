import Foundation

/// An RFC 3339 date-time as an exact instant: whole seconds since 1970 plus the
/// fraction's digits as nanoseconds, so `.0001Z` and `.0009Z` stay distinct.
/// Fractions past nine digits are refused rather than rounded.
public struct RFC3339Instant: Equatable, Sendable {
    public let seconds: Int
    public let nanoseconds: Int

    /// Parses `full-date "T" HH:MM:SS [.frac] (Z | ±HH:MM)`, `T`/`Z` in either
    /// case; nil for anything else, a bare date included.
    public init?(_ string: String) {
        let b = Array(string.utf8)
        func digits(_ start: Int, _ count: Int) -> Int? {
            guard start + count <= b.count else { return nil }
            var value = 0
            for byte in b[start..<(start + count)] {
                guard byte >= 0x30, byte <= 0x39 else { return nil }
                value = value * 10 + Int(byte - 0x30)
            }
            return value
        }
        guard b.count >= 20, b[4] == UInt8(ascii: "-"), b[7] == UInt8(ascii: "-"),
              b[10] == UInt8(ascii: "T") || b[10] == UInt8(ascii: "t"),
              b[13] == UInt8(ascii: ":"), b[16] == UInt8(ascii: ":"),
              let year = digits(0, 4), let month = digits(5, 2), let day = digits(8, 2),
              let hour = digits(11, 2), let minute = digits(14, 2), let second = digits(17, 2),
              (1...12).contains(month), day >= 1, day <= Self.daysInMonth(year, month),
              hour <= 23, minute <= 59, second <= 60 else { return nil }
        var i = 19
        var nanos = 0
        if b[i] == UInt8(ascii: ".") {
            let start = i + 1
            i = start
            while i < b.count, b[i] >= 0x30, b[i] <= 0x39 { i += 1 }
            guard i > start, i - start <= 9, let fraction = digits(start, i - start) else { return nil }
            nanos = fraction * Int(pow(10.0, Double(9 - (i - start))))
        }
        guard i < b.count else { return nil }
        var offset = 0
        if b[i] == UInt8(ascii: "Z") || b[i] == UInt8(ascii: "z") {
            guard i + 1 == b.count else { return nil }
        } else if b[i] == UInt8(ascii: "+") || b[i] == UInt8(ascii: "-") {
            guard i + 6 == b.count, b[i + 3] == UInt8(ascii: ":"),
                  let oh = digits(i + 1, 2), let om = digits(i + 4, 2), oh <= 23, om <= 59 else { return nil }
            offset = (oh * 3600 + om * 60) * (b[i] == UInt8(ascii: "-") ? -1 : 1)
        } else {
            return nil
        }
        seconds = Self.days(year, month, day) * 86_400 + hour * 3600 + minute * 60 + second - offset
        nanoseconds = nanos
    }

    private static func daysInMonth(_ year: Int, _ month: Int) -> Int {
        switch month {
        case 2: return year % 4 == 0 && (year % 100 != 0 || year % 400 == 0) ? 29 : 28
        case 4, 6, 9, 11: return 30
        default: return 31
        }
    }

    /// Days since 1970-01-01 (H. Hinnant's days_from_civil), for years 0000...9999.
    private static func days(_ year: Int, _ month: Int, _ day: Int) -> Int {
        let y = month <= 2 ? year - 1 : year
        let era = (y >= 0 ? y : y - 399) / 400
        let yoe = y - era * 400
        let mp = month > 2 ? month - 3 : month + 9
        let doy = (153 * mp + 2) / 5 + day - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146_097 + doe - 719_468
    }
}

/// Which traffic an assertion reads: what the SDK decoded from a response, or
/// what it sent in a request.
public enum AssertedSide: Sendable {
    case response
    case request
}

/// Whether two fixture strings are both RFC 3339 date-times naming the same
/// instant, for an assertion on `side` — nil when the instant rule does not
/// decide it and the caller compares the strings as they are.
///
/// Response side: the Go, Rust and TypeScript runners' rule, so a fixture can
/// pin a decoded time without making one language's rendering the contract
/// (`2024-01-20T15:30:00.000-06:00` and `2024-01-20T21:30:00Z` agree).
///
/// Request side: never. What the SDK sends is the contract — a schedule
/// entry's `starts_at`/`ends_at` go out verbatim (SPEC §5), so a bound
/// re-spelled in another offset is a different request, not an equal one.
public func sameRFC3339Instant(_ expected: String, _ actual: String, side: AssertedSide) -> Bool? {
    guard side == .response, let e = RFC3339Instant(expected), let a = RFC3339Instant(actual) else { return nil }
    return e == a
}
