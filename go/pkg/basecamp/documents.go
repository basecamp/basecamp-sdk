package basecamp

import (
	"context"
	"errors"
	"fmt"
	"io"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// The Documents read surface (Get, List, Create, Trash) and the Document type
// itself live in vaults.go, alongside the vault they hang off. This file holds
// the write surface over PUT /{accountId}/documents/{documentId}.
//
// Basecamp keeps every field a document update leaves out (bc3#15113): an
// omitted title or content is unchanged, and "" clears it (a blank title reads
// back as "Untitled", because Document#title falls back when blank).
//
// Hence the three-method surface: Update sends only the fields its caller set,
// Edit hands the caller the current state and writes back exactly the fields
// it set, and Replace writes the whole writable state, clearing what it leaves
// unset.

// UpdateDocumentRequest specifies the fields to set on a document. Update
// sends only the fields set here, and Basecamp keeps the rest.
//
// Set-detection is by zero value, as elsewhere in the Go SDK: an empty string
// reads as "unset", not as "clear". To CLEAR a field, set its Clear flag.
type UpdateDocumentRequest struct {
	// Title is the document title. Empty leaves it off the wire, unchanged.
	// To clear it, use ClearTitle.
	Title string `json:"title,omitempty"`
	// Content is the document body in HTML. Empty leaves it off the wire,
	// unchanged. To clear it, use ClearContent.
	Content string `json:"content,omitempty"`
	// ClearTitle clears the title: it goes on the wire as "" (the document
	// then reads back as "Untitled"). It wins over Title when both are set. A
	// control flag, not a wire field, so it is never marshaled directly.
	ClearTitle bool `json:"-"`
	// ClearContent clears the body: it goes on the wire as "". It wins over
	// Content when both are set. A control flag, not a wire field.
	ClearContent bool `json:"-"`
	// ContentVersion is the ContentVersion of the read this update is based on.
	// When the document has been edited since, the update fails with a
	// *ContentVersionConflictError and nothing is saved. Send the version you
	// read, never one fetched just to send: a fresh version always matches, and
	// the update then erases the edit it should have stopped at. Empty leaves it
	// off the wire, and the update goes through unchecked.
	ContentVersion string `json:"content_version,omitempty"`
}

// ReplaceDocumentRequest specifies a document's complete new representation.
//
// Replace sends a field left nil as "", which clears it. Neither field is
// required — BC3 presence-validates neither — but Replace refuses a request
// that sets neither: it would send an empty body, which Basecamp accepts and
// changes nothing by (bc3#15113), so it would not be the replace it names.
//
// Both fields are presence-bearing pointers rather than plain strings, so a
// caller can say "clear both fields" without sending the all-nil request
// Replace refuses: a pointer to "" is set, and sent as "".
//
//	empty := ""
//	svc.Replace(ctx, id, &ReplaceDocumentRequest{Title: &empty, Content: &empty})
type ReplaceDocumentRequest struct {
	// Title is the document title. Nil and a pointer to "" both send "", which
	// clears it; the document then reads back as "Untitled".
	Title *string `json:"title,omitempty"`
	// Content is the document body in HTML. Nil and a pointer to "" both send
	// "", which clears it.
	Content *string `json:"content,omitempty"`
	// ContentVersion is the ContentVersion of the read this update is based on.
	// When the document has been edited since, the update fails with a
	// *ContentVersionConflictError and nothing is saved. Send the version you
	// read, never one fetched just to send: a fresh version always matches, and
	// the update then erases the edit it should have stopped at. Empty leaves it
	// off the wire, and the update goes through unchecked.
	ContentVersion string `json:"content_version,omitempty"`
}

// DocumentFields is a document's writable state, handed to the Edit
// callback. Title and Content are read through their getters, seeded from the
// GET, and written through their setters. Edit sends exactly the fields the
// callback set (SPEC.md §5, Partial Updates): a setter call is a write even
// when it sets the value the getter returned, and a field the callback never
// set is left off the wire, so Basecamp keeps it.
type DocumentFields struct {
	title      string
	content    string
	titleSet   bool
	contentSet bool
}

// Title returns the document title as read, or as last set.
func (f *DocumentFields) Title() string { return f.title }

// SetTitle sets the document title and marks it for the wire. "" clears it;
// it then reads back as "Untitled".
func (f *DocumentFields) SetTitle(title string) { f.title, f.titleSet = title, true }

// Content returns the document body (HTML) as read, or as last set.
func (f *DocumentFields) Content() string { return f.content }

// SetContent sets the document body (HTML) and marks it for the wire. ""
// clears it.
func (f *DocumentFields) SetContent(content string) { f.content, f.contentSet = content, true }

// partialBody renders exactly the fields the callback set, or reports false
// when it set none. Both generated members are optional pointers, so the
// generated request type carries a partial body as is, and a pointer to ""
// survives omitempty as the clear.
func (f *DocumentFields) partialBody() (generated.ReplaceDocumentJSONRequestBody, bool) {
	var body generated.ReplaceDocumentJSONRequestBody
	if f.titleSet {
		body.Title = &f.title
	}
	if f.contentSet {
		body.Content = &f.content
	}
	return body, f.titleSet || f.contentSet
}

// bodyReadError marks an error as the response body failing to ARRIVE rather
// than failing to DECODE.
//
// The two are indistinguishable at the two call sites that parse a response by
// hand, because io.ReadAll(rsp.Body) is the FIRST statement of every generated
// Parse* function and its error comes back verbatim. So a truncated body, a
// reset connection or a bad chunk header reached documentDecodeError and
// scheduleEntryDecodeError by exactly the same path a JSON fault does, and got
// the same statusless CodeAPI with Retryable: false — a transient failure made
// to look permanent (#773).
//
// Inferring the origin from the error afterwards was tried and abandoned: there
// is no error set to match on. net/http reports bad chunk framing as a bare
// errors.New("invalid byte in chunk length"), the transport's automatic gunzip
// returns gzip.ErrHeader, and WithTransport lets a caller supply a body whose
// Read returns anything at all — none of them a net.Error, none of them a named
// type. Marking the read is what the call sites' doc comments already claim
// happens ("the origin is known by construction rather than guessed"), so the
// marker makes that true instead of approximating it.
type bodyReadError struct{ err error }

func (e *bodyReadError) Error() string { return e.err.Error() }
func (e *bodyReadError) Unwrap() error { return e.err }

// markedBody tags every read failure of the body it wraps.
type markedBody struct{ inner io.ReadCloser }

// Read forwards to the wrapped body and marks anything it fails with.
//
// io.EOF alone passes through untouched, and the comparison is deliberately
// against that exact value rather than errors.Is: io.ReadAll ends its loop on
// `err == io.EOF` and treats every other value as a failure, so matching its
// test exactly is what guarantees the marker covers precisely the errors
// io.ReadAll will hand back — including a wrapped EOF, which io.ReadAll would
// surface as an error too.
func (b *markedBody) Read(p []byte) (int, error) {
	n, err := b.inner.Read(p)
	if err != nil && err != io.EOF { //nolint:errorlint // matching io.ReadAll's own exact test, deliberately
		err = &bodyReadError{err: err}
	}
	return n, err
}

func (b *markedBody) Close() error { return b.inner.Close() }

// markBodyReadFailures wraps a response body so the two decode-error renderers
// can tell a failed read from a failed decode by construction. Call it on
// httpResp.Body before handing the response to a generated Parse* function.
func markBodyReadFailures(body io.ReadCloser) io.ReadCloser {
	return &markedBody{inner: body}
}

// documentDecodeError renders a response-decoder failure in the SPEC §6 shape.
//
// Go's json.Unmarshal is the typed guard the dynamic SDKs write by hand, and it
// rejects a wrong-typed field before a composite ever sees it — but it reports
// that as a raw decoder error, which callers switching on *Error would miss and
// which carries no hint. (The Swift composite does the same with DecodingError.)
//
// The decoder half is not classified by INSPECTING the error, deliberately.
// That inspection does not work in either direction: decoder errors are not
// enumerable (created_at/updated_at are time.Time, whose UnmarshalJSON returns
// *time.ParseError rather than an encoding/json sentinel, and
// content_attachments carries *types.FlexInt dimensions rejected with a plain
// fmt.Errorf that is no named type at all), and neither are the errors that
// precede a response — a gating hook, a token provider or a custom
// AuthStrategy may each return any sentinel they like. So DocumentsService.Get
// splits the request from the decode and calls this on the decode step only,
// where the origin is known by construction rather than guessed.
//
// The split needs one piece of help, because it is not as clean as it reads:
// io.ReadAll runs INSIDE the generated parse, so the decode step's errors are
// not all decode errors (#773). markBodyReadFailures above tags the ones that
// are not, at the read, and those pass through verbatim.
//
// The decoder's error is kept as Cause, not just interpolated into Message
// (#750). Every SDK renders it into the message; only the ones that keep it let
// a caller act on it, and Go's is the errors.As/errors.Is chain — a caller who
// wants to know whether the field was the wrong type or the body was not JSON
// at all reaches *json.UnmarshalTypeError or *json.SyntaxError through Unwrap
// instead of pattern-matching a sentence.
func documentDecodeError(err error) error {
	// A body that never finished arriving is not a malformed body. Unwrap the
	// marker so the caller sees the transport's own error, not our plumbing.
	if marked, ok := errors.AsType[*bodyReadError](err); ok {
		return marked.err
	}
	return &Error{
		Code:    CodeAPI,
		Message: truncate(fmt.Sprintf("GetDocument returned a body that does not decode as a document: %v", err)),
		Hint: "Edit hands its callback what it read, so a malformed " +
			"response cannot be edited safely. Use Replace to write the record deliberately.",
		Retryable: false,
		Cause:     err,
	}
}

// Update sets the fields the request sets, in one PUT of exactly those fields.
// No GET is issued: Basecamp keeps every field a document update leaves out
// (bc3#15113). An unset (empty) field is left off the wire and so left as it
// is. "" is Go's unset marker here, so ClearTitle and ClearContent clear a
// field, sent as "" in the same PUT. A request that sets nothing is sent as an
// empty body, which Basecamp accepts and changes nothing by.
//
// Because it reads nothing, an Update without ContentVersion overwrites an edit
// someone saved after your read. Set ContentVersion from that read to have the
// update refused instead, with a *ContentVersionConflictError.
//
// Hooks observe one wire operation, Documents.Replace.
func (s *DocumentsService) Update(ctx context.Context, documentID int64, req *UpdateDocumentRequest) (*Document, error) {
	return s.replaceDocument(ctx, documentID, func() (generated.ReplaceDocumentJSONRequestBody, error) {
		if req == nil {
			return generated.ReplaceDocumentJSONRequestBody{}, ErrUsage("update request is required")
		}
		// Both generated members are optional pointers, so the generated request
		// type sends exactly what is set.
		return generated.ReplaceDocumentJSONRequestBody{
			Title:          clearable(req.Title, req.ClearTitle),
			Content:        clearable(req.Content, req.ClearContent),
			ContentVersion: optionalString(req.ContentVersion),
		}, nil
	})
}

// Edit applies a callback to a document: GETs the current document, hands the
// callback its writable state, and PUTs exactly the fields it set (SPEC.md §5,
// Partial Updates). A field the callback set is sent even when it set the
// value it read; a field it never set is left out, and Basecamp keeps it.
//
// The PUT carries the ContentVersion the GET read. If anyone edits the title or
// content between the two, Edit fails with a *ContentVersionConflictError and
// saves nothing, whichever field the callback set. Call Edit again to run the
// callback on the document as it is now; Edit never does so by itself. If the
// callback sets nothing, Edit sends no PUT and returns the document it read.
// If the callback returns an error, the edit aborts and nothing is written.
//
// Hooks observe the wire operations (Documents.Get, then Documents.Replace
// when something is sent).
func (s *DocumentsService) Edit(ctx context.Context, documentID int64, fn func(*DocumentFields) error) (*Document, error) {
	if fn == nil {
		return nil, ErrUsage("edit callback is required")
	}

	current, err := s.Get(mergeReadContext(ctx), documentID)
	if err != nil {
		return nil, err
	}

	fields := &DocumentFields{title: current.Title, content: current.Content}
	if err := fn(fields); err != nil {
		return nil, err
	}
	body, edited := fields.partialBody()
	if !edited {
		return current, nil
	}
	body.ContentVersion = optionalString(current.ContentVersion)

	return s.replaceDocument(ctx, documentID, func() (generated.ReplaceDocumentJSONRequestBody, error) {
		return body, nil
	})
}

// Replace overwrites a document with the given representation: one PUT, no
// read-before-write. A writable field the request leaves nil is sent as ""
// (the operation's explicitClears), which clears it.
//
// Sharp by construction. Use Update to set some fields and keep the rest.
func (s *DocumentsService) Replace(ctx context.Context, documentID int64, req *ReplaceDocumentRequest) (*Document, error) {
	return s.replaceDocument(ctx, documentID, func() (generated.ReplaceDocumentJSONRequestBody, error) {
		if req == nil {
			return generated.ReplaceDocumentJSONRequestBody{}, ErrUsage("replace request is required")
		}
		body := generated.ReplaceDocumentJSONRequestBody{
			Title:          req.Title,
			Content:        req.Content,
			ContentVersion: optionalString(req.ContentVersion),
		}
		if req.Title == nil && req.Content == nil {
			// A body naming neither field changes nothing on Basecamp
			// (bc3#15113), so it is not a replace. Refuse it rather than
			// fill it into a clear of both.
			return generated.ReplaceDocumentJSONRequestBody{}, ErrUsage("replace request must set title or content; to clear both, set each to \"\"")
		}
		// Clear explicitly what the caller left unset (SPEC §18, Explicit
		// Clears). Only after the refusal above: a body naming neither field
		// is never a request to clear both.
		if body.Title == nil {
			body.Title = Ptr("")
		}
		if body.Content == nil {
			body.Content = Ptr("")
		}
		return body, nil
	})
}

// replaceDocument is the single transport behind Update, Edit and Replace. It
// owns the hook envelope and the one generated-client call site; buildBody
// runs inside the envelope so usage errors are observable to hooks.
func (s *DocumentsService) replaceDocument(ctx context.Context, documentID int64, buildBody func() (generated.ReplaceDocumentJSONRequestBody, error)) (result *Document, err error) {
	op := OperationInfo{
		Service: "Documents", Operation: "Replace",
		ResourceType: "document", IsMutation: true,
		ResourceID: documentID,
	}
	if gater, ok := s.client.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = s.client.parent.hooks.OnOperationStart(ctx, op)
	defer func() { s.client.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	// Built inside the envelope so a usage error is observable to hooks.
	body, err := buildBody()
	if err != nil {
		return nil, err
	}
	resp, err := s.client.parent.gen.ReplaceDocumentWithResponse(
		ctx, s.client.accountID, documentID, body)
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

	document := documentFromGenerated(*resp.JSON200)
	return &document, nil
}
