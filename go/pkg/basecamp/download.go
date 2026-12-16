package basecamp

import (
	"context"
	"errors"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/http/httptrace"
	"net/url"
	"path"
	"strings"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/basecamp/internal/devhosts"
	"github.com/basecamp/basecamp-sdk/go/pkg/basecamp/internal/redirectguard"
)

// fetchSignedDownload fetches content from a signed download URL (e.g., S3).
// Uses the bare transport (no loggingTransport, no auth headers) and no
// client-level timeout, which would cap the whole transfer and kill a large
// download still progressing: a stall watchdog bounds every phase where no
// bytes move instead (signed_stall.go), and the body it returns runs that
// watchdog only while the caller is reading it. It follows
// no redirect: the signed URL is the one destination the API host named, and
// a redirect from it is surfaced, not dialled (SPEC §14 "Hop-2 Redirect Policy").
func (c *Client) fetchSignedDownload(ctx context.Context, downloadURL string) (*http.Response, error) {
	// Fails the hop when no bytes move for the stall bound, in any phase. Its
	// context outlives this call on success: the body returned carries it and
	// releases it on Close.
	hop, watchdog := startSignedWatchdog(ctx, c.signedStallLimit())
	hop = httptrace.WithClientTrace(hop, &httptrace.ClientTrace{
		WroteRequest: func(httptrace.WroteRequestInfo) { watchdog.enter(signedAwaiting) },
	})
	req, err := http.NewRequestWithContext(hop, "GET", downloadURL, nil)
	if err != nil {
		watchdog.stop()
		// SPEC §9: the construction error renders the signed URL — fixed
		// message, nothing chained.
		return nil, errors.New("failed to create download request")
	}

	// The SDK-built transport, never WithTransport's or the WithHTTPClient
	// client's: a caller's transport may add a credential to every request
	// it sends, and the signed URL's host gets none (SPEC §14 "Two-Hop
	// Algorithm"). Bare, so no hook or logger sees the signed URL.
	transport := c.signedTransport
	if transport == nil {
		transport = newSignedTransport()
	}
	httpClient := &http.Client{
		Transport: redirectguard.Transport{Inner: transport},
		Timeout:   0, // no client-level timeout — streaming owned by caller
		// Same policy as the authenticated hop and every other response-
		// steerable hop in the SDK. Without this, net/http's default follows
		// up to ten redirects wherever the storage host points, and the caller
		// receives the final body as if it were the requested file (#805).
		CheckRedirect: func(*http.Request, []*http.Request) error {
			return http.ErrUseLastResponse
		},
	}

	resp, err := httpClient.Do(req) // #nosec G704 -- SDK HTTP client: URL is caller-configured
	if err != nil {
		watchdog.stop()
		// SPEC §9: the transport error renders the signed URL, so neither its
		// text nor the error itself survives. The bare context sentinel is
		// chained when one applies, so errors.Is classification still works.
		// A stall is checked first: it ended the hop by cancelling its
		// context, which would otherwise read as a cancellation. Then the
		// transport's own bounds, as the process set them (dial, TLS
		// handshake, response headers) and the stdlib's proxy CONNECT
		// minute, which lapses as DeadlineExceeded with the caller's context
		// live, named by phase.
		if s := watchdog.stalled(hop); s != nil {
			return nil, signedTimeout(s)
		}
		if ctxErr := ctx.Err(); ctxErr != nil {
			// The caller's cancellation or deadline, whatever cause it was
			// given, propagates as its bare sentinel.
			return nil, ctxErr
		}
		if isTimeout(err) {
			return nil, signedTimeout(&signedTimeoutError{phase: watchdog.current()})
		}
		if sentinel := contextSentinel(err); sentinel != nil {
			if ctx.Err() != nil {
				return nil, sentinel // the caller's cancellation propagates unwrapped
			}
			return nil, fmt.Errorf("failed to download file: %w", sentinel)
		}
		return nil, errors.New("failed to download file")
	}

	watchdog.enter(signedReceiving)
	watchdog.pause() // until the caller reads the body
	resp.Body = &signedBody{rc: resp.Body, hop: hop, w: watchdog}

	if isRedirectStatus(resp.StatusCode) {
		_ = resp.Body.Close()
		return nil, ErrAPI(resp.StatusCode, fmt.Sprintf("redirect %d on the signed download hop is not followed", resp.StatusCode))
	}

	if resp.StatusCode < 200 || resp.StatusCode >= 300 {
		_ = resp.Body.Close()
		return nil, ErrAPI(resp.StatusCode, fmt.Sprintf("download failed with status %d", resp.StatusCode))
	}

	return resp, nil
}

