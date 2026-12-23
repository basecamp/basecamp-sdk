// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampFolders
import BasecampSharedAdmissionsPolicy
import BasecampSharedProject

public struct UpdateProjectRequest: Codable, Sendable {
    public var admissions: AdmissionsPolicy?
    /// The project's color, used for it on calendars: white, red, orange,
    /// yellow, green, blue, aqua, purple, gray, pink or brown. An empty string clears
    /// it, and Basecamp derives one from the project's name again. A value
    /// outside the enum answers a server error, not a validation error. The
    /// `color` a project read returns is something else: the caller's own color
    /// for the project on their home screen, null unless they set one.
    public var color: String?
    public var description: String?
    public let name: String
    /// What kind of project it is: `topic` (a regular project), `team`, or
    /// `company_hq` (the account's Company HQ). Changing a `topic` to anything
    /// else deletes the project's start and end dates. An account has at most
    /// one `company_hq`; asking for a second answers 422. BC3's enum also has
    /// `guide`, which marks a project as a sample nobody can edit afterwards,
    /// so it isn't offered.
    public var purpose: ProjectPurpose?
    public var scheduleAttributes: ScheduleAttributes?
    /// Turn the project's timesheet on or off. Basecamp ignores this when the
    /// caller can't use timesheets (the account lacks them, or the caller is a
    /// client).
    public var timesheetEnabled: Bool?
    /// How the project's wallpaper is laid out. Changes only the layout of a
    /// wallpaper already attached; UpdateProjectWallpaper uploads one.
    public var wallpaperMode: String?

    public init(
        admissions: AdmissionsPolicy? = nil,
        color: String? = nil,
        description: String? = nil,
        name: String,
        purpose: ProjectPurpose? = nil,
        scheduleAttributes: ScheduleAttributes? = nil,
        timesheetEnabled: Bool? = nil,
        wallpaperMode: String? = nil
    ) {
        self.admissions = admissions
        self.color = color
        self.description = description
        self.name = name
        self.purpose = purpose
        self.scheduleAttributes = scheduleAttributes
        self.timesheetEnabled = timesheetEnabled
        self.wallpaperMode = wallpaperMode
    }
}
