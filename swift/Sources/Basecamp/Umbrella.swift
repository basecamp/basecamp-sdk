import Foundation
import BasecampCalendars
import BasecampMyNotifications

// Former Swift names of two generated models, renamed because they collided
// with Foundation's `Calendar` and `Notification`: in a file importing both
// Foundation and Basecamp, a bare `Calendar` was ambiguous for type lookup.
//
// The aliases are unavailable rather than deprecated on purpose. A deprecated
// alias is still a declaration named `Calendar`, so it keeps the ambiguity the
// rename removes, and every app file that means Foundation's calendar would
// still fail to compile. Unavailable, it drops out of lookup there. Code that
// meant Basecamp's type fails to compile: `Basecamp.Calendar`, or a bare name in
// a file without Foundation, gets a fix-it to the new name; a bare name beside
// Foundation now means Foundation's type and fails as a type mismatch.

@available(*, unavailable, renamed: "BasecampCalendar")
public typealias Calendar = BasecampCalendar

@available(*, unavailable, renamed: "BasecampNotification")
public typealias Notification = BasecampNotification
