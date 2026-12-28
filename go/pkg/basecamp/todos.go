package basecamp

import (
	"bytes"
	"context"
	"encoding/json"
	"fmt"
	"io"
	"math"
	"net/http"
	"slices"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
	"github.com/basecamp/basecamp-sdk/go/pkg/types"
)

// DefaultTodoLimit is the default number of todos to return when no limit is specified.
const DefaultTodoLimit = 100

// Todo represents a Basecamp todo item.
type Todo struct {
	ID               int64           `json:"id"`
	Status           RecordingStatus `json:"status"`
	VisibleTo        []int64         `json:"visible_to"`
	VisibleToClients bool            `json:"visible_to_clients"`
	CreatedAt        time.Time       `json:"created_at"`
	UpdatedAt        time.Time       `json:"updated_at"`
	Title            string          `json:"title"`
	InheritsVis      bool            `json:"inherits_status"`
	Type             string          `json:"type"`
	URL              string          `json:"url"`
	AppURL           string          `json:"app_url"`
	BookmarkURL      string          `json:"bookmark_url"`
	SubscriptionURL  string          `json:"subscription_url,omitempty"`
	Parent           *Parent         `json:"parent,omitempty"`
	Bucket           *Bucket         `json:"bucket,omitempty"`
	Creator          *Person         `json:"creator,omitempty"`
	Content          string          `json:"content"`
	Description      string          `json:"description"`
	// DescriptionAttachments holds structured metadata for the downloadable files
	// embedded in the rich text Description. @required — the API always sends this
	// array (empty when the description has no inline files). No omitempty, so on
	// marshal a non-nil slice emits its elements ([] when empty) and a nil
	// slice emits null; the key is never
	// dropped. Decode distinguishes a server-sent [] (non-nil) from nil. See
	// RichTextAttachment.
	DescriptionAttachments []RichTextAttachment `json:"description_attachments"`
	StartsOn               string               `json:"starts_on,omitempty"`
	DueOn                  string               `json:"due_on,omitempty"`
	Completed              bool                 `json:"completed"`
	BoostsCount            int                  `json:"boosts_count,omitempty"`
	BoostsURL              string               `json:"boosts_url,omitempty"`
	CommentsCount          int                  `json:"comments_count,omitempty"`
	CommentsURL            string               `json:"comments_url,omitempty"`
	// SubtasksCount is the real number of subtasks; Steps embeds at most 100.
	// SubtasksURL lists all of them, paginated (SubtasksService.List).
	SubtasksCount          int      `json:"subtasks_count,omitempty"`
	SubtasksCompletedCount int      `json:"subtasks_completed_count,omitempty"`
	SubtasksURL            string   `json:"subtasks_url,omitempty"`
	CompletionURL          string   `json:"completion_url,omitempty"`
	Assignees              []Person `json:"assignees,omitzero"`
	// CompletionSubscribers distinguishes present-but-empty from absent:
	// a non-nil zero-length slice means the server sent an empty list,
	// nil means the property was absent from the response. Deliberately
	// not omitempty so re-encoding keeps the field visible either way
	// (nil marshals as null, empty as []) instead of dropping it.
	CompletionSubscribers []Person `json:"completion_subscribers"`
	Position              int      `json:"position"`
	// Steps are the BC5-added subtasks embedded in a Todo response, the same
	// Subtask shape a card embeds.
	Steps []Subtask `json:"steps,omitzero"`

	// Completion is nil unless the to-do is completed.
	Completion *RecordingCompletion `json:"completion,omitempty"`
	// Deprecated: use Completion.CreatedAt.
	CompletedAt *time.Time `json:"completed_at,omitempty"`
	// Deprecated: use Completion.Creator.
	Completer *Person `json:"completer,omitempty"`
	// CanMove, CanArchiveOrTrash and CanSharePublicly say what the current
	// user can do from this recording's menu in Basecamp. Basecamp reports
	// them only from the endpoints that ask for them (this resource's own
	// reads), so nil means "not reported", not "no".
	CanMove           *bool `json:"can_move,omitempty"`
	CanArchiveOrTrash *bool `json:"can_archive_or_trash,omitempty"`
	CanSharePublicly  *bool `json:"can_share_publicly,omitempty"`
	// RepetitionSchedule is how the to-do repeats, as Basecamp reports it, or
	// nil when it does not repeat. It is read-only: write a schedule with
	// RepetitionScheduleAttributes on create, Replace, Update or Edit.
	RepetitionSchedule *RecurrenceSchedule `json:"repetition_schedule,omitempty"`
}

// RecordingCompletion is who completed a to-do, card or subtask, and when.
type RecordingCompletion struct {
	CreatedAt time.Time `json:"created_at"`
	Creator   *Person   `json:"creator"`
}

// Person represents a Basecamp user or system actor.
// For system actors (personable_type "LocalPerson"), ID is 0. SystemLabel
// holds the original non-numeric identifier (e.g. "basecamp") when the
// response is processed through the normalize pass (notifications and gauges
// route through normalizeEmbeddedPeopleJSON, which also coerces string-valued
// creator/participants ids that lack personable_type so they decode into
// Person.ID). Endpoints that decode through the generated parser lose the
// label — use PersonableType == "LocalPerson" as the authoritative
// discriminator.
type Person struct {
	ID             int64  `json:"id"`
	SystemLabel    string `json:"system_label,omitempty"`
	AttachableSGID string `json:"attachable_sgid,omitempty"`
	Name           string `json:"name"`
	EmailAddress   string `json:"email_address,omitempty"`
	PersonableType string `json:"personable_type,omitempty"`
	Title          string `json:"title,omitempty"`
	Bio            string `json:"bio,omitempty"`
	// Tagline is the BC5-added alias of Bio. BC3 emits both keys with identical
	// content; older BC4 responses may omit `tagline`. Prefer `Bio` for
	// cross-version reads. Surfaced as a separate wrapper field per spec note.
	Tagline   string `json:"tagline,omitempty"`
	Location  string `json:"location,omitempty"`
	CreatedAt string `json:"created_at,omitempty"`
	UpdatedAt string `json:"updated_at,omitempty"`
	Admin     bool   `json:"admin,omitempty"`
	Owner     bool   `json:"owner,omitempty"`
	// Client is a pointer so a person known not to be a client keeps
	// "client": false when marshaled, and a response that left the field out
	// stays unknown (nil) rather than reading as false.
	Client              *bool          `json:"client,omitempty"`
	Employee            bool           `json:"employee,omitempty"`
	TimeZone            string         `json:"time_zone,omitempty"`
	AvatarURL           string         `json:"avatar_url,omitempty"`
	CanPing             bool           `json:"can_ping,omitempty"`
	CanAccessHillCharts bool           `json:"can_access_hill_charts,omitempty"`
	CanAccessTimesheet  bool           `json:"can_access_timesheet,omitempty"`
	Company             *PersonCompany `json:"company,omitempty"`
	CanManageProjects   bool           `json:"can_manage_projects,omitempty"`
	CanManagePeople     bool           `json:"can_manage_people,omitempty"`
	// TombstonedAt is when the person was removed from the account, empty for
	// anyone who hasn't been.
	TombstonedAt string `json:"tombstoned_at,omitempty"`
	// OutOfOffice is the person's dates away, sent only on the days they are out
	// of office. Nil doesn't mean the person is in: some responses carry an
	// abbreviated person, which never has it.
	OutOfOffice *PersonOutOfOffice `json:"out_of_office,omitempty"`
	// Boss is the person a personal agent works for. Nil for everyone else.
	Boss *PersonBoss `json:"boss,omitempty"`
}

// PersonBoss is the person a personal agent works for. Basecamp shows their face
// on the agent's avatar.
type PersonBoss struct {
	ID   int64  `json:"id"`
	Name string `json:"name"`
}

