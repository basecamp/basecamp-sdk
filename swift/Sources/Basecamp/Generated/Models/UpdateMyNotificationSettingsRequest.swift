// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson

public struct UpdateMyNotificationSettingsRequest: Codable, Sendable {
    /// Whether Pings sort above other notifications.
    public let sortPingsFirst: Bool

    public init(sortPingsFirst: Bool) {
        self.sortPingsFirst = sortPingsFirst
    }
}
