package basecamp

import "net/http"

// dropUnparsableLocation removes a redirect's Location when net/http could not
// parse it. http.Client.Do parses the Location of a 301, 302, 303, 307 or 308
// before any CheckRedirect runs, and on failure discards the response and
// returns a *url.Error quoting the whole header, which may carry a signed
// URL. With the header gone the client hands the 3xx back as it does any
// redirect without a Location, so the status survives as the redirect's
// api_error (SPEC §13 "Redirect Handling") and nothing of the Location is
// rendered (SPEC §9). The test is net/http's own: the hop's URL parsing the
// header's first value.
func dropUnparsableLocation(req *http.Request, resp *http.Response) {
	if resp == nil || req == nil || req.URL == nil || !isRedirectStatus(resp.StatusCode) {
		return
	}
	loc := resp.Header.Get("Location")
	if loc == "" {
		return
	}
	if _, err := req.URL.Parse(loc); err != nil {
		resp.Header.Del("Location")
	}
}

// unparsableLocationGuard applies dropUnparsableLocation to every response of
// a transport the SDK sends through without loggingTransport: download hop 2.
type unparsableLocationGuard struct {
	inner http.RoundTripper
}

func (g unparsableLocationGuard) RoundTrip(req *http.Request) (*http.Response, error) {
	resp, err := g.inner.RoundTrip(req)
	if err == nil {
		dropUnparsableLocation(req, resp)
	}
	return resp, err
}