// PersonOutOfOffice is the days a person is away, as short display strings
// ("Sep 01") with no year. They are not ISO 8601 dates: show them as they are.
// PeopleService.GetOutOfOffice answers ISO 8601, but only for yourself or
// someone whose dates you may edit; for anyone else it is a 403.
type PersonOutOfOffice struct {
	// StartDate is the first day away.
	StartDate string `json:"start_date,omitempty"`
	// EndDate is the last day away.
	EndDate string `json:"end_date,omitempty"`
	// BackOnDate is the first day back, the day after EndDate.
	BackOnDate string `json:"back_on_date,omitempty"`
}

// PersonCompany represents a company associated with a person.
type PersonCompany struct {
	ID   int64  `json:"id"`
	Name string `json:"name"`
}

// Parent represents the parent object of a todo.
type Parent struct {
	ID     int64         `json:"id"`
	Title  string        `json:"title"`
	Type   RecordingType `json:"type"`
	URL    string        `json:"url"`
	AppURL string        `json:"app_url"`
	// Bucket is optional project context: nil for a recording's parent reference
	// (same bucket as the recording), populated when a boost feed embeds the
	// boosted recording (my/boosts).
	Bucket *Bucket `json:"bucket,omitempty"`
}

// Bucket represents the project (bucket) containing a recording. AppURL is
// the project's page on the web: empty in an answer cached before Basecamp sent
// one, from an older server, and on a bucket that only heads a list, such as a
// group of to-dos.
// A timeline event's bucket carries URL and AppURL instead of Type.
type Bucket struct {
	ID     int64  `json:"id"`
	Name   string `json:"name"`
	Type   string `json:"type"`
	URL    string `json:"url,omitempty"`
	AppURL string `json:"app_url,omitempty"`
}

// RichTextAttachment is the structured metadata for a downloadable file
// embedded in a rich text attribute. The API pairs every rich text field
// with a corresponding attachments array named after it — a Todo's
// Description is accompanied by DescriptionAttachments. Mentions, remote
// images, and opengraph embeds are excluded; only downloadable files appear.
//
// The nine non-dimension fields are always emitted by the API and carry no
// omitempty so re-encoding preserves them verbatim. Width and Height are
// pixel dimensions present as keys on every attachment but null for
// non-image blobs; they are *int32 without omitempty so a nil dimension
// re-encodes as an explicit "width": null rather than being dropped,
// faithfully round-tripping the wire shape. The BC3 API may serialize the
// dimensions float-spelled (1024.0); UnmarshalJSON decodes those via
// types.FlexInt. The schema marks these nullable, so every SDK types the
// nullable value statically — see SPEC.md §10 Type Fidelity for the matrix.
type RichTextAttachment struct {
	ID           int64  `json:"id"`
	SGID         string `json:"sgid"`
	Filename     string `json:"filename"`
	ContentType  string `json:"content_type"`
	ByteSize     int64  `json:"byte_size"`
	DownloadURL  string `json:"download_url"`
	Width        *int32 `json:"width"`
	Height       *int32 `json:"height"`
	Previewable  bool   `json:"previewable"`
	PreviewURL   string `json:"preview_url"`
	ThumbnailURL string `json:"thumbnail_url"`
	// Caption is the caption written under the file, nil when it has none.
	Caption *string `json:"caption"`
}

// UnmarshalJSON decodes a RichTextAttachment from JSON, delegating through
// the generated type (which uses types.FlexInt for the pixel dimensions) so
// the public struct decodes the BC3 API's float-encoded integers (1024.0)
// and null dimensions directly. Mirrors Upload.UnmarshalJSON. Because Todo
// has no custom UnmarshalJSON, its embedded DescriptionAttachments elements
// invoke this automatically.
func (a *RichTextAttachment) UnmarshalJSON(data []byte) error {
	var ga generated.RichTextAttachment
	if err := json.Unmarshal(data, &ga); err != nil {
		return err
	}
	*a = richTextAttachmentFromGenerated(ga)
	return nil
}

// TodoListOptions specifies options for listing todos.
type TodoListOptions struct {
	// Status filters by recording lifecycle: "archived" or "trashed".
	// Omit for the API default — incomplete todos with status inherited
	// from the parent list. Unsupported values are rejected at the wrapper
	// boundary (the BC3 server silently coerces them to nil, so we fail
	// fast to surface bugs instead of returning unexpectedly-default
	// results).
	Status string

	// Completed, when true, returns only completed todos.
	// May be combined with Status (e.g. Status="archived", Completed=true
	// to list archived completed todos).
	Completed bool

	// Limit is the maximum number of todos to return.
	// If 0, uses DefaultTodoLimit (100). Use -1 for unlimited.
	Limit int

	// Page, if positive, fetches only that page and disables auto-pagination:
	// exactly one request, no Link rel="next" follow (SPEC §8). A positive
	// Limit still trims that page; the per-operation default limit does not
	// apply to it. Use 0 to paginate through all results up to Limit.
	Page int
}

// TodoListResult contains the results from listing todos.
type TodoListResult struct {
	// Todos is the list of todos returned.
	Todos []Todo `json:"todos"`
	// Meta contains pagination metadata (total count, etc.).
	Meta ListMeta `json:"meta"`
}

// CreateTodoRequest specifies the parameters for creating a todo.
type CreateTodoRequest struct {
	// Content is the todo text (required).
	Content string `json:"content"`
	// Description is an optional extended description (can include HTML).
	Description string `json:"description,omitempty"`
	// AssigneeIDs is a list of person IDs to assign this todo to.
	AssigneeIDs []int64 `json:"assignee_ids,omitempty"`
	// CompletionSubscriberIDs is a list of person IDs to notify on completion.
	CompletionSubscriberIDs []int64 `json:"completion_subscriber_ids,omitempty"`
	// Notify when true, will notify assignees.
	Notify bool `json:"notify,omitempty"`
	// DueOn is the due date in ISO 8601 format (YYYY-MM-DD).
	DueOn string `json:"due_on,omitempty"`
	// StartsOn is the start date in ISO 8601 format (YYYY-MM-DD).
	StartsOn string `json:"starts_on,omitempty"`
	// RepetitionScheduleAttributes makes the to-do repeat (optional). nil
	// creates a to-do that does not repeat.
	RepetitionScheduleAttributes *TodoRepetitionScheduleAttributes `json:"repetition_schedule_attributes,omitempty"`
}

// TodoRepetitionScheduleAttributes is how a to-do repeats, as written on
// create, Replace, Update and Edit. Basecamp derives the start date and time
// of day from the to-do's dates, and the days for every frequency but
// every_day and a custom_month without a WeekInstance, which take them from
// Schedule.Days. What it derives reads back in Todo.RepetitionSchedule rather
// than being written here.
type TodoRepetitionScheduleAttributes struct {
	// Schedule is the repetition pattern (required).
	Schedule TodoRepetitionPattern `json:"schedule"`
	// RepeatsUntil is the last date the to-do can repeat on, YYYY-MM-DD.
	// Empty repeats indefinitely. Reads back as RepetitionSchedule.EndDate.
	RepeatsUntil string `json:"repeats_until,omitempty"`
}

// TodoRepetitionPattern is the pattern of a to-do's repetition.
type TodoRepetitionPattern struct {
	// Frequency is how often the to-do repeats. RecurrenceFrequency is an open
	// enum: the blank value "" stops a repeating to-do, and is sent as
	// {"frequency":""}, never omitted.
	Frequency RecurrenceFrequency `json:"frequency"`
	// Days, for RecurrenceFrequencyCustomMonth without a WeekInstance (and
	// required there), is the one day of the month it repeats on, 1-31; for
	// RecurrenceFrequencyEveryDay, the weekdays (0 Sunday to 6) it repeats on.
	// Basecamp sets the days itself for the weekly frequencies, every_month,
	// every_day_of_month and a custom_month with a WeekInstance. nil omits it.
	Days []int `json:"days,omitempty"`
	// WeekInstance, for RecurrenceFrequencyEveryMonth (1 when omitted) and
	// RecurrenceFrequencyCustomMonth, is the week of the month (1-4, or -1 for
	// the last) to repeat on the start date's weekday.
	WeekInstance *int `json:"week_instance,omitempty"`
	// WeekInterval, for RecurrenceFrequencyCustomWeek and required there,
	// repeats every 2-12 weeks.
	WeekInterval *int `json:"week_interval,omitempty"`
	// MonthInterval, for RecurrenceFrequencyCustomMonth and required there,
	// repeats every 2-12 months.
	MonthInterval *int `json:"month_interval,omitempty"`
}

