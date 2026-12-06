// Wire date types: the parsing lives in the type, not in a decoder strategy.
import Foundation

/// A calendar day as the API sends it: an RFC 3339 full-date (`2024-02-29`),
/// the OpenAPI `format: date` (SPEC §10, Date/Time Fields).
///
/// Not an instant. A due date has no time and no zone, so it is never a
/// `Date` at some midnight: `2024-02-29` stays the 29th whatever zone decodes
/// it, and encodes back as the identical `2024-02-29` — which is what lets the
/// merge-safe composites resend a date they read without rewriting it.
///
/// Decoding is the type's own job: it reads a JSON string and parses it here,
/// so a `JSONDecoder` with any `dateDecodingStrategy` (yours included, when
/// you re-decode cached models) gets the same value.
public struct CalendarDate: Sendable, Hashable, Comparable, Codable, CustomStringConvertible, LosslessStringConvertible {
    public let year: Int
    /// 1...12
    public let month: Int
    /// 1...31, valid for the month and year.
    public let day: Int

    /// A day of the proleptic Gregorian calendar, or nil when there is no such
    /// day (`2023-02-29`) or the year has more than four digits.
    public init?(year: Int, month: Int, day: Int) {
        guard (0...9999).contains(year), (1...12).contains(month),
              (1...WireDateMath.daysInMonth(year: year, month: month)).contains(day) else { return nil }
        self.year = year
        self.month = month
        self.day = day
    }

    /// Parses exactly `YYYY-MM-DD` — the only spelling the API sends, and the
    /// only one whose re-encoding is byte-identical. Nil for anything else.
    public init?(_ description: String) {
        let bytes = Array(description.utf8)
        guard bytes.count == 10, bytes[4] == UInt8(ascii: "-"), bytes[7] == UInt8(ascii: "-"),
              let year = WireDateMath.digits(bytes, 0, 4),
              let month = WireDateMath.digits(bytes, 5, 2),
              let day = WireDateMath.digits(bytes, 8, 2) else { return nil }
        self.init(year: year, month: month, day: day)
    }

    /// The calendar day `date` falls on in `timeZone`, or nil when that day
    /// has no `YYYY-MM-DD` spelling: a non-finite `date`, or a local day outside
    /// years 0000...9999 (`0000-01-01T00:00:00Z` is still 31 December of year
    /// -1 an hour west of UTC).
    public init?(_ date: Date, in timeZone: TimeZone) {
        guard let local = WireDateMath.localSeconds(date, in: timeZone) else { return nil }
        let (y, m, d) = WireDateMath.civil(fromDays: WireDateMath.floorDiv(local, 86_400))
        self.init(year: y, month: m, day: d)
    }

    /// `YYYY-MM-DD`, zero-padded: the wire spelling.
    public var description: String {
        WireDateMath.pad(year, 4) + "-" + WireDateMath.pad(month, 2) + "-" + WireDateMath.pad(day, 2)
    }

    /// The first instant of this day in `timeZone`: local midnight, or — where
    /// the zone skipped midnight — the transition the day begins at. Computed in
    /// the same proleptic Gregorian arithmetic as the rest of the type, never
    /// Foundation's `.gregorian` calendar, whose 1582 Julian cutover would put
    /// earlier days on other dates. `CalendarDate(d.startOfDay(in: z), in: z)`
    /// is `d` for every day the zone has.
    ///
    /// A day the zone skipped entirely (`Pacific/Apia` jumped from 29 to 31
    /// December 2011) has no first instant; this returns the one at which the
    /// next day the zone has begins, where the skipped day would have started.
    public func startOfDay(in timeZone: TimeZone) -> Date {
        // Midnight as the local clock reads it, in seconds since 1970.
        let today = WireDateMath.days(year: year, month: month, day: day)
        let midnight = today * 86_400
        func offset(_ t: Int) -> Int { timeZone.secondsFromGMT(for: Date(timeIntervalSince1970: Double(t))) }
        // An instant reads `midnight` locally under exactly one of the offsets in
        // force around it; real offsets stay within ±18 hours, so sampling a
        // day either side and the fixed-point steps finds every one.
        let first = midnight - offset(midnight)
        let samples = [midnight - 86_400, midnight, midnight + 86_400, first, midnight - offset(first)]
        let candidates = Set(samples.map { midnight - offset($0) }).sorted()
        func localDay(_ t: Int) -> Int { WireDateMath.floorDiv(t + offset(t), 86_400) }
        let start = candidates.first { localDay($0) == today } ?? candidates.first { localDay($0) > today } ?? first
        return Date(timeIntervalSince1970: Double(start))
    }

