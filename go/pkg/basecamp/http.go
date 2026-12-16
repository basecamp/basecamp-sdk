package basecamp

import (
	"context"
	"net"
	"net/http"
	"net/url"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/basecamp/internal/redirectguard"
)

// Default values for HTTP client configuration.
// These can be overridden using functional options.
const (
	DefaultMaxRetries = 3
	DefaultBaseDelay  = 1 * time.Second
	DefaultMaxJitter  = 100 * time.Millisecond
	DefaultTimeout    = 30 * time.Second
	DefaultMaxPages   = 10000
)

// MaxBackoffDelay is the ceiling on the exponential backoff term (SPEC §7,
// "Backoff Ceiling"). Jitter is added after the clamp, so the longest single
// backoff sleep is MaxBackoffDelay + MaxJitter.
//
// It matches the generated client's RetryConfig.MaxDelay, which has capped at
// 30s since that retry loop was first templated; #577 generalized the value to
// every backoff site in every SDK.
const MaxBackoffDelay = 30 * time.Second

// HTTPOptions configures the HTTP client behavior.
type HTTPOptions struct {
	// Timeout is the request timeout (default: 30s).
	Timeout time.Duration

	// MaxRetries is the total attempt count for retryable requests (default: 3;
	// 0 means no retry, exactly one attempt — NewClient panics only on a
	// negative value). It governs the raw GET and download loops here and the
	// generated client's retry loop behind every typed operation.
	// POST/PUT/DELETE on the raw path make one attempt plus one retry after a
	// successful token refresh.
	MaxRetries int

	// BaseDelay is the initial backoff delay (default: 1s).
	BaseDelay time.Duration

	// MaxJitter is the maximum random jitter to add to delays (default: 100ms).
	MaxJitter time.Duration

	// MaxPages is the maximum pages to fetch in GetAll (default: 10000).
	MaxPages int

	// Transport is the HTTP transport to use. If nil, a default transport
	// with sensible connection pooling is created.
	Transport http.RoundTripper
}

// DefaultHTTPOptions returns HTTPOptions with sensible defaults.
func DefaultHTTPOptions() HTTPOptions {
	return HTTPOptions{
		Timeout:    DefaultTimeout,
		MaxRetries: DefaultMaxRetries,
		BaseDelay:  DefaultBaseDelay,
		MaxJitter:  DefaultMaxJitter,
		MaxPages:   DefaultMaxPages,
	}
}

// WithTimeout sets the HTTP request timeout. It takes precedence over the
// Timeout of a client given with WithHTTPClient.
func WithTimeout(d time.Duration) ClientOption {
	return func(c *Client) {
		c.httpOpts.Timeout = d
		c.timeoutSet = true
	}
}

// WithMaxRetries sets the total attempt count for retryable requests: the raw
// Get/GetAll and download paths, and the generated client's own retry loop
// behind every typed operation.
//
// The count includes the initial request, so 3 means one attempt plus two
// retries. Zero is legal and means "no retries — exactly one attempt"; every
// loop floors the cap at one, so a request is always made. Only a negative
// value is a configuration error, and NewClient panics on it.
func WithMaxRetries(n int) ClientOption {
	return func(c *Client) {
		c.httpOpts.MaxRetries = n
	}
}

// WithBaseDelay sets the initial backoff delay.
func WithBaseDelay(d time.Duration) ClientOption {
	return func(c *Client) {
		c.httpOpts.BaseDelay = d
	}
}

// WithMaxJitter sets the maximum random jitter to add to delays.
func WithMaxJitter(d time.Duration) ClientOption {
	return func(c *Client) {
		c.httpOpts.MaxJitter = d
	}
}

// WithMaxPages sets the maximum pages to fetch in GetAll.
func WithMaxPages(n int) ClientOption {
	return func(c *Client) {
		c.httpOpts.MaxPages = n
	}
}

// WithTransport sets a custom HTTP transport. It takes precedence over the
// Transport of a client given with WithHTTPClient. It carries API requests
// and authorization discovery, never a redirect to another origin nor the
// signed download, since it may add a credential the SDK cannot strip: a cross-origin redirect of an API request is refused (the
// 3xx surfaces as an api_error *Error), and download hop 2 goes to the signed
// URL on a transport the SDK builds. WithTransport(nil) selects the SDK's
// default transport, on which a cross-origin hop is followed without its
// credentials (SPEC §13 "Redirect Handling").
func WithTransport(t http.RoundTripper) ClientOption {
	return func(c *Client) {
		c.httpOpts.Transport = t
		c.transportSet = true
	}
}

