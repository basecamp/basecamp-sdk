// Package redirectguard answers, at the wire, a redirect whose Location
// net/http cannot parse.
//
// http.Client.Do parses the Location of a 301, 302, 303, 307 or 308 before any
// CheckRedirect runs. On failure it discards the response and returns a
// *url.Error quoting the whole header, which may carry a signed URL, so the
// status is lost and the Location is rendered. Strip removes such a Location,
// and the body that commonly echoes it, so the client hands the 3xx back as
// it does any redirect without a Location: the caller maps the status as it
// maps every unfollowed redirect (SPEC §9, §13 "Redirect Handling", §14, §16).
package redirectguard

import "net/http"

// Strip removes resp's Location, and its body, when req's URL cannot parse
// it: net/http's own test, on the header's first value.
func Strip(req *http.Request, resp *http.Response) {
	if resp == nil || req == nil || req.URL == nil {
		return
	}
	switch resp.StatusCode {
	case http.StatusMovedPermanently, http.StatusFound, http.StatusSeeOther,
		http.StatusTemporaryRedirect, http.StatusPermanentRedirect:
	default:
		return
	}
	loc := resp.Header.Get("Location")
	if loc == "" {
		return
	}
	if _, err := req.URL.Parse(loc); err == nil {
		return
	}
	resp.Header.Del("Location")
	// Closed unread: a redirect page echoes its Location, and a body that
	// stalls must not hold the status back from the caller.
	if resp.Body != nil {
		_ = resp.Body.Close()
	}
	resp.Body = http.NoBody
	resp.ContentLength = 0
	resp.Header.Del("Content-Length")
}

// Transport applies Strip to every response of Inner, or of
// http.DefaultTransport when Inner is nil, as http.Client does.
type Transport struct {
	Inner http.RoundTripper
}

// RoundTrip implements http.RoundTripper.
func (t Transport) RoundTrip(req *http.Request) (*http.Response, error) {
	inner := t.Inner
	if inner == nil {
		inner = http.DefaultTransport
	}
	resp, err := inner.RoundTrip(req)
	if err == nil {
		Strip(req, resp)
	}
	return resp, err
}

// Client returns a shallow copy of c whose transport applies Strip. c is not
// changed.
func Client(c *http.Client) *http.Client {
	clone := *c
	clone.Transport = Transport{Inner: c.Transport}
	return &clone
}