// DownloadURL fetches file content from any API-routable download URL.
//
// Handles the full download flow: URL rewriting to the configured API host,
// authenticated first hop (which typically 302s to a signed download URL),
// and unauthenticated second hop to fetch the actual file content. Common
// inputs include storage blob URLs from <bc-attachment> elements and any
// other signed-download URL that routes through the API. Neither hop follows
// a redirect on its own: hop 1's is the dispatch to hop 2, and a redirect on
// hop 2 is an error (SPEC §14 "Hop-2 Redirect Policy").
//
// The caller is responsible for closing the returned Body.
func (ac *AccountClient) DownloadURL(ctx context.Context, rawURL string) (result *DownloadResult, err error) {
	// Validation
	if rawURL == "" {
		return nil, ErrUsage("download URL is required")
	}
	parsed, parseErr := url.Parse(rawURL)
	if parseErr != nil || !parsed.IsAbs() {
		return nil, ErrUsage("download URL must be an absolute URL")
	}
	if parsed.Scheme != "http" && parsed.Scheme != "https" {
		return nil, ErrUsage("download URL must use HTTP or HTTPS scheme")
	}

	// Operation hooks
	op := OperationInfo{
		Service: "Account", Operation: "DownloadURL",
		ResourceType: "download", IsMutation: false,
	}
	if gater, ok := ac.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return
		}
	}
	start := time.Now()
	ctx = ac.parent.hooks.OnOperationStart(ctx, op)
	defer func() { ac.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	return ac.parent.fetchAPIDownload(ctx, rawURL)
}

type apiDownloadResponse struct {
	Response   *http.Response
	requestURL string
}

