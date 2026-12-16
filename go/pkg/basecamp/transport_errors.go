package basecamp

import (
	"context"
	"errors"
	"net"
	"net/http"
	"net/url"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// networkError is the network *Error for a transport failure on a request the
// SDK issued, apiOrigin being the origin whose URLs it trusts (see
// redactTransportError). ErrNetwork is networkError trusting no origin.
func networkError(cause error, apiOrigin string) *Error {
	cause = redactTransportError(cause, apiOrigin)
	return &Error{
		Code:      CodeNetwork,
		Message:   "Network error",
		Hint:      cause.Error(),
		Retryable: true,
		Cause:     cause,
	}
}

// redactTransportError returns err with every URL a *url.Error in it renders
// projected. net/http reports a transport failure as a *url.Error carrying the
// URL it failed on, and after a redirect that is the hop's: a storage URL
// signed in its query or its path, on the API's host or another. Through
// ErrNetwork that rendering would become the hint, and every log line printing
// the error. The projection keeps what a reader needs to place the failure and
// drops the rest before any text is built, walking the whole error tree.
//
// apiOrigin is the SDK's API origin, or empty. A URL on it carrying no
// userinfo is one the SDK built for the API: it keeps its path, never its
// query, and beneath it the transport's cause is kept as the failure's
// diagnostic. Every other URL is projected to its origin, and beneath it only
// the failure's classification survives. An error with nothing to drop is
// returned as it is.
//
// The walk visits at most transportErrorWalkBudget errors, its classification
// of what it drops included. A transport's error can lead back to itself (an
// Unwrap returning itself, a *url.Error whose Err is itself, an As building a
// fresh *url.Error around it on every call), and the walk would otherwise
// follow it until the stack overflowed, a fatal error no recover catches.
// Past the budget an error is replaced by a bare transportFailureError,
// unread, so whatever lies beyond it is dropped rather than shown unprojected.
func redactTransportError(err error, apiOrigin string) error {
	budget := transportErrorWalkBudget
	_, redacted := projectTransportError(err, apiOrigin, &budget)
	return redacted
}

// transportErrorWalkBudget is how many errors one redactTransportError visits:
// far more than any tree net/http builds, or a caller's own wrapping and
// joining, so that only a cycle or a tree as unbounded reaches it, and few
// enough that a cycle ends at once, however it branches. One budget is shared
// across the whole tree, so a cycle that joins itself costs no more than one
// that leads straight back.
const transportErrorWalkBudget = 256

// projectTransportError rebuilds err's tree with every *url.Error projected,
// reporting whether anything was. A projected *url.Error off the trusted
// origin is built from fixed parts alone: its Op as the method token net/http
// writes there, its URL as the origin, its cause replaced by what classifies
// the failure (the context sentinels it wrapped and its net.Error flags),
// since whatever a transport put there is text this package did not build. A
// wrapper around a projected URL is dropped in favour of the projection, and
// a multi-error is rebuilt from its projected members and their classified
// siblings. Each error visited spends one of budget; once it is spent, an
// error is projected to a bare transportFailureError, unread, and so are all
// of a multi-error's remaining members together.
func projectTransportError(err error, apiOrigin string, budget *int) (projected bool, result error) {
	if err == nil {
		return false, nil
	}
	if *budget <= 0 {
		return true, &transportFailureError{}
	}
	*budget--
	switch e := err.(type) { //nolint:errorlint // rebuilding the tree node by node is the point
	case *url.Error:
		trusted := trustedURL(e.URL, apiOrigin)
		projectedURL := projectURL(e.URL, trusted)
		if !trusted {
			stand, _ := classifyWithin(e.Err, budget)
			return true, &url.Error{Op: transportOp(e.Op), URL: projectedURL, Err: stand}
		}
		innerProjected, inner := projectTransportError(e.Err, apiOrigin, budget)
		if projectedURL == e.URL && !innerProjected {
			return false, err
		}
		return true, &url.Error{Op: transportOp(e.Op), URL: projectedURL, Err: inner}
	}
	// An error can expose a *url.Error through an As method, whether or not
	// it also unwraps; its own rendering is then text this package cannot
	// vouch for, and the transport error it exposes is what is kept,
	// projected. This is one call of its As, not a walk.
	if exposed, ok := exposedURLError(err); ok {
		_, projectedExposed := projectTransportError(exposed, apiOrigin, budget)
		return true, projectedExposed
	}
	switch e := err.(type) { //nolint:errorlint // rebuilding the tree node by node is the point
	case interface{ Unwrap() []error }:
		members := e.Unwrap()
		kept := make([]error, 0, min(len(members), transportErrorWalkBudget+1))
		for _, member := range members {
			if *budget <= 0 {
				// One stand-in answers for every member the walk can't reach.
				projected = true
				kept = append(kept, &transportFailureError{})
				break
			}
			if memberProjected, projectedMember := projectTransportError(member, apiOrigin, budget); memberProjected {
				projected = true
				kept = append(kept, projectedMember)
			} else if stand, classified := classifyWithin(member, budget); classified {
				kept = append(kept, stand)
			}
		}
		if !projected {
			return false, err
		}
		return true, errors.Join(kept...)
	case interface{ Unwrap() error }:
		causeProjected, projectedCause := projectTransportError(e.Unwrap(), apiOrigin, budget)
		if !causeProjected {
			return false, err
		}
		return true, projectedCause
	}
	return false, err
}

// exposedURLError is the *url.Error err's own As method answers with, if it
// has one.
func exposedURLError(err error) (*url.Error, bool) {
	var exposed *url.Error
	as, ok := err.(interface{ As(any) bool }) //nolint:errorlint // one node of a bounded walk
	if ok && as.As(&exposed) && exposed != nil {
		return exposed, true
	}
	return nil, false
}

// trustedURL reports whether rawURL is on apiOrigin and carries no userinfo:
// a URL the SDK built for the API, with no credential anywhere in it.
func trustedURL(rawURL, apiOrigin string) bool {
	if apiOrigin == "" || !isSameOrigin(rawURL, apiOrigin) {
		return false
	}
	u, err := url.Parse(rawURL)
	return err == nil && u.User == nil
}

// isHop reports a request net/http built to follow a redirect. Its URL is the
// redirect target, which a storage service signs on any host, the API's own
// included, so a hop is shown by its origin alone wherever it lands, and its
// answer is not the API's to describe a failure with.
func isHop(req *http.Request) bool {
	return req != nil && req.Response != nil
}

// hopOrigin is apiOrigin for a transport failure on req itself, and none for
// one net/http met on a hop it followed: the *url.Error then names the hop's
// URL, not req's.
func hopOrigin(apiOrigin string, req *http.Request, err error) string {
	budget := transportErrorWalkBudget
	if urlErr := firstURLError(err, &budget); urlErr != nil && req != nil && req.URL != nil && urlErr.URL != req.URL.String() {
		return ""
	}
	return apiOrigin
}

// firstURLError is the first *url.Error in err's tree, in the order errors.As
// looks, within budget: errors.As itself never ends on a tree that leads back
// to itself.
func firstURLError(err error, budget *int) *url.Error {
	if err == nil || *budget <= 0 {
		return nil
	}
	*budget--
	if urlErr, ok := err.(*url.Error); ok { //nolint:errorlint // one node of a bounded walk
		return urlErr
	}
	if exposed, ok := exposedURLError(err); ok {
		return exposed
	}
	switch e := err.(type) { //nolint:errorlint // one node of a bounded walk
	case interface{ Unwrap() error }:
		return firstURLError(e.Unwrap(), budget)
	case interface{ Unwrap() []error }:
		for _, member := range e.Unwrap() {
			if found := firstURLError(member, budget); found != nil {
				return found
			}
		}
	}
	return nil
}

// projectURL projects rawURL to its origin (scheme and host) or, with
// keepPath, to its scheme, host and path. Query, fragment and userinfo never
// survive. A URL that does not parse projects to the fixed token "unparsable".
func projectURL(rawURL string, keepPath bool) string {
	u, err := url.Parse(rawURL)
	if err != nil {
		return "unparsable"
	}
	projected := &url.URL{Scheme: u.Scheme, Host: u.Host}
	if keepPath {
		projected.Path, projected.RawPath = u.Path, u.RawPath
	}
	return projected.String()
}

// transportOp is op as net/http writes it (the request method, letters
// alone), or the fixed "Request" when a transport put anything else there.
func transportOp(op string) string {
	if op == "" {
		return "Request"
	}
	for _, r := range op {
		if (r < 'A' || r > 'Z') && (r < 'a' || r > 'z') {
			return "Request"
		}
	}
	return op
}

// classifyFailure is what stands in for a transport failure whose text this
// package cannot vouch for: a transportFailureError carrying the net.Error
// flags the failure reports and unwrapping to the context sentinels it
// wrapped, so errors.Is still sees a cancellation or a deadline. classified
// reports whether the failure had any of those to carry. It walks err within
// a budget of its own (classifyWithin).
func classifyFailure(err error) (stand *transportFailureError, classified bool) {
	budget := transportErrorWalkBudget
	return classifyWithin(err, &budget)
}

// classifyWithin is classifyFailure spending budget, one per error visited.
// errors.Is and errors.As never end on a tree that leads back to itself, and
// a *url.Error's own Timeout asks its Err, so it never ends on one whose Err
// is itself: the walk reads the tree node by node instead. A node is a
// context sentinel when it is one or its own Is says so, as errors.Is
// decides. The net.Error flags are read where the tree ends, off the first
// error that reports them and unwraps to nothing: a wrapper's flags (a
// *url.Error's, a *net.OpError's) are its cause's. Past the budget the walk
// stops with what it found.
func classifyWithin(err error, budget *int) (stand *transportFailureError, classified bool) {
	var found failureClass
	found.walk(err, budget)
	var sentinels []error
	if found.canceled {
		sentinels = append(sentinels, context.Canceled)
	}
	if found.deadline {
		sentinels = append(sentinels, context.DeadlineExceeded)
	}
	stand = &transportFailureError{timeout: found.timeout, temporary: found.temporary, sentinel: errors.Join(sentinels...)}
	return stand, found.netError || stand.sentinel != nil
}

// failureClass is what classifyWithin has found so far.
type failureClass struct {
	canceled, deadline           bool
	netError, timeout, temporary bool
}

func (c *failureClass) walk(err error, budget *int) {
	if err == nil || *budget <= 0 {
		return
	}
	*budget--
	c.canceled = c.canceled || isSentinel(err, context.Canceled)
	c.deadline = c.deadline || isSentinel(err, context.DeadlineExceeded)
	leaf := true
	switch e := err.(type) { //nolint:errorlint // one node of a bounded walk
	case interface{ Unwrap() error }:
		if cause := e.Unwrap(); cause != nil {
			leaf = false
			c.walk(cause, budget)
		}
	case interface{ Unwrap() []error }:
		for _, member := range e.Unwrap() {
			leaf = false
			c.walk(member, budget)
		}
	}
	if netErr, ok := err.(net.Error); ok && leaf && !c.netError { //nolint:errorlint // one node of a bounded walk
		c.netError, c.timeout, c.temporary = true, netErr.Timeout(), netErr.Temporary()
	}
}

// isSentinel reports whether err is sentinel itself or says it is, one node
// of errors.Is.
func isSentinel(err, sentinel error) bool {
	if err == sentinel { //nolint:errorlint // one node of a bounded walk
		return true
	}
	is, ok := err.(interface{ Is(error) bool }) //nolint:errorlint // one node of a bounded walk
	return ok && is.Is(sentinel)
}

// transportFailureError is the cause beneath a projected URL: a transport
// failure known only by its net.Error classification and the context
// sentinels it wrapped.
type transportFailureError struct {
	timeout, temporary bool
	sentinel           error
}

func (e *transportFailureError) Error() string {
	switch {
	case e.sentinel != nil:
		return e.sentinel.Error()
	case e.timeout:
		return "transport timeout"
	}
	return "transport failure"
}

func (e *transportFailureError) Unwrap() error { return e.sentinel }

func (e *transportFailureError) Timeout() bool { return e.timeout }

// Temporary reports the flag the failure carried; net.Error still requires it.
func (e *transportFailureError) Temporary() bool { return e.temporary }

// projectingDoer hands the generated client a transport failure with every
// URL in it projected, as networkError does on the hand-written paths. The
// generated client returns a transport error as it got it, and a typed
// operation returns that to its caller, so without this a hop's signed URL
// reached the caller's error whole. The projection keeps the *url.Error, its
// net.Error flags and the context sentinels it wrapped, so the retry loop and
// a caller's errors.As and errors.Is classify it as before.
type projectingDoer struct {
	next   generated.HttpRequestDoer
	client *Client
}

func (d projectingDoer) Do(req *http.Request) (*http.Response, error) {
	resp, err := d.next.Do(req)
	if err != nil {
		err = redactTransportError(err, hopOrigin(d.client.cfg.BaseURL, req, err))
	}
	return withoutHopErrorBody(resp), err
}

// withoutHopErrorBody closes a hop's 4xx or 5xx body and hands the generated
// client an empty one, before its response parsing reads anything: a hop's
// refusal is mapped by its status alone (checkResponse), and a body that
// fails to read would otherwise put the read's own error, and whatever text
// it quotes, in front of the caller and the hooks.
func withoutHopErrorBody(resp *http.Response) *http.Response {
	if resp != nil && resp.StatusCode >= 400 && isHop(resp.Request) {
		if resp.Body != nil {
			_ = resp.Body.Close()
		}
		resp.Body = http.NoBody
		resp.ContentLength = 0
	}
	return resp
}
