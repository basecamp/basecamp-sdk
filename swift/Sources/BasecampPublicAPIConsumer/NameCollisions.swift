// Names an app shares with the SDK, compiled the way an app compiles them.
//
// Foundation's `Calendar` and `Notification` must resolve bare in a file that
// imports both Foundation and Basecamp: the SDK's models of those names are
// `BasecampCalendar` and `BasecampNotification`, and the old spellings are
// unavailable aliases, which do not take part in lookup. Before the rename,
// every bare `Calendar` here was "ambiguous for type lookup".
//
// Names an app declares itself (here `Ping` and `OutOfOffice`) shadow the
// SDK's in the app's own module, and `Basecamp.X` reaches the SDK's: the
// umbrella module re-exports every target, so the qualified name resolves
// whichever target the model lives in.
import Basecamp
import Foundation

// fileprivate only so they do not shadow the SDK's names in this target's other
// file, which uses them unqualified; an app's own internal types shadow
// module-wide, which is the case `Basecamp.X` is for.
fileprivate struct Ping { let note: String }
fileprivate struct OutOfOffice { let until: Date }

func consumeCollidingNames(_ calendar: BasecampCalendar?, _ notification: BasecampNotification?) -> Int {
    let foundationCalendar: Calendar = Calendar(identifier: .gregorian)
    let foundationNotification: Notification = Notification(name: .init("x"))
    let appPing = Ping(note: "app's own")
    let sdkPing: Basecamp.Ping? = nil
    let sdkOutOfOffice: Basecamp.OutOfOffice? = nil
    let appOutOfOffice = OutOfOffice(until: Date())
    _ = (foundationNotification, appPing, sdkPing, sdkOutOfOffice, appOutOfOffice, calendar, notification)
    return foundationCalendar.component(.year, from: Date())
}