// requestAPIDownload owns only the authenticated hop, including its retry
// policy. Keeping it separate lets ResolveDownloadURL stop before any file
// bytes are requested from storage. Network errors and 429/502/503/504
// retry with exponential backoff, honoring Retry-After; 500 never retries.
// An app executor owns retries when present. Callers own operation hooks,
// response-status mapping and closing Body, including a direct 2xx body.
func (c *Client) requestAPIDownload(ctx context.Context, rawURL string) (*apiDownloadResponse, error) {
	parsed, err := url.Parse(rawURL)
	if err != nil {
		return nil, ErrUsage("download URL must be a valid URL")
	}
	// Defense-in-depth: AccountClient.DownloadURL already validates user input,
	// but UploadsService.Download passes upload.download_url straight from the
	// API response. Reject relative or non-http(s) URLs here so a malformed
	// field can't silently collapse to requesting the API base root.
	if !parsed.IsAbs() || (parsed.Scheme != "http" && parsed.Scheme != "https") {
		return nil, ErrUsage("download URL must be an absolute http or https URL")
	}

	baseURL, baseErr := url.Parse(c.cfg.BaseURL)
	if baseErr != nil {
		return nil, fmt.Errorf("invalid base URL: %w", baseErr)
	}
	rewritten := &url.URL{
		Scheme:   baseURL.Scheme,
		Host:     baseURL.Host,
		Path:     parsed.Path,
		RawQuery: parsed.RawQuery,
		Fragment: parsed.Fragment,
	}
	rewrittenURL := rewritten.String()
	// Hooks and logs render this flow's URL as origin+path only (SPEC §9): the
	// caller's URL can smuggle a signed query through the rewrite into hop 1.
	displayURL := (&url.URL{Scheme: rewritten.Scheme, Host: rewritten.Host, Path: rewritten.Path}).String()
	// loggingTransport applies the same projection to the request hooks it
	// fires for these requests.
	hopCtx := markDownloadRequest(ctx)

	apiClient := &http.Client{
		Transport: c.httpClient.Transport, // loggingTransport — fires hooks
		Timeout:   0,                      // no client-level timeout — body may be streamed on direct 2xx
		CheckRedirect: func(*http.Request, []*http.Request) error {
			return http.ErrUseLastResponse
		},
	}

	// MaxRetries is the total attempt count for this loop, matching
	// Client.doRequestURL's iteration — including its floor: a cap of 0 means
	// "no retries — exactly one attempt", not "no request" (SPEC §2 validation
	// step 4). The loop is pre-check, so without the floor a 0 cap would send
	// nothing at all. On
	// exhaustion, the last per-attempt error is returned directly. Retry-
	// eligible statuses are aligned with the main GET loop's @retryable set:
	// 429 (rate limit) and 502/503/504 (gateway errors), plus transport
	// errors. 500 and other non-@retryable 5xx fall through to the dispatch
	// switch and surface as errors without retry.
	maxAttempts := max(c.httpOpts.MaxRetries, 1)
	if c.executor != nil {
		// SPEC §13 "Request Executor": hop 1 is one execute; hop 2 below
		// stays on the bare transport.
		maxAttempts = 1
	}

	var resp *http.Response
	var lastErr error
	for attempt := 1; attempt <= maxAttempts; attempt++ {
		attemptCtx := contextWithAttempt(hopCtx, attempt)

		req, reqErr := http.NewRequestWithContext(attemptCtx, "GET", rewrittenURL, nil)
		if reqErr != nil {
			// SPEC §9: the construction error renders the URL — fixed message,
			// nothing chained.
			return nil, errors.New("failed to create request")
		}
		var (
			r     *http.Response
			doErr error
		)
		if c.executor != nil {
			req.Header.Set("User-Agent", c.userAgent)
			r, doErr = c.execute(req)
			if doErr != nil {
				// Already mapped (SPEC §13): never retried, cancellation unwrapped.
				return nil, doErr
			}
		} else {
			if authErr := c.authenticate(attemptCtx, req); authErr != nil {
				return nil, authErr
			}
			req.Header.Set("User-Agent", c.userAgent)

			r, doErr = apiClient.Do(req) // #nosec G704 -- SDK HTTP client: URL is caller-configured
		}

		var retryAfter int
		switch {
		case doErr != nil:
			lastErr = downloadTransportError(ctx.Err(), doErr)
		case containsStatus(downloadRetryOn(), r.StatusCode):
			// Read only the prefix checkResponse needs for the error message,
			// then drain the remainder up to MaxErrorBodyBytes so the
			// connection can return to the keep-alive pool before the next
			// retry. Reading everything up front would allocate up to 1 MB
			// per retry even though we only consume ~1 KB of it.
			bodyForErr, _ := io.ReadAll(io.LimitReader(r.Body, int64(maxErrorMessageLen*2)))
			_, _ = io.Copy(io.Discard, io.LimitReader(r.Body, MaxErrorBodyBytes))
			_ = r.Body.Close()
			lastErr = checkResponse(r, bodyForErr)
			// Honoured at every status in the hop-1 set, not at 429 alone
			// (SPEC §14 "Hop-1 Retry"), and read off the mapped error rather
			// than parsed again: one parse feeds both the sleep and the
			// error's field (SPEC §6), so the OnRetry hook sees the delay the
			// loop takes. A second parse of an HTTP-date could cross a
			// whole-second boundary and report one second less.
			var mapped *Error
			if errors.As(lastErr, &mapped) {
				retryAfter = mapped.RetryAfter
			}
		default:
			resp = r
		}

		if resp != nil {
			break
		}

		if attempt >= maxAttempts {
			return nil, lastErr
		}

		delay := c.backoffDelay(attempt)
		if retryAfter > 0 {
			delay = time.Duration(retryAfter) * time.Second
		}
		info := RequestInfo{Method: "GET", URL: displayURL, Attempt: attempt}
		c.hooks.OnRetry(ctx, info, attempt+1, lastErr)
		c.logger.Debug("retrying download request", "attempt", attempt, "maxRetries", maxAttempts, "delay", delay, "error", lastErr)

		// Same order as Client.doRequestURL's wait, for the same reason: a
		// select with both cases ready picks pseudo-randomly, and OnRetry has
		// just run. A hook that cancels there, with the delay already elapsed,
		// would otherwise see the timer win and one more request go out on a
		// dead context. Check the context first, where nothing competes.
		if err := ctx.Err(); err != nil {
			return nil, err
		}
		select {
		case <-ctx.Done():
			return nil, ctx.Err()
		case <-time.After(delay):
		}
	}

	if resp == nil {
		// Unreachable: maxAttempts is floored at 1, so the loop always runs,
		// and every iteration either returns or assigns resp. It used to be
		// reachable — a directly-struct-built Client with a zero MaxRetries
		// skipped the loop entirely and landed here — which the floor now
		// prevents at the source. Kept so that an edit to the loop's exit
		// conditions surfaces as this error rather than a nil dereference two
		// lines below.
		return nil, ErrUsage("download aborted: retry loop made no attempt")
	}

	return &apiDownloadResponse{Response: resp, requestURL: rewrittenURL}, nil
}

