// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson

public struct SnoozeMyNotificationsRequest: Codable, Sendable {
    /// How long to snooze for, in seconds.
    public let duration: Int32

    public init(duration: Int32) {
        self.duration = duration
    }
}
