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

/// Where to move one tracked todolist in a progress update.
public struct HillChartDotPosition: Codable, Sendable {
    /// The todolist's ID. It must be tracked on the hill chart.
    public let id: Int
    /// A whole number from 0 to 100, on the same scale as the hill chart's dots.
    public let position: Int32

    public init(id: Int, position: Int32) {
        self.id = id
        self.position = position
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.id = try container.decode(Int.self, forKey: "id")
        self.position = try container.decode(Int32.self, forKey: "position")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.id, forKey: "id")
        try container.encode(self.position, forKey: "position")
    }
}
