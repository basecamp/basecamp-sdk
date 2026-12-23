// @generated from OpenAPI spec — do not edit directly
import Foundation
import BasecampSDKCore
import BasecampFolders
import BasecampSharedAdmissionsPolicy
import BasecampSharedProject

public struct CreateProjectRequest: Codable, Sendable {
    public var admissions: AdmissionsPolicy?
    /// The project's color, used for it on calendars: white, red, orange,
    /// yellow, green, blue, aqua, purple, gray, pink or brown. Omitted, Basecamp
    /// derives one from the project's name. Basecamp answers a value outside the enum
    /// with a server error, not a validation error.
    public var color: String?
    public var description: String?
    public let name: String
    /// What kind of project it is: `topic` (a regular project, the default),
    /// `team`, or `company_hq` (the account's Company HQ, at most one per
    /// account; a second answers 422). BC3's enum also has `guide`, which marks
    /// a project as a sample nobody can edit afterwards, so it isn't offered.
    public var purpose: ProjectPurpose?
    /// Turn on the project's timesheet. Basecamp ignores this when the caller
    /// can't use timesheets (the account lacks them, or the caller is a client).
    public var timesheetEnabled: Bool?
    /// How a wallpaper uploaded later is laid out. UpdateProjectWallpaper
    /// uploads one.
    public var wallpaperMode: String?

    public init(
        admissions: AdmissionsPolicy? = nil,
        color: String? = nil,
        description: String? = nil,
        name: String,
        purpose: ProjectPurpose? = nil,
        timesheetEnabled: Bool? = nil,
        wallpaperMode: String? = nil
    ) {
        self.admissions = admissions
        self.color = color
        self.description = description
        self.name = name
        self.purpose = purpose
        self.timesheetEnabled = timesheetEnabled
        self.wallpaperMode = wallpaperMode
    }
}
