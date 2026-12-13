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
    public var description: String?
    public var dots: [HillChartDotPosition]?
    public var subscriptions: [Int]?

    public init(description: String? = nil, dots: [HillChartDotPosition]? = nil, subscriptions: [Int]? = nil) {
        self.description = description
        self.dots = dots
        self.subscriptions = subscriptions
    }
}
