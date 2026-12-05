package basecamp

import "net/http"

// jarTransport applies the cookie jar of a client given with WithHTTPClient.
// It sends the jar's cookies, and stores the cookies a response sets, only
// on a request with the origin its redirect chain started at: a hop that
// leaves that origin carries no credential (SPEC §13 "Redirect Handling"),
// and a jar's cookies would otherwise follow it to another port of the same
// host, or to any host their Domain covers.
type jarTransport struct {
	jar   http.CookieJar
	inner http.RoundTripper
}

func (t *jarTransport) RoundTrip(req *http.Request) (*http.Response, error) {
	if !isSameOrigin(req.URL.String(), chainOrigin(req).URL.String()) {
		return t.inner.RoundTrip(req)
	}
	out := req
	if cookies := t.jar.Cookies(req.URL); len(cookies) > 0 {
		out = req.Clone(req.Context()) // a RoundTripper must not modify req
		for _, c := range cookies {
			out.AddCookie(c)
		}
	}
	resp, err := t.inner.RoundTrip(out)
	if err == nil {
		if rc := resp.Cookies(); len(rc) > 0 {
			t.jar.SetCookies(req.URL, rc)
		}
	}
	return resp, err
}

// chainOrigin returns the first request of req's redirect chain: net/http
// sets Response on each redirected request to the 3xx that caused it.
func chainOrigin(req *http.Request) *http.Request {
	first := req
	for first.Response != nil && first.Response.Request != nil {
		first = first.Response.Request
	}
	return first
}
