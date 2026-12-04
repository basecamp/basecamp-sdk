// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampCore

public struct CreateAttachmentResponseContent: Codable, Sendable {
    public var attachableSgid: String?

    public init(attachableSgid: String? = nil) {
        self.attachableSgid = attachableSgid
    }
}
