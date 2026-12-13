// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson

/// Whether a person's notifications are on, and if not, why. Values from bc3
/// app/models/user/notifications_setting.rb (`#state`).
/// Open: Basecamp can add a value. A value this SDK does not list still decodes,
/// keeps its exact string, and is sent back unchanged.
///
/// An open enum (SPEC §10, Open Enums): BC3 may send a value this SDK does not
/// know yet. It decodes with its raw string, never as an error, and encodes back
/// unchanged. A `switch` over it matches the constants and needs a `default`;
/// `allKnown` lists the values this SDK was generated with.
public struct NotificationSettingsState: RawRepresentable, Codable, Sendable, Hashable, CustomStringConvertible {
    /// The wire string.
    public let rawValue: String

    /// Never fails: any string is a value, known or not.
    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    /// `on`
    public static let on = NotificationSettingsState(rawValue: "on")
    /// `snoozed`
    public static let snoozed = NotificationSettingsState(rawValue: "snoozed")
    /// `off_by_choice`
    public static let offByChoice = NotificationSettingsState(rawValue: "off_by_choice")
    /// `off_by_schedule`
    public static let offBySchedule = NotificationSettingsState(rawValue: "off_by_schedule")
    /// `off_de_facto`
    public static let offDeFacto = NotificationSettingsState(rawValue: "off_de_facto")

    /// Every known value, in the order the spec lists them.
    public static let allKnown: [NotificationSettingsState] = [
        .on,
        .snoozed,
        .offByChoice,
        .offBySchedule,
        .offDeFacto,
    ]

    /// True for a value in `allKnown`.
    public var isKnown: Bool {
        switch rawValue {
        case "on", "snoozed", "off_by_choice", "off_by_schedule", "off_de_facto": return true
        default: return false
        }
    }

    /// True for a value outside `allKnown`.
    public var isUnknown: Bool { !isKnown }

    public var description: String { rawValue }

    public init(from decoder: any Decoder) throws {
        self.init(rawValue: try decoder.singleValueContainer().decode(String.self))
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}