// fetchAPIDownload uses the shared authenticated hop, then either returns
// the direct body or fetches the signed location without credentials.
// Callers own operation hooks and must close the returned file body.
func (c *Client) fetchAPIDownload(ctx context.Context, rawURL string) (*DownloadResult, error) {
	response, err := c.requestAPIDownload(ctx, rawURL)
	if err != nil {
		return nil, err
	}
	resp, rewrittenURL := response.Response, response.requestURL
	switch {
	case isRedirectStatus(resp.StatusCode):
		location := resp.Header.Get("Location")
		// An app executor's response has not been through the SDK's
		// transport, so an unparsable Location can still arrive here. It is
		// refused before its body is read, as redirectguard.Strip does, so a
		// stalled body can't hold the error back.
		if _, parseErr := url.Parse(location); location == "" || parseErr != nil {
			_ = resp.Body.Close()
			return nil, ErrAPI(resp.StatusCode, fmt.Sprintf("redirect %d with no Location header, or one that does not parse", resp.StatusCode))
		}
		// Drain the redirect body up to MaxErrorBodyBytes before close so the
		// underlying connection can return to the keep-alive pool for hop 2.
		// net/http requires reading to EOF for connection reuse; the cap
		// guards against an adversarial server sending unbounded bytes.
		_, _ = io.Copy(io.Discard, io.LimitReader(resp.Body, MaxErrorBodyBytes))
		_ = resp.Body.Close()
		resolvedLocation := resolveURL(rewrittenURL, location)
		if u, err := url.Parse(resolvedLocation); err == nil && u.User != nil {
			// net/http would send the userinfo as Basic auth, a credential
			// the storage host must not get (SPEC §14 "Two-Hop Algorithm").
			return nil, unfollowedRedirectError(resp, resp.Header.Get(requestIDHeader), parseRetryAfter(resp.Header.Get("Retry-After")))
		}
		if err := checkHopTwoScheme(rewrittenURL, resolvedLocation, c.devHosts); err != nil {
			return nil, err
		}

		signedResp, signedErr := c.fetchSignedDownload(ctx, resolvedLocation) //nolint:bodyclose // body ownership transfers to caller via DownloadResult
		if signedErr != nil {
			return nil, signedErr
		}
		return &DownloadResult{
			Body:          signedResp.Body,
			ContentType:   signedResp.Header.Get("Content-Type"),
			ContentLength: signedResp.ContentLength,
			Filename:      filenameFromURL(rawURL),
		}, nil

	case resp.StatusCode >= 200 && resp.StatusCode < 300:
		return &DownloadResult{
			Body:          resp.Body,
			ContentType:   resp.Header.Get("Content-Type"),
			ContentLength: resp.ContentLength,
			Filename:      filenameFromURL(rawURL),
		}, nil

	default:
		body, _ := io.ReadAll(io.LimitReader(resp.Body, maxErrorMessageLen*2))
		_ = resp.Body.Close()
		// Align the Retryable flag with Client.singleRequest's classification
		// for statuses outside the retry loop's set: 500 surfaces as non-
		// retryable, mirroring ErrAPI(500, "Server error (500)"). checkResponse
		// would otherwise mark all 5xx as Retryable=true, which contradicts
		// the fact that this loop intentionally did not retry 500.
		if resp.StatusCode == http.StatusInternalServerError {
			return nil, ErrAPI(500, "Server error (500)")
		}
		return nil, checkResponse(resp, body)
	}
}

