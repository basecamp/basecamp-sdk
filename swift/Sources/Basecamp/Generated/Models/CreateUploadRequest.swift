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
    /// Who to notify: "default" (the project's subscribers, without clients),
    /// "everyone" (everyone on the project who can see it), or "custom" (the people
    /// in subscriptions). "default" and "everyone" leave out the caller.
    ///
    /// Omit both this and subscriptions to notify nobody. A subscriptions array sent
    /// without notify is read as "custom".
    public var notify: String?
    /// People to notify about the new upload and subscribe to it.
    public var subscriptions: [Int]?
    public var visibleToClients: Bool?

    public init(
        attachableSgid: String,
        baseName: String? = nil,
        description: String? = nil,
        notify: String? = nil,
        subscriptions: [Int]? = nil,
        visibleToClients: Bool? = nil
    ) {
        self.attachableSgid = attachableSgid
        self.baseName = baseName
        self.description = description
        self.notify = notify
        self.subscriptions = subscriptions
        self.visibleToClients = visibleToClients
    }
}
