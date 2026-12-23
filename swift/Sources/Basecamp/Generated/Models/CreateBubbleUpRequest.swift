// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore

public struct CreateBubbleUpRequest: Codable, Sendable {
    /// Timing for the bubble-up. `"now"` bubbles up immediately; a scheduling
    /// keyword (`"today"`, `"tomorrow"`, `"weekend"`, `"next_week"`) or an ISO8601
    /// date (e.g. `"2026-09-10"`) schedules it to resurface later. bc3 requires a
    /// value — omitting `at` errors server-side (`Date.iso8601(nil)`) — so send
    /// `"now"` for the immediate case.
    public var at: String?

    public init(at: String? = nil) {
        self.at = at
    }
}