// newDefaultTransport creates an HTTP transport with sensible defaults.
// It clones http.DefaultTransport to preserve proxy settings, HTTP/2, TLS config.
func newDefaultTransport() http.RoundTripper {
	// Clone DefaultTransport to preserve proxy, HTTP/2, dial timeouts, TLS.
	// A program that replaced it with a RoundTripper of its own gets net/http's
	// stock settings instead of a panic.
	var t *http.Transport
	if dt, ok := http.DefaultTransport.(*http.Transport); ok && dt != nil {
		t = dt.Clone()
	} else {
		t = &http.Transport{
			Proxy:                 http.ProxyFromEnvironment,
			DialContext:           (&net.Dialer{Timeout: 30 * time.Second, KeepAlive: 30 * time.Second}).DialContext,
			ForceAttemptHTTP2:     true,
			TLSHandshakeTimeout:   10 * time.Second,
			ExpectContinueTimeout: 1 * time.Second,
		}
	}
	t.MaxIdleConns = 100
	t.MaxIdleConnsPerHost = 10
	t.IdleConnTimeout = 90 * time.Second
	return t
}

// attemptKey is the context key for tracking request attempt number.
type attemptKey struct{}

// contextWithAttempt adds the request attempt number to the context.
func contextWithAttempt(ctx context.Context, attempt int) context.Context {
	return context.WithValue(ctx, attemptKey{}, attempt)
}

// attemptFromContext extracts the attempt number from context (defaults to 1).
func attemptFromContext(ctx context.Context) int {
	if v := ctx.Value(attemptKey{}); v != nil {
		if attempt, ok := v.(int); ok {
			return attempt
		}
	}
	return 1
}

// downloadRequestKey is the context key marking a download hop-1 request, so
// loggingTransport renders its URL as origin+path only (SPEC §9): the
// caller-supplied download URL can smuggle a signed query into that hop.
type downloadRequestKey struct{}

// markDownloadRequest marks the context as belonging to a download hop-1 request.
func markDownloadRequest(ctx context.Context) context.Context {
	return context.WithValue(ctx, downloadRequestKey{}, true)
}

// isDownloadRequest reports whether the context carries the download marker.
func isDownloadRequest(ctx context.Context) bool {
	v, _ := ctx.Value(downloadRequestKey{}).(bool)
	return v
}

// loggingTransport wraps an http.RoundTripper to log requests and responses,
// and calls observability hooks for all HTTP requests (including generated client).
// It holds a pointer to the client so it can access the current logger and hooks.
type loggingTransport struct {
	inner  http.RoundTripper
	client *Client
}

// RoundTrip implements http.RoundTripper with logging and hooks.
func (t *loggingTransport) RoundTrip(req *http.Request) (*http.Response, error) {
	// A download hop-1 request is projected for hooks and logs (SPEC §9): its
	// URL as origin+path only, and a transport failure as the fixed network
	// error, since *url.Error renders the URL it failed on. A hop net/http
	// followed is heard as its origin alone, and its failure as its
	// classification: the redirect target is wherever the API pointed, a
	// storage URL signed in its query or its path, on the API's host or
	// another. Every other request URL is one the SDK built and carries no
	// credential (the token rides in the Authorization header), so hooks and
	// logs get it whole.
	download := isDownloadRequest(req.Context())
	hop := !download && isHop(req)
	displayURL := displayURLFor(req.URL, download)
	if hop {
		displayURL = projectURL(displayURL, false)
	}

	// Call hooks before request
	info := RequestInfo{
		Method:  req.Method,
		URL:     displayURL,
		Attempt: attemptFromContext(req.Context()),
	}
	hookCtx := t.client.hooks.OnRequestStart(req.Context(), info)
	startTime := time.Now()

	// Update request context with hook context for trace propagation
	req = req.WithContext(hookCtx)

	// Track result for hooks
	var result RequestResult
	defer func() {
		result.Duration = time.Since(startTime)
		t.client.hooks.OnRequestEnd(hookCtx, info, result)
	}()

	// Log request if logger is enabled
	if t.client.logger != nil {
		t.client.logger.Debug("http request",
			"method", req.Method,
			"url", displayURL)
	}

	resp, err := t.inner.RoundTrip(req)
	if err == nil {
		redirectguard.Strip(req, resp)
	}

	// Record result
	if err != nil {
		result.Error = err
		switch {
		case download:
			result.Error = downloadTransportError(req.Context().Err(), err)
		case hop:
			// A transport's failure is text this package cannot vouch for: a
			// *url.Error of its own, or a message interpolating the URL.
			result.Error, _ = classifyFailure(err)
		}
	} else {
		result.StatusCode = resp.StatusCode
		// Carried at every status, as the error's field is (SPEC §6): the
		// resilience hook decides for itself which statuses it acts on.
		result.RetryAfter = parseRetryAfter(resp.Header.Get("Retry-After"))
		// Log response if logger is enabled
		if t.client.logger != nil {
			t.client.logger.Debug("http response",
				"status", resp.StatusCode)
		}
	}

	return resp, err
}

// displayURLFor is u as hooks and logs show it: whole, or origin+path only
// for a download, whose signed URL may carry a credential in its query.
func displayURLFor(u *url.URL, download bool) string {
	if download {
		return (&url.URL{Scheme: u.Scheme, Host: u.Host, Path: u.Path}).String()
	}
	return u.String()
}
