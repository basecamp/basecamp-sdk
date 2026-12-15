// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedPingAutocompletable

public struct EnableOutOfOfficeRequest: Codable, Sendable {
    public let outOfOffice: OutOfOfficePayload

    public init(outOfOffice: OutOfOfficePayload) {
        self.outOfOffice = outOfOffice
    }
}