// toGenerated converts the attributes to the generated request member,
// verbatim: Basecamp, not the SDK, judges the pattern, and the blank stop
// frequency passes through. nil converts to nil (the member is omitted).
func (a *TodoRepetitionScheduleAttributes) toGenerated() (*generated.TodoRepetitionScheduleAttributes, error) {
	if a == nil {
		return nil, nil
	}
	p := a.Schedule
	weekInstance, err := todoRepetitionInt32("week_instance", p.WeekInstance)
	if err != nil {
		return nil, err
	}
	weekInterval, err := todoRepetitionInt32("week_interval", p.WeekInterval)
	if err != nil {
		return nil, err
	}
	monthInterval, err := todoRepetitionInt32("month_interval", p.MonthInterval)
	if err != nil {
		return nil, err
	}
	ga := &generated.TodoRepetitionScheduleAttributes{
		Schedule: generated.TodoRepetitionPattern{
			Frequency:     p.Frequency,
			WeekInstance:  weekInstance,
			WeekInterval:  weekInterval,
			MonthInterval: monthInterval,
		},
	}
	if p.Days != nil {
		days := make([]int32, 0, len(p.Days))
		for _, day := range p.Days {
			d, err := todoRepetitionInt32("days", &day)
			if err != nil {
				return nil, err
			}
			days = append(days, *d)
		}
		ga.Schedule.Days = &days
	}
	if a.RepeatsUntil != "" {
		d, err := types.ParseDate(a.RepeatsUntil)
		if err != nil {
			return nil, ErrUsage("todo repeats_until must be in YYYY-MM-DD format")
		}
		ga.RepeatsUntil = &d
	}
	return ga, nil
}

// todoRepetitionInt32 narrows an optional pattern number to the wire's int32,
// refusing one that does not fit rather than wrapping it.
func todoRepetitionInt32(name string, v *int) (*int32, error) {
	if v == nil {
		return nil, nil
	}
	if *v < math.MinInt32 || *v > math.MaxInt32 {
		return nil, ErrUsage(fmt.Sprintf("todo repetition %s is out of range", name))
	}
	return ptr(int32(*v)), nil // #nosec G115 -- bounds checked above
}

// UpdateTodoRequest specifies the fields to set when updating a todo.
// Update sends only the fields set here; a zero-value field is left off the
// wire, and Basecamp keeps it as it is (see TodosService.Update). "" is the
// unset marker for the strings and dates, so a clear is spelled with its
// Clear flag.
type UpdateTodoRequest struct {
	// Content is the todo text. It can't be cleared: Basecamp requires it.
	Content string `json:"content,omitempty"`
	// Description is an optional extended description (can include HTML).
	// Left empty, it is not sent, and the current description is kept. To
	// clear it, use ClearDescription.
	Description string `json:"description,omitempty"`
	// AssigneeIDs is a list of person IDs to assign this todo to.
	// A non-nil empty slice clears assignees; nil leaves them untouched.
	AssigneeIDs []int64 `json:"assignee_ids,omitempty"`
	// CompletionSubscriberIDs is a list of person IDs to notify on completion.
	// A non-nil empty slice clears subscribers; nil leaves them untouched.
	CompletionSubscriberIDs []int64 `json:"completion_subscriber_ids,omitempty"`
	// Notify when true, will notify assignees.
	Notify bool `json:"notify,omitempty"`
	// DueOn is the due date in ISO 8601 format (YYYY-MM-DD). Left empty, it is
	// not sent, and the current due date is kept. To clear it, use ClearDueOn.
	DueOn string `json:"due_on,omitempty"`
	// StartsOn is the start date in ISO 8601 format (YYYY-MM-DD). Left empty,
	// it is not sent, and the current start date is kept. To clear it, use
	// ClearStartsOn.
	StartsOn string `json:"starts_on,omitempty"`
	// RepetitionScheduleAttributes sets how the to-do repeats. It is sent only
	// when non-nil, so nil keeps a repeating to-do's current schedule. A
	// schedule whose Frequency is "" stops the to-do repeating.
	RepetitionScheduleAttributes *TodoRepetitionScheduleAttributes `json:"repetition_schedule_attributes,omitempty"`
	// ClearDescription clears the description: it goes on the wire as "". It
	// wins over Description when both are set. A control flag, not a wire
	// field, so it is never marshaled directly.
	ClearDescription bool `json:"-"`
	// ClearDueOn clears the due date: it goes on the wire as "", and Basecamp
	// clears the start date with it. It wins over DueOn when both are set. A
	// control flag, not a wire field.
	ClearDueOn bool `json:"-"`
	// ClearStartsOn clears the start date: it goes on the wire as "", and the
	// due date is kept. It wins over StartsOn when both are set. A control
	// flag, not a wire field.
	ClearStartsOn bool `json:"-"`
}

// ReplaceTodoRequest specifies the new complete representation of a todo
// for TodosService.Replace. Unset fields are sent cleared, except the
// repetition schedule: Basecamp keeps a schedule the request leaves out.
type ReplaceTodoRequest struct {
	// Content is the todo text (required).
	Content string `json:"content"`
	// Description is an optional extended description (can include HTML).
	Description string `json:"description,omitempty"`
	// AssigneeIDs is a list of person IDs to assign this todo to.
	AssigneeIDs []int64 `json:"assignee_ids,omitempty"`
	// CompletionSubscriberIDs is a list of person IDs to notify on completion.
	CompletionSubscriberIDs []int64 `json:"completion_subscriber_ids,omitempty"`
	// Notify when true, will notify assignees.
	Notify bool `json:"notify,omitempty"`
	// DueOn is the due date in ISO 8601 format (YYYY-MM-DD).
	DueOn string `json:"due_on,omitempty"`
	// StartsOn is the start date in ISO 8601 format (YYYY-MM-DD).
	StartsOn string `json:"starts_on,omitempty"`
	// RepetitionScheduleAttributes sets how the to-do repeats. nil leaves it
	// out, and Basecamp keeps the current schedule. A schedule whose Frequency
	// is "" stops the to-do repeating.
	RepetitionScheduleAttributes *TodoRepetitionScheduleAttributes `json:"repetition_schedule_attributes,omitempty"`
}

// TodoFields is a todo's writable state, handed to the TodosService.Edit
// callback. Each state field is read through its getter, seeded from the GET,
// and written through its setter. Edit sends exactly the fields fn set
// (SPEC.md §5, Partial Updates): a setter call is a write even when it sets the
// value the getter returned, because the read can lag the server, and a field
// fn never set is left off the wire, so Basecamp keeps it. Clearing a field
// means setting it empty ("" for strings and dates, an empty slice for ID
// lists).
//
// Notify and RepetitionScheduleAttributes are directives, not state: never
// seeded from the todo, sent only when set.
type TodoFields struct {
	content                 string
	description             string
	assigneeIDs             []int64
	completionSubscriberIDs []int64
	dueOn                   string
	startsOn                string
	set                     todoFieldSet

	// Notify, when true, asks the server to notify assignees about this
	// write. It is sent only beside a field fn set: on its own it sends
	// nothing.
	Notify bool
	// RepetitionScheduleAttributes is write-only: it is never populated from
	// the current todo (Todo.RepetitionSchedule is the read shape) and is
	// sent only when set, so leaving it nil keeps a repeating to-do's
	// schedule. Setting it is a write, like a setter call. A schedule whose
	// Frequency is "" stops the to-do repeating.
	RepetitionScheduleAttributes *TodoRepetitionScheduleAttributes
}

// todoFieldSet records which of TodoFields' state fields fn set.
type todoFieldSet struct {
	content, description, assigneeIDs, completionSubscriberIDs, dueOn, startsOn bool
}

// Content returns the todo text as read, or as last set.
func (f *TodoFields) Content() string { return f.content }

