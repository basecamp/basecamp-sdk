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
func redactTransportError(err error, apiOrigin string) error {
	_, redacted := projectTransportError(err, apiOrigin)
	return redacted
}

// projectTransportError rebuilds err's tree with every *url.Error projected,
// reporting whether anything was. A projected *url.Error off the trusted
// origin is built from fixed parts alone: its Op as the method token net/http
// writes there, its URL as the origin, its cause replaced by what classifies
// the failure (the context sentinels it wrapped and its net.Error flags),
// since whatever a transport put there is text this package did not build. A
// wrapper around a projected URL is dropped in favour of the projection, and
// a multi-error is rebuilt from its projected members and their classified
// siblings.
func projectTransportError(err error, apiOrigin string) (projected bool, result error) {
	switch e := err.(type) { //nolint:errorlint // rebuilding the tree node by node is the point
	case nil:
		return false, nil
	case *url.Error:
		trusted := trustedURL(e.URL, apiOrigin)
		projectedURL := projectURL(e.URL, trusted)
		if !trusted {
			stand, _ := classifyFailure(e)
			return true, &url.Error{Op: transportOp(e.Op), URL: projectedURL, Err: stand}
		}
		innerProjected, inner := projectTransportError(e.Err, apiOrigin)
		if projectedURL == e.URL && !innerProjected {
			return false, err
		}
		return true, &url.Error{Op: transportOp(e.Op), URL: projectedURL, Err: inner}
	case interface{ Unwrap() []error }:
		members := e.Unwrap()
		kept := make([]error, 0, len(members))
		for _, member := range members {
			if memberProjected, projectedMember := projectTransportError(member, apiOrigin); memberProjected {
				projected = true
				kept = append(kept, projectedMember)
			} else if stand, classified := classifyFailure(member); classified {
				kept = append(kept, stand)
			}
		}
		if !projected {
			return false, err
		}
		return true, errors.Join(kept...)
	case interface{ Unwrap() error }:
		causeProjected, projectedCause := projectTransportError(e.Unwrap(), apiOrigin)
		if !causeProjected {
			return false, err
		}
		return true, projectedCause
	}
	// An error can expose a *url.Error through an As method without unwrapping
	// to it; its own rendering is then text this package cannot vouch for, and
	// the transport error it exposes is what is kept, projected.
	if exposed, ok := errors.AsType[*url.Error](err); ok {
		_, projectedExposed := projectTransportError(exposed, apiOrigin)
		return true, projectedExposed
	}
	return false, err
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
	if urlErr, ok := errors.AsType[*url.Error](err); ok && req != nil && req.URL != nil && urlErr.URL != req.URL.String() {
		return ""
	}
	return apiOrigin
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
// reports whether the failure had any of those to carry.
func classifyFailure(err error) (stand *transportFailureError, classified bool) {
	stand = &transportFailureError{sentinel: contextSentinels(err)}
	if netErr, ok := errors.AsType[net.Error](err); ok {
		stand.timeout, stand.temporary = netErr.Timeout(), netErr.Temporary()
		classified = true
	}
	return stand, classified || stand.sentinel != nil
}

// contextSentinels is every bare context sentinel err wraps: one, both
// joined, or nil.
func contextSentinels(err error) error {
	var sentinels []error
	for _, sentinel := range []error{context.Canceled, context.DeadlineExceeded} {
		if errors.Is(err, sentinel) {
			sentinels = append(sentinels, sentinel)
		}
	}
	return errors.Join(sentinels...)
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
