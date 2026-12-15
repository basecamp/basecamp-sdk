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

public struct UpdateHillChartSettingsRequest: Codable, Sendable {
    public var tracked: [Int]?
    public var untracked: [Int]?

    public init(tracked: [Int]? = nil, untracked: [Int]? = nil) {
        self.tracked = tracked
        self.untracked = untracked
    }
}