    public static func < (lhs: CalendarDate, rhs: CalendarDate) -> Bool {
        (lhs.year, lhs.month, lhs.day) < (rhs.year, rhs.month, rhs.day)
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let string = try container.decode(String.self)
        guard let value = CalendarDate(string) else {
            throw DecodingError.dataCorruptedError(
                in: container, debugDescription: "Expected an RFC 3339 full-date (YYYY-MM-DD), got \"\(string)\"")
        }
        self = value
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(description)
    }
}

// MARK: - Date or instant

/// A schedule entry bound (`starts_at`, `ends_at`), which the API writes as a
/// calendar date for an all-day entry and as an instant otherwise: the
/// OpenAPI's `x-basecamp-date-or-date-time` (SPEC §10, Date/Time Fields).
///
/// `value` says which it is. `wireValue` is the string as the API wrote it,
/// and it is what encoding writes, byte for byte: a model read and written back
/// (a cache, a merge-safe composite's read-modify-write) sends the bound it
/// read, never a re-spelling (`.000` added, an offset turned into `Z`), and a
/// date never becomes a midnight instant. BC3 reads an instant in the
/// account's time zone, so an all-day bound sent back as a timestamp would land
/// on another day west of UTC (#633).
///
/// A date names a whole day on the account's calendar, not an instant: an
/// all-day entry runs from the start of its `starts_at` day to the end of its
/// `ends_at` day, inclusive (a one-day entry has the same date in both). To
/// place it on a timeline, read the day in the zone you show it in, with
/// `instant(in:)` or `CalendarDate.startOfDay(in:)`.
///
/// Decoding is the type's own job, as for `CalendarDate`: a JSON string that
/// is neither an RFC 3339 full-date nor an RFC 3339 date-time fails the decode.
public struct FlexibleTime: Sendable, Hashable, Codable, CustomStringConvertible {
    /// Which form the bound takes.
    public enum Value: Sendable, Hashable {
        /// A calendar day (`2026-06-01`): an all-day entry's bound.
        case date(CalendarDate)
        /// An instant (`2026-06-01T09:00:00.000Z`): a timed entry's bound.
        case dateTime(Date)
    }

    /// The bound, typed.
    public let value: Value

    /// The bound as the API wrote it, which encoding writes back unchanged.
    public let wireValue: String

    /// Parses a full-date (`YYYY-MM-DD`) or an RFC 3339 date-time, keeping the
    /// string as given; nil for anything else.
    public init?(_ wireValue: String) {
        if let date = CalendarDate(wireValue) {
            value = .date(date)
        } else if let instant = WireInstant.parse(wireValue) {
            value = .dateTime(instant)
        } else {
            return nil
        }
        self.wireValue = wireValue
    }

    /// A date bound, spelled `YYYY-MM-DD`.
    public init(_ date: CalendarDate) {
        value = .date(date)
        wireValue = date.description
    }

    /// An instant bound, spelled in UTC with milliseconds; nil for an instant
    /// with no RFC 3339 spelling (not finite, or outside years 0000...9999).
    /// The bound holds the instant that spelling names, so a sub-millisecond
    /// input reads back as the millisecond it is sent as, and `instant`,
    /// `wireValue`, equality and a decode of the encoding all agree.
    public init?(_ instant: Date) {
        guard let wireValue = WireInstant.format(instant),
              let written = WireInstant.parse(wireValue) else { return nil }
        value = .dateTime(written)
        self.wireValue = wireValue
    }

    /// The calendar day, when the bound is a date.
    public var date: CalendarDate? {
        if case .date(let date) = value { return date }
        return nil
    }

    /// The instant, when the bound is one.
    public var instant: Date? {
        if case .dateTime(let instant) = value { return instant }
        return nil
    }

    /// The instant the bound is, or, for a date, the first instant of that day
    /// in `timeZone` (`CalendarDate.startOfDay(in:)`). For an all-day entry's
    /// `ends_at`, the entry ends where the next day begins.
    public func instant(in timeZone: TimeZone) -> Date {
        switch value {
        case .date(let date): return date.startOfDay(in: timeZone)
        case .dateTime(let instant): return instant
        }
    }

    /// The wire spelling.
    public var description: String { wireValue }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.singleValueContainer()
        let string = try container.decode(String.self)
        guard let value = FlexibleTime(string) else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Expected an RFC 3339 full-date (YYYY-MM-DD) or date-time, got \"\(string)\"")
        }
        self = value
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(wireValue)
    }
}

// MARK: - Instants

