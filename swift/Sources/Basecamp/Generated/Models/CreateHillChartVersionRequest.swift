// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedPerson
import BasecampSharedRecordingBucket
import BasecampSharedRecordingParent
import BasecampSharedRecordingStatus
import BasecampSharedRecordingType
import BasecampSharedRichTextAttachment
import BasecampSharedTodoBucket

public struct CreateHillChartVersionRequest: Codable, Sendable {
    /// A note about the update, as rich text (HTML).
    public var description: String?
    /// Todolists to move, each with its ID and new position. Todolists left
    /// out keep their current position.
    public var dots: [HillChartDotPosition]?
    /// People to notify of the update and subscribe to it. If absent, nobody
    /// else is notified.
    public var subscriptions: [Int]?

    public init(description: String? = nil, dots: [HillChartDotPosition]? = nil, subscriptions: [Int]? = nil) {
        self.description = description
        self.dots = dots
        self.subscriptions = subscriptions
    }
}
