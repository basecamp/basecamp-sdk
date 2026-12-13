// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedCampfireLineOriginal
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedTodoBucket

public struct UpdateChatbotRequest: Codable, Sendable {
    public var commandUrl: String?
    public let serviceName: String

    public init(commandUrl: String? = nil, serviceName: String) {
        self.commandUrl = commandUrl
        self.serviceName = serviceName
    }
}