/// An instant (`format: date-time`, SPEC §10, Date/Time Fields) is a Foundation
/// `Date` in every generated model. BC3 sends RFC 3339 with milliseconds and
/// `Z` (`2022-10-28T08:23:58.169Z`); a numeric offset (`+05:30`) and a missing
/// or longer fraction decode too. A `Date` holds a millisecond exactly enough to
/// write it back, so nothing a model keeps needs the wire string.
///
/// The models decode and encode their instants through these helpers, in their
/// own `init(from:)` and `encode(to:)`: a decoder's `dateDecodingStrategy` and
/// an encoder's `dateEncodingStrategy` are never consulted, so a consumer that
/// re-decodes cached models with its own `JSONDecoder` reads the same instants.
/// Foundation's `ISO8601DateFormatter` (which accepts a fraction or its
/// absence, never both) is not involved.
package enum WireInstant {
    /// Parses an RFC 3339 date-time; nil when it is not one.
    package static func parse(_ string: String) -> Date? { WireDateMath.parseDateTime(string) }

    /// `YYYY-MM-DDTHH:MM:SS.sssZ`: the instant in UTC, rounded to the
    /// millisecond. Nil for an instant that has no such spelling: not finite, or
    /// outside years 0000...9999.
    package static func format(_ date: Date) -> String? {
        let millis = (date.timeIntervalSince1970 * 1000).rounded()
        guard millis.isFinite, millis >= minMillis, millis <= maxMillis else { return nil }
        return WireDateMath.formatUTC(millis: Int(millis))
    }

    /// 0000-01-01T00:00:00.000Z and 9999-12-31T23:59:59.999Z, in milliseconds since 1970.
    static let minMillis = Double(WireDateMath.days(year: 0, month: 1, day: 1)) * 86_400_000
    static let maxMillis = Double(WireDateMath.days(year: 10_000, month: 1, day: 1)) * 86_400_000 - 1
}

extension KeyedDecodingContainer {
    /// A required, non-null instant.
    package func decodeWireInstant(forKey key: Key) throws -> Date {
        try instant(from: decode(String.self, forKey: key), forKey: key)
    }

    /// A required, nullable instant: the key must be present; `null` is nil.
    package func decodeWireInstantOrNull(forKey key: Key) throws -> Date? {
        try decode(String?.self, forKey: key).map { try instant(from: $0, forKey: key) }
    }

    /// An optional instant: absent or `null` is nil.
    package func decodeWireInstantIfPresent(forKey key: Key) throws -> Date? {
        try decodeIfPresent(String.self, forKey: key).map { try instant(from: $0, forKey: key) }
    }

    private func instant(from string: String, forKey key: Key) throws -> Date {
        guard let date = WireInstant.parse(string) else {
            throw DecodingError.dataCorruptedError(
                forKey: key, in: self, debugDescription: "Expected an RFC 3339 date-time, got \"\(string)\"")
        }
        return date
    }
}

extension KeyedEncodingContainer {
    /// Writes the instant as `YYYY-MM-DDTHH:MM:SS.sssZ`, or `null` for nil.
    package mutating func encodeWireInstant(_ date: Date?, forKey key: Key) throws {
        guard let date else { return try encodeNil(forKey: key) }
        try encode(Self.wireString(date, forKey: key, codingPath: codingPath), forKey: key)
    }

    /// Writes the instant as `encodeWireInstant` does; omits the key for nil.
    package mutating func encodeWireInstantIfPresent(_ date: Date?, forKey key: Key) throws {
        guard let date else { return }
        try encode(Self.wireString(date, forKey: key, codingPath: codingPath), forKey: key)
    }

    private static func wireString(_ date: Date, forKey key: Key, codingPath: [any CodingKey]) throws -> String {
        guard let string = WireInstant.format(date) else {
            throw EncodingError.invalidValue(date, EncodingError.Context(
                codingPath: codingPath + [key],
                debugDescription: "\(date.timeIntervalSince1970)s since 1970 has no RFC 3339 spelling (years 0000-9999)"))
        }
        return string
    }
}

/// Integer calendar arithmetic, identical on Darwin and swift-corelibs: no
/// formatter, no `Calendar`, no time zone database.
enum WireDateMath {
    static func isLeap(_ year: Int) -> Bool { year % 4 == 0 && (year % 100 != 0 || year % 400 == 0) }

    static func daysInMonth(year: Int, month: Int) -> Int {
        switch month {
        case 2: return isLeap(year) ? 29 : 28
        case 4, 6, 9, 11: return 30
        default: return 31
        }
    }

    /// `date` read on `timeZone`'s local clock, in whole seconds since
    /// 1970-01-01T00:00:00 local; nil when it is not finite or falls outside
    /// years 0000...9999.
    static func localSeconds(_ date: Date, in timeZone: TimeZone) -> Int? {
        let utc = date.timeIntervalSince1970
        guard utc.isFinite, abs(utc) < 1e12 else { return nil }
        let local = (utc + Double(timeZone.secondsFromGMT(for: date))).rounded(.down)
        guard local >= Double(days(year: 0, month: 1, day: 1)) * 86_400,
              local < Double(days(year: 10_000, month: 1, day: 1)) * 86_400 else { return nil }
        return Int(local)
    }