// SetContent sets the todo text and marks it for the wire. The server
// rejects an empty one.
func (f *TodoFields) SetContent(content string) { f.content, f.set.content = content, true }

// Description returns the extended description (HTML) as read, or as last set.
func (f *TodoFields) Description() string { return f.description }

// SetDescription sets the extended description (HTML) and marks it for the
// wire. "" clears it.
func (f *TodoFields) SetDescription(description string) {
	f.description, f.set.description = description, true
}

// AssigneeIDs returns the assigned person IDs as read, or as last set, as a
// copy: changing the returned slice changes nothing; SetAssigneeIDs does.
func (f *TodoFields) AssigneeIDs() []int64 { return slices.Clone(f.assigneeIDs) }

// SetAssigneeIDs replaces the assignees and marks them for the wire. An empty
// (or nil) slice removes everyone: it is sent as [].
func (f *TodoFields) SetAssigneeIDs(ids []int64) {
	f.assigneeIDs, f.set.assigneeIDs = slices.Clone(ids), true
}

// CompletionSubscriberIDs returns the IDs of the people notified on
// completion as read, or as last set, as a copy.
func (f *TodoFields) CompletionSubscriberIDs() []int64 {
	return slices.Clone(f.completionSubscriberIDs)
}

// SetCompletionSubscriberIDs replaces the people notified on completion and
// marks them for the wire. An empty (or nil) slice removes everyone: it is
// sent as [].
func (f *TodoFields) SetCompletionSubscriberIDs(ids []int64) {
	f.completionSubscriberIDs, f.set.completionSubscriberIDs = slices.Clone(ids), true
}

// DueOn returns the due date (YYYY-MM-DD) as read, or as last set; "" when
// there is none.
func (f *TodoFields) DueOn() string { return f.dueOn }

// SetDueOn sets the due date (YYYY-MM-DD) and marks it for the wire. ""
// clears it, and Basecamp clears the start date with it.
func (f *TodoFields) SetDueOn(dueOn string) { f.dueOn, f.set.dueOn = dueOn, true }

// StartsOn returns the start date (YYYY-MM-DD) as read, or as last set; ""
// when there is none. A start date read without a due date is a legacy row
// Basecamp drops on its next save, so it reads as "".
func (f *TodoFields) StartsOn() string { return f.startsOn }

// SetStartsOn sets the start date (YYYY-MM-DD) and marks it for the wire. ""
// clears it. On a to-do with no due date, Basecamp makes it the due date too.
func (f *TodoFields) SetStartsOn(startsOn string) { f.startsOn, f.set.startsOn = startsOn, true }

// edited reports whether fn set anything that makes a write: a state field,
// or a repetition schedule. Notify alone does not.
func (f *TodoFields) edited() bool {
	return f.set != todoFieldSet{} || f.RepetitionScheduleAttributes != nil
}

// fieldsFromTodo seeds the writable state from a fetched todo.
func fieldsFromTodo(t *Todo) *TodoFields {
	f := &TodoFields{
		content:                 t.Content,
		description:             t.Description,
		assigneeIDs:             make([]int64, 0, len(t.Assignees)),
		completionSubscriberIDs: make([]int64, 0, len(t.CompletionSubscribers)),
		dueOn:                   t.DueOn,
	}
	// A start date with no due date is a legacy row Basecamp heals on its
	// next save by dropping the start date (bc3 Todo), so it reads as no
	// start date.
	if t.DueOn != "" {
		f.startsOn = t.StartsOn
	}
	for _, p := range t.Assignees {
		f.assigneeIDs = append(f.assigneeIDs, p.ID)
	}
	for _, p := range t.CompletionSubscribers {
		f.completionSubscriberIDs = append(f.completionSubscriberIDs, p.ID)
	}
	return f
}

// partialBody renders exactly the fields fn set, with Notify only when true
// and the repetition schedule only when set.
func (f *TodoFields) partialBody() (io.Reader, error) {
	var body generated.ReplaceTodoPartialRequestContent
	if f.set.content {
		body.Content = &f.content
	}
	if f.set.description {
		body.Description = &f.description
	}
	if f.set.assigneeIDs {
		ids := nonNilIDs(f.assigneeIDs)
		body.AssigneeIds = &ids
	}
	if f.set.completionSubscriberIDs {
		ids := nonNilIDs(f.completionSubscriberIDs)
		body.CompletionSubscriberIds = &ids
	}
	if f.Notify {
		body.Notify = Ptr(true)
	}
	repetition, err := f.RepetitionScheduleAttributes.toGenerated()
	if err != nil {
		return nil, err
	}
	body.RepetitionScheduleAttributes = repetition
	var clears []string
	for _, date := range []struct {
		name string
		set  bool
		val  string
		dst  **types.Date
	}{
		{"due_on", f.set.dueOn, f.dueOn, &body.DueOn},
		{"starts_on", f.set.startsOn, f.startsOn, &body.StartsOn},
	} {
		switch {
		case !date.set:
		case date.val == "":
			clears = append(clears, date.name)
		default:
			d, parseErr := types.ParseDate(date.val)
			if parseErr != nil {
				return nil, ErrUsage("todo " + date.name + " must be in YYYY-MM-DD format")
			}
			*date.dst = &d
		}
	}
	return todoPartialBody(body, clears)
}

// todoPartialBody marshals a partial ReplaceTodo body, adding a "" for each
// date in clears. A *types.Date cannot spell "", so a date clear is the one
// thing the generated partial type cannot carry, and only then does the body
// go through a map (the SPEC §18 rule 1 date carve-out, see marshalBody).
func todoPartialBody(body generated.ReplaceTodoPartialRequestContent, clears []string) (io.Reader, error) {
	encoded, err := json.Marshal(body)
	if err != nil {
		return nil, fmt.Errorf("failed to marshal request body: %w", err)
	}
	if len(clears) == 0 {
		return bytes.NewReader(encoded), nil
	}
	// Raw messages, not decoded values, so the ids keep their int64 precision.
	fields := map[string]json.RawMessage{}
	if err := json.Unmarshal(encoded, &fields); err != nil {
		return nil, fmt.Errorf("failed to marshal request body: %w", err)
	}
	m := make(map[string]any)
	for k, v := range fields {
		m[k] = v
	}
	for _, date := range clears {
		m[date] = ""
	}
	return marshalBody(m)
}

// TodosService handles todo operations.
type TodosService struct {
	client *AccountClient
}

// NewTodosService creates a new TodosService.
func NewTodosService(client *AccountClient) *TodosService {
	return &TodosService{client: client}
}

// List returns todos in a todolist.
//
// By default, returns up to 100 todos. Use Limit: -1 for unlimited.
//
// Pagination options:
//   - Limit: maximum number of todos to return (0 = 100, -1 = unlimited)
//   - Page: if positive, fetches only that page and disables auto-pagination
//
// The returned TodoListResult includes pagination metadata (TotalCount from
// X-Total-Count header) when available.
func (s *TodosService) List(ctx context.Context, todolistID int64, opts *TodoListOptions) (result *TodoListResult, err error) {
	op := OperationInfo{
		Service: "Todos", Operation: "List",
		ResourceType: "todo", IsMutation: false,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	return s.listTodos(ctx, opts, s.fetchList(todolistID))
}

// ListPage returns one page of what List walks: exactly one request, that
// page's items, and a continuation for the page after it (SPEC §8 "Single-Page
// Reads").
//
// An empty continuation reads the first page: List's first request, with this
// call's filters, where a positive page starts at that page (0 or negative pins
// none). A non-empty continuation (a previous Page.Next) wins: it is sent
// verbatim with its own query, and this call's filters and page are ignored. No
// item cap (Limit or a per-operation default) applies. A continuation that is
// not an absolute URL on the client's base-URL origin, or whose path is not the
// one this call's arguments build, fails with a usage error before any request.
func (s *TodosService) ListPage(ctx context.Context, todolistID int64, opts *TodoListOptions, continuation string) (result *Page[Todo], err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, OperationInfo{
		Service: "Todos", Operation: "List",
		ResourceType: "todo", IsMutation: false,
	})
	if err != nil {
		return nil, err
	}
	defer done(&err)
	return s.listTodosPage(ctx, opts, continuation, s.fetchList(todolistID))
}