// checkHopTwoScheme refuses a plain-http signed URL before it is dialled
// unless its host is localhost, or hop 1 was itself plain http and its host is
// a listed development host (SPEC §9 "Development Hosts"): an https API handing
// out a plain-http signed URL elsewhere is a downgrade, and the signature is a
// credential. Parity with Rust's hop 2. The error names the origin alone.
func checkHopTwoScheme(hopOneURL, target string, dev *devhosts.Set) error {
	// An unparsable target is left to the request builder, which refuses it.
	u, parseErr := url.Parse(target)
	var refusal error
	if parseErr == nil && strings.EqualFold(u.Scheme, "http") && !isLocalhost(target) {
		base, baseErr := url.Parse(hopOneURL)
		if baseErr != nil || !strings.EqualFold(base.Scheme, "http") || !permitsCleartext(target, dev) {
			refusal = ErrUsage("download redirect to an insecure origin: " + (&url.URL{Scheme: "http", Host: u.Host}).String())
		}
	}
	return refusal
}

// downloadNetworkError wraps a download transport failure per SPEC §9: the
// transport's rendering carries the request URL, which on this flow can bear a
// signed credential, so the message and hint are fixed — unlike ErrNetwork,
// whose hint is the cause's own text — and the cause is projected to the bare
// context sentinel (shouldTripCircuit and callers' errors.Is still classify
// cancellation) or severed.
func downloadNetworkError(doErr error) *Error {
	return &Error{
		Code:      CodeNetwork,
		Message:   "Network error",
		Hint:      "Check your network connection",
		Retryable: true,
		Cause:     contextSentinel(doErr),
	}
}

// downloadTransportError is what a download's transport failure becomes: the
// bare context sentinel when the caller's ctx was canceled or ran out (its
// cancellation propagates unwrapped), the opaque network error otherwise,
// with any context sentinel as its cause (SPEC §9). Neither renders the
// signed URL.
// ctxErr is the request context's Err().
func downloadTransportError(ctxErr, err error) error {
	if sentinel := contextSentinel(err); sentinel != nil && ctxErr != nil {
		return sentinel
	}
	return downloadNetworkError(err)
}

// contextSentinel projects err to the bare context sentinel it wraps, or nil.
func contextSentinel(err error) error {
	switch {
	case errors.Is(err, context.Canceled):
		return context.Canceled
	case errors.Is(err, context.DeadlineExceeded):
		return context.DeadlineExceeded
	}
	return nil
}

// isTimeout reports whether err is a transport timeout: a net.Error that says
// so, or a deadline the transport set itself.
func isTimeout(err error) bool {
	var ne net.Error
	return errors.Is(err, context.DeadlineExceeded) || (errors.As(err, &ne) && ne.Timeout())
}

// isRedirectStatus reports whether status is one of the redirects the
// download flow dispatches on (SPEC §14 step 3d) — and, on hop 2, refuses.
func isRedirectStatus(status int) bool {
	switch status {
	case http.StatusMovedPermanently, http.StatusFound, http.StatusSeeOther,
		http.StatusTemporaryRedirect, http.StatusPermanentRedirect:
		return true
	}
	return false
}

// filenameFromURL extracts a filename from the last path segment of a URL.
// Falls back to "download" if the URL is unparseable or has no path segments.
func filenameFromURL(rawURL string) string {
	u, err := url.Parse(rawURL)
	if err != nil {
		return "download"
	}
	base := path.Base(u.Path)
	if base == "" || base == "." || base == "/" {
		return "download"
	}
	unescaped, err := url.PathUnescape(base)
	if err != nil {
		return base
	}
	return unescaped
}
