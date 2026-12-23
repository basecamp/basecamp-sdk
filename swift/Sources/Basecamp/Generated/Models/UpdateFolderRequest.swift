// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampSharedProject

public struct UpdateFolderRequest: Codable, Sendable {
    /// The folder's new name. Blank is rejected with 422 — unlike create, update
    /// does not fall back to a default name.
    public let name: String

    public init(name: String) {
        self.name = name
    }
}