// ListInTodoset returns the to-dos directly under a project's to-do set,
// outside any to-do list (loose to-dos). Like CreateInTodoset, the endpoint
// exists only project-scoped. It takes the same options as List and pages the
// same way.
func (s *TodosService) ListInTodoset(ctx context.Context, projectID, todosetID int64, opts *TodoListOptions) (result *TodoListResult, err error) {
	op := listInTodosetOperation(projectID, todosetID)
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	return s.listTodos(ctx, opts, s.fetchInTodoset(projectID, todosetID))
}

// ListInTodosetPage returns one page of what ListInTodoset walks, as ListPage
// does for List (SPEC §8 "Single-Page Reads"): an empty continuation reads the
// first page with this call's filters; a non-empty one wins, is sent verbatim,
// and must be on the client's base-URL origin and on the path this call's
// project and to-do set build. No item cap applies.
func (s *TodosService) ListInTodosetPage(ctx context.Context, projectID, todosetID int64, opts *TodoListOptions, continuation string) (result *Page[Todo], err error) {
	ctx, done, err := s.client.parent.beginOperation(ctx, listInTodosetOperation(projectID, todosetID))
	if err != nil {
		return nil, err
	}
	defer done(&err)
	return s.listTodosPage(ctx, opts, continuation, s.fetchInTodoset(projectID, todosetID))
}

func listInTodosetOperation(projectID, todosetID int64) OperationInfo {
	return OperationInfo{
		Service: "Todos", Operation: "ListInTodoset",
		ResourceType: "todo", IsMutation: false, ProjectID: projectID, ResourceID: todosetID,
	}
}

// todosFetch sends one to-do listing's first request (ListTodos or
// ListTodosetTodos) with the query both operations share, spelled as
// ListTodosParams.
type todosFetch func(ctx context.Context, params *generated.ListTodosParams) (*http.Response, []byte, *[]generated.Todo, error)

func (s *TodosService) fetchList(todolistID int64) todosFetch {
	return func(ctx context.Context, params *generated.ListTodosParams) (*http.Response, []byte, *[]generated.Todo, error) {
		resp, err := s.client.parent.gen.ListTodosWithResponse(ctx, s.client.accountID, todolistID, params)
		if err != nil {
			return nil, nil, nil, err
		}
		return resp.HTTPResponse, resp.Body, resp.JSON200, nil
	}
}

func (s *TodosService) fetchInTodoset(projectID, todosetID int64) todosFetch {
	return func(ctx context.Context, params *generated.ListTodosParams) (*http.Response, []byte, *[]generated.Todo, error) {
		var setParams *generated.ListTodosetTodosParams
		if params != nil {
			setParams = &generated.ListTodosetTodosParams{Status: params.Status, Completed: params.Completed, Page: params.Page}
		}
		resp, err := s.client.parent.gen.ListTodosetTodosWithResponse(ctx, s.client.accountID, projectID, todosetID, setParams)
		if err != nil {
			return nil, nil, nil, err
		}
		return resp.HTTPResponse, resp.Body, resp.JSON200, nil
	}
}

