// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedEventDetails
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

public struct CreateUploadRequest: Codable, Sendable {
    public let attachableSgid: String
    public var baseName: String?
    public var description: String?
    public var subscriptions: [Int]?
    public var visibleToClients: Bool?

    public init(
        attachableSgid: String,
        baseName: String? = nil,
        description: String? = nil,
        subscriptions: [Int]? = nil,
        visibleToClients: Bool? = nil
    ) {
        self.attachableSgid = attachableSgid
        self.baseName = baseName
        self.description = description
        self.subscriptions = subscriptions
        self.visibleToClients = visibleToClients
    }
}
