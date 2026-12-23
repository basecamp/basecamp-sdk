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

/// The file a version event recorded — a reduced projection, not an Upload.
public struct UploadVersionFile: Codable, Sendable {
    public let appDownloadUrl: String
    /// True for the newest version *event*, and for exactly one element of any
    /// non-empty response. The renderer computes it positionally — `event ==
    /// @events.first` over a reverse-chronological list — so it is a property of
    /// ordering, not of what the upload currently points at, and it cannot be
    /// zero or plural.
    ///
    /// That distinction is the whole caveat: `current` does NOT mean "this is the
    /// file the upload's own download_url serves". A metadata-only PUT swaps in a
    /// recordable carrying the same blob and emits no event, so afterwards no
    /// event references the upload's current recordable — and this flag still
    /// marks exactly one element, the newest event. bc3 pins that case by name in
    /// "exactly one version is current after a metadata-only update".
    public let current: Bool
    /// Fetches THIS version's bytes. The upload's own download_url always serves the
    /// latest, which is the whole point of the feature.
    public let downloadUrl: String
    public let filename: String
    public var byteSize: Int?
    public var contentType: String?

    public init(
        appDownloadUrl: String,
        current: Bool,
        downloadUrl: String,
        filename: String,
        byteSize: Int? = nil,
        contentType: String? = nil
    ) {
        self.appDownloadUrl = appDownloadUrl
        self.current = current
        self.downloadUrl = downloadUrl
        self.filename = filename
        self.byteSize = byteSize
        self.contentType = contentType
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: WireKey.self)
        self.appDownloadUrl = try container.decode(String.self, forKey: "appDownloadUrl")
        self.current = try container.decode(Bool.self, forKey: "current")
        self.downloadUrl = try container.decode(String.self, forKey: "downloadUrl")
        self.filename = try container.decode(String.self, forKey: "filename")
        self.byteSize = try container.decodeIfPresent(Int.self, forKey: "byteSize")
        self.contentType = try container.decodeIfPresent(String.self, forKey: "contentType")
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: WireKey.self)
        try container.encode(self.appDownloadUrl, forKey: "appDownloadUrl")
        try container.encode(self.current, forKey: "current")
        try container.encode(self.downloadUrl, forKey: "downloadUrl")
        try container.encode(self.filename, forKey: "filename")
        try container.encodeIfPresent(self.byteSize, forKey: "byteSize")
        try container.encodeIfPresent(self.contentType, forKey: "contentType")
    }
}