// listTodos is List and ListInTodoset after their hooks: it sends the first
// request their page siblings share and follows Link pagination up to the
// limit.
func (s *TodosService) listTodos(ctx context.Context, opts *TodoListOptions, fetch todosFetch) (*TodoListResult, error) {
	// First page: the same request the page sibling sends.
	//nolint:bodyclose // listFirst returns a generated *WithResponse result's response, whose body its parser has already read and closed.
	httpResp, firstPage, err := s.listFirst(ctx, opts, fetch)
	if err != nil {
		return nil, err
	}

	// Capture total count from X-Total-Count header (first page only)
	totalCount := parseTotalCount(httpResp)

	// Parse first page
	todos := convertAll(firstPage, todoFromGenerated)

	// Handle single page fetch (--page flag)
	if opts != nil && opts.Page > 0 {
		keep, truncated := pageCap(len(todos), opts.Limit, httpResp)
		return &TodoListResult{Todos: todos[:keep], Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
	}

	// Determine limit: 0 = default (100), -1 = unlimited, >0 = specific limit
	limit := DefaultTodoLimit
	if opts != nil {
		if opts.Limit < 0 {
			limit = 0 // unlimited
		} else if opts.Limit > 0 {
			limit = opts.Limit
		}
	}

	// Check if we already have enough items
	if limit > 0 && len(todos) >= limit {
		return &TodoListResult{Todos: todos[:limit], Meta: ListMeta{TotalCount: totalCount, Truncated: isFirstPageTruncated(httpResp, len(todos), limit)}}, nil
	}

	// Follow pagination via Link headers (uses absolute URLs from API, no path construction)
	rawMore, truncated, err := s.client.parent.followPagination(ctx, httpResp, len(todos), limit)
	if err != nil {
		return nil, err
	}

	// Parse additional pages
	for _, raw := range rawMore {
		var gt generated.Todo
		if err := json.Unmarshal(raw, &gt); err != nil {
			return nil, fmt.Errorf("failed to parse todo: %w", err)
		}
		todos = append(todos, todoFromGenerated(gt))
	}

	return &TodoListResult{Todos: todos, Meta: ListMeta{TotalCount: totalCount, Truncated: truncated}}, nil
}

// listTodosPage is ListPage and ListInTodosetPage after their hooks.
func (s *TodosService) listTodosPage(ctx context.Context, opts *TodoListOptions, continuation string, fetch todosFetch) (*Page[Todo], error) {
	return readPage(ctx, s.client.parent, continuation, func(ctx context.Context) (*http.Response, []Todo, error) {
		httpResp, firstPage, err := s.listFirst(ctx, opts, fetch)
		if err != nil {
			return nil, nil, err
		}
		return httpResp, convertAll(firstPage, todoFromGenerated), nil
	}, decodeList(todoFromGenerated))
}

// listFirst sends the first request a to-do listing's walk and page sibling
// share, through fetch, and checks its status.
func (s *TodosService) listFirst(ctx context.Context, opts *TodoListOptions, fetch todosFetch) (*http.Response, *[]generated.Todo, error) {
	var err error
	if opts != nil && opts.Status != "" && opts.Status != "archived" && opts.Status != "trashed" && !probingPath(ctx) {
		err = ErrUsage(fmt.Sprintf("todo list status must be empty, %q, or %q (got %q)", "archived", "trashed", opts.Status))
		return nil, nil, err
	}

	// Build params for generated client. Status and Completed are orthogonal
	// upstream: Status filters by recording lifecycle (archived/trashed),
	// Completed=true narrows to completed todos, and they may be combined.
	var params *generated.ListTodosParams
	if opts != nil && (opts.Status != "" || opts.Completed || opts.Page > 0) {
		params = &generated.ListTodosParams{Status: omitzero(opts.Status), Completed: omitzero(opts.Completed)}
		if opts.Page > 0 {
			var page *int32
			if page, err = pageParam(ctx, opts.Page); err != nil {
				return nil, nil, err
			}
			params.Page = page
		}
	}

	// Call generated client for first page (spec-conformant - no manual path construction)
	//nolint:bodyclose // fetch returns a generated *WithResponse result, whose parser has already read and closed the body.
	httpResp, body, firstPage, err := fetch(ctx, params)
	if err != nil {
		return nil, nil, err
	}
	if err = checkResponse(httpResp, body); err != nil {
		return nil, nil, err
	}
	return httpResp, firstPage, nil
}

// Get returns a todo by ID.
func (s *TodosService) Get(ctx context.Context, todoID int64) (result *Todo, err error) {
	op := OperationInfo{
		Service: "Todos", Operation: "Get",
		ResourceType: "todo", IsMutation: false,
		ResourceID: todoID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.GetTodoWithResponse(ctx, s.client.accountID, todoID)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	if resp.JSON200 == nil {
		err = fmt.Errorf("unexpected empty response")
		return nil, err
	}

	todo := todoFromGenerated(*resp.JSON200)
	return &todo, nil
}

// Create creates a new todo in a todolist.
// Returns the created todo.
func (s *TodosService) Create(ctx context.Context, todolistID int64, req *CreateTodoRequest) (result *Todo, err error) {
	op := OperationInfo{
		Service: "Todos", Operation: "Create",
		ResourceType: "todo", IsMutation: true,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if req.Content == "" {
		err = ErrUsage("todo content is required")
		return nil, err
	}

	body := generated.CreateTodoJSONRequestBody{
		Content:     req.Content,
		Description: omitzero(req.Description),
		Notify:      &req.Notify,
	}
	// nil means "not addressed" (omitted); a non-nil empty slice is an explicit
	// empty list and must reach the wire.
	if req.AssigneeIDs != nil {
		body.AssigneeIds = &req.AssigneeIDs
	}
	// nil means "not addressed" (omitted); a non-nil empty slice is an explicit
	// empty list and must reach the wire.
	if req.CompletionSubscriberIDs != nil {
		body.CompletionSubscriberIds = &req.CompletionSubscriberIDs
	}
	// Parse date strings to types.Date for the generated client
	if req.DueOn != "" {
		d, parseErr := types.ParseDate(req.DueOn)
		if parseErr != nil {
			err = ErrUsage("todo due_on must be in YYYY-MM-DD format")
			return nil, err
		}
		body.DueOn = &d
	}
	if req.StartsOn != "" {
		d, parseErr := types.ParseDate(req.StartsOn)
		if parseErr != nil {
			err = ErrUsage("todo starts_on must be in YYYY-MM-DD format")
			return nil, err
		}
		body.StartsOn = &d
	}

	if body.RepetitionScheduleAttributes, err = req.RepetitionScheduleAttributes.toGenerated(); err != nil {
		return nil, err
	}

	resp, err := s.client.parent.gen.CreateTodoWithResponse(ctx, s.client.accountID, todolistID, body)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}

	if resp.JSON201 == nil {
		err = fmt.Errorf("unexpected empty response")
		return nil, err
	}

	todo := todoFromGenerated(*resp.JSON201)
	return &todo, nil
}

// CreateInTodoset creates a to-do directly under a project's to-do set,
// outside any to-do list (a BC5 "loose to-do"). This form exists only
// project-scoped; find the to-do set id via Todosets().Get.
// Returns the created todo.
func (s *TodosService) CreateInTodoset(ctx context.Context, projectID, todosetID int64, req *CreateTodoRequest) (result *Todo, err error) {
	op := OperationInfo{
		Service: "Todos", Operation: "CreateInTodoset",
		ResourceType: "todo", IsMutation: true, ProjectID: projectID, ResourceID: todosetID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if req.Content == "" {
		err = ErrUsage("todo content is required")
		return nil, err
	}

	body := generated.CreateTodosetTodoJSONRequestBody{
		Content:     req.Content,
		Description: omitzero(req.Description),
		Notify:      &req.Notify,
	}
	// nil means "not addressed" (omitted); a non-nil empty slice is an explicit
	// empty list and must reach the wire.
	if req.AssigneeIDs != nil {
		body.AssigneeIds = &req.AssigneeIDs
	}
	// nil means "not addressed" (omitted); a non-nil empty slice is an explicit
	// empty list and must reach the wire.
	if req.CompletionSubscriberIDs != nil {
		body.CompletionSubscriberIds = &req.CompletionSubscriberIDs
	}
	if req.DueOn != "" {
		d, parseErr := types.ParseDate(req.DueOn)
		if parseErr != nil {
			err = ErrUsage("todo due_on must be in YYYY-MM-DD format")
			return nil, err
		}
		body.DueOn = &d
	}
	if req.StartsOn != "" {
		d, parseErr := types.ParseDate(req.StartsOn)
		if parseErr != nil {
			err = ErrUsage("todo starts_on must be in YYYY-MM-DD format")
			return nil, err
		}
		body.StartsOn = &d
	}

	if body.RepetitionScheduleAttributes, err = req.RepetitionScheduleAttributes.toGenerated(); err != nil {
		return nil, err
	}

	resp, err := s.client.parent.gen.CreateTodosetTodoWithResponse(ctx, s.client.accountID, projectID, todosetID, body)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}

	if resp.JSON201 == nil {
		err = fmt.Errorf("unexpected empty response")
		return nil, err
	}

	todo := todoFromGenerated(*resp.JSON201)
	return &todo, nil
}

// Update sets the fields the request sets, in one PUT of exactly those fields.
// No GET is issued: Basecamp keeps every field a to-do update leaves out
// (bc3#15113). A zero-value field is left out and so left as it is; a non-nil
// empty ID slice is sent as [] and clears that list. "" is the unset marker
// for the description and dates, so ClearDescription, ClearDueOn and
// ClearStartsOn clear them, sent as "" in the same PUT. Notify is sent only
// when true. A request that sets nothing is sent as an empty body.
//
// A repeating to-do keeps its schedule unless RepetitionScheduleAttributes is
// set; a schedule whose Frequency is "" stops the repetition.
//
// Basecamp settles the dates itself: a start date set on a to-do with no due
// date becomes its due date too, and clearing the due date clears the start
// date as well.
//
// Hooks observe one wire operation, Todos.Replace.
// Returns the updated todo.
func (s *TodosService) Update(ctx context.Context, todoID int64, req *UpdateTodoRequest) (*Todo, error) {
	return s.replaceTodo(ctx, todoID, func() (io.Reader, error) {
		if req == nil {
			return nil, ErrUsage("update request is required")
		}
		return req.partialBody()
	})
}

// partialBody renders exactly the fields the request sets, as the generated
// partial ReplaceTodo body. A date clear is the one member the generated type
// cannot spell, so it goes through todoPartialBody's clears, as Edit's does
// (the SPEC §18 rule 1 date carve-out).
func (req *UpdateTodoRequest) partialBody() (io.Reader, error) {
	body := generated.ReplaceTodoPartialRequestContent{
		Content:     omitzero(req.Content),
		Description: clearable(req.Description, req.ClearDescription),
	}
	if req.AssigneeIDs != nil {
		body.AssigneeIds = &req.AssigneeIDs
	}
	if req.CompletionSubscriberIDs != nil {
		body.CompletionSubscriberIds = &req.CompletionSubscriberIDs
	}
	if req.Notify {
		body.Notify = Ptr(true)
	}
	var clears []string
	for _, date := range []struct {
		name    string
		clearIt bool
		val     string
		dst     **types.Date
	}{
		{"due_on", req.ClearDueOn, req.DueOn, &body.DueOn},
		{"starts_on", req.ClearStartsOn, req.StartsOn, &body.StartsOn},
	} {
		switch {
		case date.clearIt:
			clears = append(clears, date.name)
		case date.val == "":
		default:
			d, err := types.ParseDate(date.val)
			if err != nil {
				return nil, ErrUsage("todo " + date.name + " must be in YYYY-MM-DD format")
			}
			*date.dst = &d
		}
	}
	repetition, err := req.RepetitionScheduleAttributes.toGenerated()
	if err != nil {
		return nil, err
	}
	body.RepetitionScheduleAttributes = repetition
	return todoPartialBody(body, clears)
}

// Edit applies a closure to a todo: it GETs the current todo, hands fn its
// writable state, and PUTs exactly the fields fn set (SPEC.md §5, Partial
// Updates). A field fn set is sent even when it set the value it read; a field
// it never set is left out, and Basecamp keeps it, so a change someone else
// makes to it between the GET and the PUT stands. If fn sets no field (Notify
// alone is not one), Edit sends no PUT and returns the todo it read. If fn
// returns an error, the edit aborts and nothing is written.
//
// Basecamp settles the dates: clearing the due date clears the start date
// too, and a start date set on a to-do with no due date becomes its due date
// as well. A repeating to-do keeps its schedule unless fn sets
// RepetitionScheduleAttributes; a schedule whose Frequency is "" stops it.
//
// Hooks observe the wire operations (Todos.Get, then Todos.Replace when
// something is sent), not a synthetic composite.
// Returns the updated todo.
func (s *TodosService) Edit(ctx context.Context, todoID int64, fn func(*TodoFields) error) (*Todo, error) {
	if fn == nil {
		return nil, ErrUsage("edit function is required")
	}

	current, err := s.Get(mergeReadContext(ctx), todoID)
	if err != nil {
		return nil, err
	}

	fields := fieldsFromTodo(current)
	if err := fn(fields); err != nil {
		return nil, err
	}
	if !fields.edited() {
		return current, nil
	}

	return s.replaceTodo(ctx, todoID, fields.partialBody)
}

// Replace sends the request as the todo's new complete representation. No
// GET is issued, and every field the request leaves unset is cleared, by an
// explicit clear on the wire rather than omission (SPEC §18, Explicit
// Clears): an empty description and empty dates as "", nil id lists as [].
// An empty DueOn beside a set StartsOn is sent as the start date, which is
// what Basecamp stores for it. The repetition schedule is the exception:
// Basecamp keeps a schedule the request leaves out, and
// RepetitionScheduleAttributes, when set, replaces it (a Frequency of ""
// stops it). Content is required. Use Update to set some fields and keep
// the rest.
// Returns the updated todo.
func (s *TodosService) Replace(ctx context.Context, todoID int64, req *ReplaceTodoRequest) (*Todo, error) {
	return s.replaceTodo(ctx, todoID, withExplicitTodoClears(func() (generated.ReplaceTodoJSONRequestBody, error) {
		if req == nil {
			return generated.ReplaceTodoJSONRequestBody{}, ErrUsage("replace request is required")
		}
		if req.Content == "" {
			return generated.ReplaceTodoJSONRequestBody{}, ErrUsage("todo content is required")
		}
		body := generated.ReplaceTodoJSONRequestBody{Content: req.Content}
		if req.Description != "" {
			body.Description = &req.Description
		}
		if req.AssigneeIDs != nil {
			body.AssigneeIds = &req.AssigneeIDs
		}
		if req.CompletionSubscriberIDs != nil {
			body.CompletionSubscriberIds = &req.CompletionSubscriberIDs
		}
		if req.Notify {
			notify := true
			body.Notify = &notify
		}
		if req.DueOn != "" {
			d, parseErr := types.ParseDate(req.DueOn)
			if parseErr != nil {
				return generated.ReplaceTodoJSONRequestBody{}, ErrUsage("todo due_on must be in YYYY-MM-DD format")
			}
			body.DueOn = &d
		}
		if req.StartsOn != "" {
			d, parseErr := types.ParseDate(req.StartsOn)
			if parseErr != nil {
				return generated.ReplaceTodoJSONRequestBody{}, ErrUsage("todo starts_on must be in YYYY-MM-DD format")
			}
			body.StartsOn = &d
		}
		repetition, err := req.RepetitionScheduleAttributes.toGenerated()
		if err != nil {
			return generated.ReplaceTodoJSONRequestBody{}, err
		}
		body.RepetitionScheduleAttributes = repetition
		return body, nil
	}))
}

// withExplicitTodoClears builds a ReplaceTodo body and renders it with its
// explicit clears (explicitTodoClears). Replace writes through it; Update
// and Edit do not, since they send only what their caller set.
func withExplicitTodoClears(buildBody func() (generated.ReplaceTodoJSONRequestBody, error)) func() (io.Reader, error) {
	return func() (io.Reader, error) {
		body, err := buildBody()
		if err != nil {
			return nil, err
		}
		return explicitTodoClears(body)
	}
}

// explicitTodoClears renders the ReplaceTodo body with every clearable field
// the caller left unset sent as its clear (SPEC §18, Explicit Clears): a nil
// description as "", nil id lists as [], and nil dates as "" — except an unset
// due date beside a set start date, which is sent as the start date. BC3
// assigns starts_on before due_on and Todo#starts_on= fills a blank due date,
// so that is what it has always stored for the omission, where an explicit ""
// would clear both. Sent this way, a replace clears the same fields on a server
// that clears what a body omits and on one that keeps it; BC3 stores each
// clear exactly as it stores omission. notify and the repetition schedule are
// not filled: one is a send directive, the other a carve-out BC3 keeps.
//
// The dates are why this marshals a map through the *WithBody variant (the
// SPEC §18 rule 1 carve-out, see marshalBody): a *types.Date cannot spell "".
func explicitTodoClears(body generated.ReplaceTodoJSONRequestBody) (io.Reader, error) {
	if body.Description == nil {
		body.Description = Ptr("")
	}
	if body.AssigneeIds == nil {
		body.AssigneeIds = &[]int64{}
	}
	if body.CompletionSubscriberIds == nil {
		body.CompletionSubscriberIds = &[]int64{}
	}
	if body.DueOn == nil && body.StartsOn != nil {
		dueOn := *body.StartsOn
		body.DueOn = &dueOn
	}
	encoded, err := json.Marshal(body)
	if err != nil {
		return nil, fmt.Errorf("failed to marshal request body: %w", err)
	}
	// Raw messages, not decoded values, so the ids keep their int64 precision.
	fields := map[string]json.RawMessage{}
	if err := json.Unmarshal(encoded, &fields); err != nil {
		return nil, fmt.Errorf("failed to marshal request body: %w", err)
	}
	for _, date := range []string{"due_on", "starts_on"} {
		if _, ok := fields[date]; !ok {
			fields[date] = json.RawMessage(`""`)
		}
	}
	m := make(map[string]any, len(fields))
	for k, v := range fields {
		m[k] = v
	}
	return marshalBody(m)
}

// replaceTodo is the single transport for the ReplaceTodo wire operation,
// shared by Replace, Update, and Edit. It owns the Todos.Replace hook
// envelope and the one generated-client call site; buildBody runs inside
// the envelope so usage errors are observable to hooks. buildBody renders the
// whole JSON body: Replace with its explicit clears, Update and Edit with
// only the fields their caller set.
func (s *TodosService) replaceTodo(ctx context.Context, todoID int64, buildBody func() (io.Reader, error)) (result *Todo, err error) {
	op := OperationInfo{
		Service: "Todos", Operation: "Replace",
		ResourceType: "todo", IsMutation: true,
		ResourceID: todoID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	bodyReader, err := buildBody()
	if err != nil {
		return nil, err
	}

	resp, err := s.client.parent.gen.ReplaceTodoWithBodyWithResponse(ctx, s.client.accountID, todoID, "application/json", bodyReader)
	if err != nil {
		return nil, err
	}
	if err = checkResponse(resp.HTTPResponse, resp.Body); err != nil {
		return nil, err
	}
	if resp.JSON200 == nil {
		err = fmt.Errorf("unexpected empty response")
		return nil, err
	}

	todo := todoFromGenerated(*resp.JSON200)
	return &todo, nil
}

// Complete marks a todo as completed.
func (s *TodosService) Complete(ctx context.Context, todoID int64) (err error) {
	op := OperationInfo{
		Service: "Todos", Operation: "Complete",
		ResourceType: "todo", IsMutation: true,
		ResourceID: todoID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.CompleteTodoWithResponse(ctx, s.client.accountID, todoID)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// Uncomplete marks a completed todo as incomplete (reopens it).
func (s *TodosService) Uncomplete(ctx context.Context, todoID int64) (err error) {
	op := OperationInfo{
		Service: "Todos", Operation: "Uncomplete",
		ResourceType: "todo", IsMutation: true,
		ResourceID: todoID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	resp, err := s.client.parent.gen.UncompleteTodoWithResponse(ctx, s.client.accountID, todoID)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// Reposition changes the position of a todo within its todolist.
// position is 1-based (1 = first position).
// parentID, if non-nil, moves the todo into another todolist, or the project's
// to-do set, within the same project, keeping its id; anything else is a
// validation error. To move a todo into another project, use Recordings().Move.
func (s *TodosService) Reposition(ctx context.Context, todoID int64, position int, parentID *int64) (err error) {
	op := OperationInfo{
		Service: "Todos", Operation: "Reposition",
		ResourceType: "todo", IsMutation: true,
		ResourceID: todoID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	if position < 1 {
		err = ErrUsage("position must be at least 1")
		return err
	}

	body := generated.RepositionTodoJSONRequestBody{
		Position: int32(position), // #nosec G115 -- position is validated and bounded by API
		ParentId: parentID,
	}
	resp, err := s.client.parent.gen.RepositionTodoWithResponse(ctx, s.client.accountID, todoID, body)
	if err != nil {
		return err
	}
	return checkResponse(resp.HTTPResponse, resp.Body)
}

// todoFromGenerated converts a generated Todo to our clean Todo type.
func todoFromGenerated(gt generated.Todo) Todo {
	t := Todo{
		Status:           gt.Status,
		VisibleToClients: gt.VisibleToClients,
		Title:            gt.Title,
		Type:             gt.Type,
		URL:              gt.Url,
		AppURL:           gt.AppUrl,
		BookmarkURL:      deref(gt.BookmarkUrl),
		SubscriptionURL:  deref(gt.SubscriptionUrl),
		Content:          gt.Content,
		Description:      deref(gt.Description),
		Completed:        deref(gt.Completed),
		Position:         int(deref(gt.Position)),
		CreatedAt:        gt.CreatedAt,
		UpdatedAt:        gt.UpdatedAt,
		InheritsVis:      gt.InheritsStatus,
		BoostsCount:      int(deref(gt.BoostsCount)),
		BoostsURL:        deref(gt.BoostsUrl),
		CommentsCount:    int(deref(gt.CommentsCount)),
		CommentsURL:      deref(gt.CommentsUrl),
		CompletionURL:    deref(gt.CompletionUrl),

		SubtasksCount:          int(deref(gt.SubtasksCount)),
		SubtasksCompletedCount: int(deref(gt.SubtasksCompletedCount)),
		SubtasksURL:            deref(gt.SubtasksUrl),
	}
	t.Completion, t.CompletedAt, t.Completer = completionFromGenerated(gt.Completion, nil, nil)

	if gt.Id != 0 {
		t.ID = gt.Id
	}

	// Convert date fields to strings
	if gt.StartsOn != nil && !gt.StartsOn.IsZero() {
		t.StartsOn = gt.StartsOn.String()
	}
	if gt.DueOn != nil && !gt.DueOn.IsZero() {
		t.DueOn = gt.DueOn.String()
	}

	// Convert nested types
	if gt.Parent.Id != 0 || gt.Parent.Title != "" {
		t.Parent = &Parent{
			ID:     gt.Parent.Id,
			Title:  gt.Parent.Title,
			Type:   gt.Parent.Type,
			URL:    gt.Parent.Url,
			AppURL: gt.Parent.AppUrl,
		}
	}

	if gt.Bucket.Id != 0 || gt.Bucket.Name != "" {
		t.Bucket = bucketFromGenerated(gt.Bucket)
	}

	if gt.Creator.Id != 0 || gt.Creator.Name != "" {
		creator := personFromGenerated(gt.Creator)
		t.Creator = &creator
	}

	// Convert assignees
	t.Assignees = mapSlice(gt.Assignees, personFromGenerated)

	// Convert completion subscribers, preserving the nil-vs-empty
	// distinction: a server-sent [] becomes a non-nil zero-length slice,
	// an absent property stays nil.
	if gt.CompletionSubscribers != nil {
		t.CompletionSubscribers = make([]Person, 0, len(gt.CompletionSubscribers))
		for _, gs := range gt.CompletionSubscribers {
			t.CompletionSubscribers = append(t.CompletionSubscribers, personFromGenerated(gs))
		}
	}

	// Convert description attachments, preserving the nil-vs-empty
	// distinction the same way as CompletionSubscribers: the API always
	// sends the array, so a server-sent [] becomes a non-nil zero-length
	// slice and an absent property stays nil.
	t.DescriptionAttachments = richTextAttachmentsFromGenerated(gt.DescriptionAttachments)

	// BC5: convert embedded steps
	t.Steps = mapSlice(gt.Steps, subtaskFromGenerated)

	t.CanMove = gt.CanMove
	t.CanArchiveOrTrash = gt.CanArchiveOrTrash
	t.CanSharePublicly = gt.CanSharePublicly

	if gt.RepetitionSchedule != nil {
		repetition := recurrenceScheduleFromGenerated(*gt.RepetitionSchedule)
		t.RepetitionSchedule = &repetition
	}

	return t
}

// completionFromGenerated also returns the deprecated CompletedAt and
// Completer, copied from completion so changing one does not change the
// other. Basecamp never sends completed_at or completer; they are read only
// when completion is absent, so a stub of the old shape keeps its values.
func completionFromGenerated(gc *generated.RecordingCompletion, legacyAt *time.Time, legacyBy *generated.Person) (completion *RecordingCompletion, completedAt *time.Time, completer *Person) {
	if gc == nil {
		if legacyBy != nil {
			by := personFromGenerated(*legacyBy)
			completer = &by
		}
		return nil, legacyAt, completer
	}
	creator := personFromGenerated(gc.Creator)
	completion = &RecordingCompletion{CreatedAt: gc.CreatedAt, Creator: &creator}
	// Converted again rather than copied: a Person holds pointers (Client,
	// Company), and a copy would share them with the creator.
	at, by := gc.CreatedAt, personFromGenerated(gc.Creator)
	return completion, &at, &by
}

// richTextAttachmentFromGenerated converts a generated RichTextAttachment to
// our clean type. The nine always-emitted fields are @required in the schema
// and copied directly. Width and Height are optional/nullable *types.FlexInt
// in the generated type; a nil pointer (absent or JSON null) leaves the
// public *int32 nil, and a present value is narrowed to int32.
func richTextAttachmentFromGenerated(ga generated.RichTextAttachment) RichTextAttachment {
	a := RichTextAttachment{
		ID:           ga.Id,
		SGID:         ga.Sgid,
		Filename:     ga.Filename,
		ContentType:  ga.ContentType,
		ByteSize:     ga.ByteSize,
		DownloadURL:  ga.DownloadUrl,
		Previewable:  ga.Previewable,
		PreviewURL:   ga.PreviewUrl,
		ThumbnailURL: ga.ThumbnailUrl,
		Caption:      ga.Caption,
	}
	if ga.Width != nil {
		w := int32(*ga.Width)
		a.Width = &w
	}
	if ga.Height != nil {
		h := int32(*ga.Height)
		a.Height = &h
	}
	return a
}

// richTextAttachmentsFromGenerated converts a slice of generated
// RichTextAttachment to the public type, preserving the nil-vs-empty
// distinction the API relies on: a nil input (the property was absent) stays
// nil, and a non-nil input (server-sent, possibly empty) becomes a non-nil
// slice of the same length. Shared by every resource that pairs a rich text
// attribute with a companion attachments array.
func richTextAttachmentsFromGenerated(gas []generated.RichTextAttachment) []RichTextAttachment {
	return mapSlice(gas, richTextAttachmentFromGenerated)
}

// richTextAttachmentsPtrFromGenerated is the pointer-to-slice variant used by
// the optional rich text companion arrays on the polymorphic projections
// (SearchResult, Recording). A nil input (the property was absent) yields a nil
// pointer so re-encoding omits the key; a non-nil input (server-sent, possibly
// empty) yields a non-nil pointer so a present-but-empty array re-encodes as []
// rather than collapsing into absence. This keeps all three wire states —
// absent, present-empty, populated — distinguishable in both directions.
func richTextAttachmentsPtrFromGenerated(gas []generated.RichTextAttachment) *[]RichTextAttachment {
	if gas == nil {
		return nil
	}
	attachments := richTextAttachmentsFromGenerated(gas)
	return &attachments
}

// bucketFromGenerated reads the project of any recording. The spec's two bucket
// shapes, TodoBucket and RecordingBucket, have the same fields.
func bucketFromGenerated[B generated.TodoBucket | generated.RecordingBucket](b B) *Bucket {
	gb := generated.TodoBucket(b)
	return &Bucket{ID: gb.Id, Name: gb.Name, Type: gb.Type, AppURL: deref(gb.AppUrl)}
}
