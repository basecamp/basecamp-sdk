// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct FilingDestinationRecording: Codable, Sendable {
    public let appUrl: String
    public let id: Int
    public let type: RecordingType
    public let url: String

    public init(
        appUrl: String,
        id: Int,
        type: RecordingType,
        url: String
    ) {
        self.appUrl = appUrl
        self.id = id
        self.type = type
        self.url = url
    }
}
