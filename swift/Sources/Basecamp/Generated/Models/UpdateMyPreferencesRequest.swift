// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson

public struct UpdateMyPreferencesRequest: Codable, Sendable {
    public let person: PreferencesPayload

    public init(person: PreferencesPayload) {
        self.person = person
    }
}