    static func floorDiv(_ a: Int, _ b: Int) -> Int { a >= 0 ? a / b : -((-a + b - 1) / b) }

    /// Days since 1970-01-01 (H. Hinnant's days_from_civil).
    static func days(year: Int, month: Int, day: Int) -> Int {
        let y = month <= 2 ? year - 1 : year
        let era = floorDiv(y, 400)
        let yoe = y - era * 400
        let mp = month > 2 ? month - 3 : month + 9
        let doy = (153 * mp + 2) / 5 + day - 1
        let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy
        return era * 146_097 + doe - 719_468
    }

    /// The inverse of `days(year:month:day:)`.
    static func civil(fromDays z0: Int) -> (Int, Int, Int) {
        let z = z0 + 719_468
        let era = floorDiv(z, 146_097)
        let doe = z - era * 146_097
        let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365
        let doy = doe - (365 * yoe + yoe / 4 - yoe / 100)
        let mp = (5 * doy + 2) / 153
        let d = doy - (153 * mp + 2) / 5 + 1
        let m = mp < 10 ? mp + 3 : mp - 9
        return (yoe + era * 400 + (m <= 2 ? 1 : 0), m, d)
    }

    static func digits(_ bytes: [UInt8], _ start: Int, _ count: Int) -> Int? {
        guard start + count <= bytes.count else { return nil }
        var value = 0
        for b in bytes[start..<(start + count)] {
            guard b >= 0x30, b <= 0x39 else { return nil }
            value = value * 10 + Int(b - 0x30)
        }
        return value
    }

    static func pad(_ value: Int, _ width: Int) -> String {
        let s = String(value)
        return s.count >= width ? s : String(repeating: "0", count: width - s.count) + s
    }

    /// RFC 3339 `date-time`: `full-date "T" HH:MM:SS [.frac] (Z | ±HH:MM)`,
    /// `T`/`Z` in either case.
    static func parseDateTime(_ string: String) -> Date? {
        let b = Array(string.utf8)
        guard b.count >= 20, let date = CalendarDate(String(decoding: b[0..<10], as: UTF8.self)) else { return nil }
        guard b[10] == UInt8(ascii: "T") || b[10] == UInt8(ascii: "t"),
              b[13] == UInt8(ascii: ":"), b[16] == UInt8(ascii: ":"),
              let hour = digits(b, 11, 2), let minute = digits(b, 14, 2), let second = digits(b, 17, 2),
              hour <= 23, minute <= 59, second <= 60 else { return nil }
        var i = 19
        var fraction = 0.0
        if b[i] == UInt8(ascii: ".") {
            let start = i + 1
            i = start
            while i < b.count, b[i] >= 0x30, b[i] <= 0x39 { i += 1 }
            guard i > start, let f = Double("0." + String(decoding: b[start..<i], as: UTF8.self)) else { return nil }
            fraction = f
        }
        guard i < b.count else { return nil }
        var offset = 0
        if b[i] == UInt8(ascii: "Z") || b[i] == UInt8(ascii: "z") {
            guard i + 1 == b.count else { return nil }
        } else if b[i] == UInt8(ascii: "+") || b[i] == UInt8(ascii: "-") {
            guard i + 6 == b.count, b[i + 3] == UInt8(ascii: ":"),
                  let oh = digits(b, i + 1, 2), let om = digits(b, i + 4, 2), oh <= 23, om <= 59 else { return nil }
            offset = (oh * 3600 + om * 60) * (b[i] == UInt8(ascii: "-") ? -1 : 1)
        } else {
            return nil
        }
        let seconds = days(year: date.year, month: date.month, day: date.day) * 86_400
            + hour * 3600 + minute * 60 + second - offset
        return Date(timeIntervalSince1970: Double(seconds) + fraction)
    }

    /// `YYYY-MM-DDTHH:MM:SS.sssZ` for milliseconds since 1970.
    static func formatUTC(millis: Int) -> String {
        let seconds = floorDiv(millis, 1000)
        let ms = millis - seconds * 1000
        let dayNumber = floorDiv(seconds, 86_400)
        let secondOfDay = seconds - dayNumber * 86_400
        let (y, m, d) = civil(fromDays: dayNumber)
        return pad(y, 4) + "-" + pad(m, 2) + "-" + pad(d, 2) + "T"
            + pad(secondOfDay / 3600, 2) + ":" + pad(secondOfDay % 3600 / 60, 2) + ":" + pad(secondOfDay % 60, 2)
            + "." + pad(ms, 3) + "Z"
    }
}
