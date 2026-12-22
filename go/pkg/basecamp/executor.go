package basecamp

import (
	"context"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// Executor sends the SDK's API requests for an app that brings its own
// network runtime: its own auth and token refresh, retry policy, cache,
// identities (SPEC §13 "Request Executor"). Install one with WithExecutor.
//
// The SDK describes each request and the executor decides how to send it. A
// client on an executor never authenticates, never retries, never consults
// its ETag cache and has no redirect policy: each call, and each page of a
// walk, is exactly one Execute, whatever comes back. The SDK still builds the
// request, validates the caller's headers, fires the hooks and maps the
// response (SPEC §6) as it always does.
//
// Execute returns the final response, whatever its status: a 401, 429 or 503
// is a response, not an error. Return ErrCacheMiss (wrapped or not) for a
// cache-only request it cannot answer, ErrExecutorTimeout when it gave up
// waiting, and ctx's own error when ctx is done. Any other error is the app's
// and reaches the caller, and OnRequestEnd, unchanged: the same instance, not
// wrapped as a network error (SPEC §13), so the app's own matching on it
// still works. A *basecamp.Error it returns surfaces unchanged too; the
// default executor returns its own transport's failures as one. Download hop
// 1 is the exception: any other error there surfaces as the fixed network
// error, since a transport's error renders the signed URL (SPEC §9, §14).
// The response's Request, when
// set, names where the final response came from (after any redirect the
// executor followed); the caller of Execute closes the response body.
type Executor interface {
	Execute(ctx context.Context, req *ExecutorRequest) (*http.Response, error)
}

// ExecutorFunc adapts a function to the Executor interface.
type ExecutorFunc func(ctx context.Context, req *ExecutorRequest) (*http.Response, error)

// Execute calls f(ctx, req).
func (f ExecutorFunc) Execute(ctx context.Context, req *ExecutorRequest) (*http.Response, error) {
	return f(ctx, req)
}

var (
	// ErrCacheMiss is what an executor returns for a request carrying
	// Cache-Control: only-if-cached that it holds nothing for. The client
	// maps it to a cache_miss *Error (not retryable) that wraps it.
	ErrCacheMiss = errors.New("basecamp: cache miss")
	// ErrExecutorTimeout is what an executor returns when it gave up waiting.
	// The client maps it to a retryable network *Error that wraps it; the SDK
	// never resends, so retrying is the caller's call.
	ErrExecutorTimeout = errors.New("basecamp: executor timed out")
)

// ExecutorRequest is one API request, as the SDK built it.
type ExecutorRequest struct {
	// Operation is the SDK operation the request belongs to, as the hooks see
	// it (SPEC §12). Zero for a request made outside a service method (the
	// raw Client.Get family).
	Operation OperationInfo
	// OperationID is the generated operation's ID ("ListProjects"). Empty for
	// a request no generated operation built: a walk's later pages, the raw
	// Client.Get family and download hop 1.
	OperationID string
	// Method is the method the SDK built. It is the basis of Idempotent.
	Method string
	// URL is absolute and on the API origin; a walk's next page is
	// same-origin by SPEC §8's validation.
	URL *url.URL
	// Header holds User-Agent, Accept, Content-Type (with a body) and the
	// caller's validated headers. Never Authorization.
	Header http.Header
	// Body is nil for a request without one. JSON bodies are bytes.
	Body *RequestBody
	// Idempotent reports whether resending the request after a lost answer is
	// safe: GET, HEAD, PUT and DELETE, an operation the spec marks
	// idempotent, or a create carrying an Idempotency-Key built while the
	// client's API origin honours keys (SPEC §7 Gate 2, §13 "Idempotency
	// Keys"), whose RetryPolicy is then its declared retry block. A resend
	// of such a create must carry the same Idempotency-Key, as Header
	// already does, and may also resend a 409 whose error body's code is
	// idempotency_in_progress, as the default executor does.
	Idempotent bool
	// RetryPolicy is the operation's own SPEC §7 retry policy (§14's
	// download set on download hop 1) under the calling client's retry
	// settings. The default executor honours all of it: RetryOn,
	// MaxAttempts, BaseDelay and Backoff, so a wrapper that narrows or caps it
	// before delegating changes what it does. A zero policy (MaxAttempts 0,
	// which the SDK never sends) runs on the default executor's own
	// settings. The SDK never retries under an app executor; an executor
	// that wants the SDK's behaviour can honour it.
	RetryPolicy RetryPolicy
	// RequestOptions are the call's options (WithRequestOptions). Opaque
	// per-call values ride ctx, which Execute receives.
	RequestOptions RequestOptions

	// downloadHop marks download hop 1, set by the SDK where it builds the
	// request, so it survives a wrapper that hands the request (or a copy
	// of it) on under a context of its own.
	downloadHop bool
}

// UploadProgressReporter is implemented by an executor that declares upload
// progress (SPEC §13 "Bodies"): SupportsUploadProgress reports whether it calls
// a RequestBody's OnProgress as bytes go out. An executor that does not
// implement it declares no progress. The SDK never depends on OnProgress firing.
type UploadProgressReporter interface {
	SupportsUploadProgress() bool
}

// ExecutorSupportsUploadProgress reports whether e declares upload progress.
func ExecutorSupportsUploadProgress(e Executor) bool {
	r, ok := e.(UploadProgressReporter)
	return ok && r.SupportsUploadProgress()
}

// SupportsUploadProgress reports whether a RequestBody's OnProgress fires on
// this client's uploads: always on the default stack, and under an app
// executor only when the executor declares it. A caller that shows progress
// reads this and shows an indeterminate state otherwise.
func (c *Client) SupportsUploadProgress() bool {
	return c.executor == nil || ExecutorSupportsUploadProgress(c.executor)
}

// RetryPolicy is an operation's SPEC §7 retry policy, from the spec's
// per-operation x-basecamp-retry values (behavior-model.json).
type RetryPolicy struct {
	// MaxAttempts is the total attempts, first included: 1 when the request
	// is not retry-eligible (not idempotent).
	MaxAttempts int
	// RetryOn is the statuses the default executor retries.
	RetryOn []int
	// BaseDelay is the delay before the first retry.
	BaseDelay time.Duration
	// Backoff is the delay curve: "exponential", "linear" or "constant". A
	// Retry-After on a retried status replaces the computed delay.
	Backoff string
}

// SPEC §7's defaults, for a request no operation declares a policy for.
const (
	defaultRetryAttempts  = 3
	defaultRetryBaseDelay = time.Second
	defaultRetryBackoff   = "exponential"
)

// retryPolicyFor is the policy the default executor applies to a request for
// operationID: the operation's declared values, or §7's defaults for a request
// outside one (a walk's later pages, the raw Client.Get family).
func retryPolicyFor(operationID string, idempotent bool) RetryPolicy {
	p := RetryPolicy{
		MaxAttempts: defaultRetryAttempts,
		RetryOn:     []int{http.StatusTooManyRequests, http.StatusBadGateway, http.StatusServiceUnavailable, http.StatusGatewayTimeout},
		BaseDelay:   defaultRetryBaseDelay,
		Backoff:     defaultRetryBackoff,
	}
	if operationID != "" {
		p.RetryOn = []int{http.StatusTooManyRequests, http.StatusServiceUnavailable}
		if declared, ok := generated.GetOperationRetryOn(operationID); ok {
			p.RetryOn = declared
		}
		if m, ok := generated.GetOperationRetryMax(operationID); ok && m > 0 {
			p.MaxAttempts = m
		}
		if ms, backoff, ok := generated.GetOperationRetryDelay(operationID); ok {
			p.BaseDelay = time.Duration(ms) * time.Millisecond
			p.Backoff = backoff
		}
	}
	if !idempotent {
		p.MaxAttempts = 1
	}
	return p
}

// delay is the computed sleep before retry attempt+1 (attempt is 1-based),
// on the policy's curve, saturating at MaxBackoffDelay (SPEC §7). An unknown
// Backoff is exponential, §7's default.
func (p RetryPolicy) delay(attempt int) time.Duration {
	switch p.Backoff {
	case "constant":
		return min(max(p.BaseDelay, 0), MaxBackoffDelay)
	case "linear":
		if p.BaseDelay <= 0 {
			return 0
		}
		if int64(max(attempt, 1)) > int64(MaxBackoffDelay)/int64(p.BaseDelay) {
			return MaxBackoffDelay
		}
		return min(p.BaseDelay*time.Duration(max(attempt, 1)), MaxBackoffDelay)
	}
	return min(saturatingBackoff(p.BaseDelay, attempt), MaxBackoffDelay)
}

// clientRetryPolicy is the policy the SDK hands an executor for a request:
// the operation's (§14's set on download hop 1) under this client's retry
// settings, which are what the default stack runs on. Attempts are the
// client's cap, lowered by an operation's declared ceiling, as the default
// stack counts them; the base delay is the client's, clamped to the backoff
// ceiling, as the default stack waits.
func (c *Client) clientRetryPolicy(operationID string, idempotent, download bool) RetryPolicy {
	p := retryPolicyFor(operationID, idempotent)
	if download {
		p.RetryOn = downloadRetryOn()
	}
	p.MaxAttempts = 1
	if idempotent {
		p.MaxAttempts = max(c.httpOpts.MaxRetries, 1)
		if operationID != "" {
			if opMax, ok := generated.GetOperationRetryMax(operationID); ok && opMax > 0 && opMax < p.MaxAttempts {
				p.MaxAttempts = opMax
			}
		}
	}
	p.BaseDelay = min(max(c.httpOpts.BaseDelay, 0), MaxBackoffDelay)
	return p
}

// downloadRetryOn is SPEC §14's hop-1 retry set.
func downloadRetryOn() []int {
	return []int{http.StatusTooManyRequests, http.StatusBadGateway, http.StatusServiceUnavailable, http.StatusGatewayTimeout}
}

// isDownloadHop reports whether req is download hop 1 (DownloadURL's,
// ResolveDownloadURL's or UploadsService.Download's), by what it says it is rather than by the
// context it arrives on: the mark the SDK set on it, or, for a request a
// wrapper rebuilt from its exported fields, the operation it belongs to and
// no generated operation (Uploads.Download's metadata read has one).
func (req *ExecutorRequest) isDownloadHop() bool {
	if req.downloadHop {
		return true
	}
	if req.OperationID != "" {
		return false
	}
	op := req.Operation
	return op.Service == "Account" && (op.Operation == "DownloadURL" || op.Operation == "ResolveDownloadURL") ||
		op.Service == "Uploads" && op.Operation == "Download"
}

// NewHTTPRequest builds an *http.Request for req on ctx, with the body opened
// from its start (reporting progress when the body's OnProgress is set) and a
// GetBody that reopens it, for an executor that sends through net/http. A
// request that is not Idempotent but carries an Idempotency-Key is kept from
// net/http's own resend after a reused connection fails, to an origin not
// known to honour the key: it gets no GetBody, and a bodiless one carries its
// key under the lowercase name "idempotency-key", which net/http's replay
// check does not read (the wire is the same); req.Header still has it under
// the canonical name.
func (req *ExecutorRequest) NewHTTPRequest(ctx context.Context) (*http.Request, error) {
	if req.URL == nil {
		return nil, errors.New("basecamp: ExecutorRequest has no URL")
	}
	var body io.ReadCloser
	if req.Body != nil {
		rc, err := req.Body.Reader()
		if err != nil {
			return nil, err
		}
		body = rc
	}
	u := *req.URL
	hr, err := http.NewRequestWithContext(ctx, req.Method, u.String(), nil)
	if err != nil {
		if body != nil {
			_ = body.Close()
		}
		return nil, err
	}
	hr.URL = &u
	hr.Header = req.Header.Clone()
	if hr.Header == nil {
		hr.Header = make(http.Header)
	}
	if body != nil {
		hr.Body = body
		hr.ContentLength = req.Body.ContentLength()
		if hr.ContentLength < 0 {
			hr.ContentLength = 0 // unknown: net/http sends it chunked
		}
		if hr.ContentLength == 0 && req.Body.Bytes != nil {
			hr.Body = http.NoBody
		}
		b := req.Body
		hr.GetBody = func() (io.ReadCloser, error) { return b.Reader() }
	}
	// A request that is not Idempotent but carries an Idempotency-Key must
	// not be resent by net/http on its own after a reused connection fails,
	// to an origin not known to honour the key: with a body it gets no
	// GetBody, and without one its key goes under the lowercase name net/http
	// does not count (hideKeyFromReplay), the same bytes on the wire.
	if !req.Idempotent && carriesKey(hr.Header) {
		hideKeyFromReplay(hr)
	}
	return hr, nil
}

// WithExecutor sends every API request the client makes through e (SPEC §13
// "Request Executor"). The client then never authenticates, retries, caches
// or follows a redirect itself, so it needs no token provider: pass nil.
// NewClient refuses, with a usage *Error panic, an executor combined with
// WithTransport, WithHTTPClient, WithTransportWrapper, WithCache or
// Config.CacheEnabled, which belong to the default stack. Download hop 2 and
// the OAuth endpoints never go through e.
func WithExecutor(e Executor) ClientOption {
	return func(c *Client) {
		c.executor = e
	}
}

// validateExecutorOptions refuses the options an executor replaces.
func (c *Client) validateExecutorOptions() {
	if c.executor == nil {
		return
	}
	var conflict string
	switch {
	case c.transportSet:
		conflict = "WithTransport"
	case c.httpClientSet:
		conflict = "WithHTTPClient"
	case c.transportWrapper != nil:
		conflict = "WithTransportWrapper"
	case c.cache != nil:
		conflict = "WithCache"
	case c.cfg.CacheEnabled:
		conflict = "Config.CacheEnabled"
	}
	if conflict != "" {
		panic(ErrUsage("basecamp: WithExecutor cannot be combined with " + conflict + ": the executor owns transport and caching"))
	}
}

// operationInfoKey carries the OperationInfo a service method announced to
// OnOperationStart down to the executor (ExecutorRequest.Operation).
type operationInfoKey struct{}

func operationInfoFromContext(ctx context.Context) OperationInfo {
	op, _ := ctx.Value(operationInfoKey{}).(OperationInfo)
	return op
}

// executorHooks records each operation on its context before the caller's
// hooks see it. Installed only on a client with an executor.
type executorHooks struct{ inner Hooks }

func (h executorHooks) OnOperationStart(ctx context.Context, op OperationInfo) context.Context {
	return h.inner.OnOperationStart(context.WithValue(ctx, operationInfoKey{}, op), op)
}

func (h executorHooks) OnOperationEnd(ctx context.Context, op OperationInfo, err error, d time.Duration) {
	h.inner.OnOperationEnd(ctx, op, err, d)
}

func (h executorHooks) OnRequestStart(ctx context.Context, info RequestInfo) context.Context {
	return h.inner.OnRequestStart(ctx, info)
}

func (h executorHooks) OnRequestEnd(ctx context.Context, info RequestInfo, result RequestResult) {
	h.inner.OnRequestEnd(ctx, info, result)
}

func (h executorHooks) OnRetry(ctx context.Context, info RequestInfo, attempt int, err error) {
	h.inner.OnRetry(ctx, info, attempt, err)
}

// executorGatingHooks keeps a GatingHooks caller's gate visible.
type executorGatingHooks struct {
	hooks executorHooks
	gate  GatingHooks
}

func (h executorGatingHooks) OnOperationStart(ctx context.Context, op OperationInfo) context.Context {
	return h.hooks.OnOperationStart(ctx, op)
}

func (h executorGatingHooks) OnOperationEnd(ctx context.Context, op OperationInfo, err error, d time.Duration) {
	h.hooks.OnOperationEnd(ctx, op, err, d)
}

func (h executorGatingHooks) OnRequestStart(ctx context.Context, info RequestInfo) context.Context {
	return h.hooks.OnRequestStart(ctx, info)
}

func (h executorGatingHooks) OnRequestEnd(ctx context.Context, info RequestInfo, result RequestResult) {
	h.hooks.OnRequestEnd(ctx, info, result)
}

func (h executorGatingHooks) OnRetry(ctx context.Context, info RequestInfo, attempt int, err error) {
	h.hooks.OnRetry(ctx, info, attempt, err)
}

func (h executorGatingHooks) OnOperationGate(ctx context.Context, op OperationInfo) (context.Context, error) {
	return h.gate.OnOperationGate(ctx, op)
}

func wrapExecutorHooks(h Hooks) Hooks {
	if g, ok := h.(GatingHooks); ok {
		return executorGatingHooks{hooks: executorHooks{h}, gate: g}
	}
	return executorHooks{h}
}

// executorDoer is the generated client's HttpRequestDoer on a client with an
// executor.
type executorDoer struct{ c *Client }

func (d executorDoer) Do(req *http.Request) (*http.Response, error) {
	return d.c.execute(req)
}

// naturallyIdempotent is SPEC §7's method set.
func naturallyIdempotent(method string) bool {
	switch method {
	case http.MethodGet, http.MethodHead, http.MethodPut, http.MethodDelete:
		return true
	}
	return false
}

// execute hands req, fully built, to the client's executor once: request
// hooks around it with attempt 1, and the executor's outcome mapped (SPEC §13
// "Request Executor"). A status is returned as a response for the caller's
// usual mapping.
func (c *Client) execute(req *http.Request) (*http.Response, error) {
	ctx := req.Context()
	download := isDownloadRequest(ctx)

	u := *req.URL
	er := &ExecutorRequest{
		Operation:  operationInfoFromContext(ctx),
		Method:     req.Method,
		URL:        &u,
		Header:     req.Header.Clone(),
		Idempotent: naturallyIdempotent(req.Method),

		downloadHop: download,
	}
	if id, idempotent, ok := generated.OperationFromContext(ctx); ok {
		er.OperationID = id
		er.Idempotent = idempotent
	}
	er.RetryPolicy = c.clientRetryPolicy(er.OperationID, er.Idempotent, download)
	// A download takes no request options (SPEC §13), so its hop 1 is
	// handed none.
	if !download {
		if opts, ok := RequestOptionsFromContext(ctx); ok {
			er.RequestOptions = opts
		}
		// The policy has no effect off a GET (SPEC §13): a write is handed
		// Default, and an undeclared value is Default.
		er.RequestOptions.CachePolicy = cachePolicyOf(req)
	}
	if requestHasBody(req) {
		if rb := requestBodyOf(req.Body); rb != nil {
			er.Body = rb
		} else {
			b, err := io.ReadAll(req.Body)
			_ = req.Body.Close()
			if err != nil {
				return nil, fmt.Errorf("failed to read request body: %w", err)
			}
			er.Body = BytesBody(req.Header.Get("Content-Type"), b)
		}
	}

	displayURL := displayURLFor(req.URL, download)
	info := RequestInfo{Method: req.Method, URL: displayURL, Attempt: 1}
	hookCtx := c.hooks.OnRequestStart(ctx, info)
	start := time.Now()
	var result RequestResult
	defer func() {
		result.Duration = time.Since(start)
		c.hooks.OnRequestEnd(hookCtx, info, result)
	}()

	c.logger.Debug("executor request", "method", req.Method, "url", logURL(displayURL))
	resp, err := c.executor.Execute(hookCtx, er)
	if err != nil {
		if resp != nil && resp.Body != nil {
			_ = resp.Body.Close()
		}
		mapped := c.executorError(ctx, err, download)
		if errors.Is(err, ErrExecutorTimeout) && !download {
			// The SDK's own network error: a keyed POST's is its lost
			// response, carrying its key and not retryable, as on the
			// default stack (keyedTransportError).
			mapped = keyedLostResponse(mapped, sentIdempotencyKey(req))
		}
		result.Error = mapped
		return nil, mapped
	}
	if resp == nil {
		mapped := keyedLostResponse(ErrNetwork(errors.New("executor returned no response and no error")), sentIdempotencyKey(req))
		result.Error = mapped
		return nil, mapped
	}
	if resp.Body == nil {
		resp.Body = http.NoBody
	}
	// SPEC §13 "A final status, 200 to 599": a 1xx is an interim response the
	// executor's stack should have consumed, and a number outside 100-599 is
	// no HTTP status. Either is the executor's defect, refused before §6 maps
	// anything.
	if resp.StatusCode < 200 || resp.StatusCode > 599 {
		_ = resp.Body.Close()
		mapped := ErrUsage(fmt.Sprintf("executor returned status %d; an executor returns the final response, 200 to 599", resp.StatusCode))
		result.Error = mapped
		return nil, mapped
	}
	// The SDK's request stands for the exchange: its headers decide a
	// cache-miss 504 (SPEC §6 step 10). The executor's final URL, when it
	// followed a redirect and says so, is what a walk resolves its next link
	// against.
	final := req
	if resp.Request != nil && resp.Request.URL != nil && resp.Request.URL.String() != req.URL.String() {
		moved := *req
		moved.URL = resp.Request.URL
		final = &moved
	}
	// A wrapped DefaultExecutor's 200 made of a 304 keeps its mark, so
	// observeResponse reads it as the 304 it was rather than as a 2xx
	// withdrawing key support.
	revalidated := isRevalidated(resp)
	resp.Request = final
	if revalidated {
		markRevalidated(resp) //nolint:contextcheck // the mark derives from the request's own context
	}
	// SPEC §13: what the response tells the client is read before anything
	// decodes or maps it, whatever its status.
	c.observeResponse(req, resp)
	result.StatusCode = resp.StatusCode
	result.RetryAfter = parseRetryAfter(resp.Header.Get("Retry-After"))
	return resp, nil
}

// executorError maps an executor's error (SPEC §13 "Request Executor").
func (c *Client) executorError(ctx context.Context, err error, download bool) error {
	var sdkErr *Error
	// The typed outcomes map first: an executor that reports a cache miss or
	// its own timeout says what happened even when the call's deadline has
	// passed too.
	switch {
	case errors.Is(err, ErrCacheMiss):
		return &Error{Code: CodeCacheMiss, Message: "Cache miss", Hint: "The request was cache-only and nothing was stored", Cause: err}
	case errors.As(err, &sdkErr):
		return err
	case errors.Is(err, ErrExecutorTimeout) && download:
		mapped := downloadNetworkError(err)
		mapped.Cause = ErrExecutorTimeout
		return mapped
	case errors.Is(err, ErrExecutorTimeout):
		return ErrNetwork(err)
	case download:
		// A *url.Error renders the signed URL. The executor's Cancelled
		// outcome is the bare context sentinel (SPEC §13), anything else the
		// opaque network error.
		if sentinel := contextSentinel(err); sentinel != nil {
			return sentinel
		}
		return downloadNetworkError(err)
	case ctx.Err() != nil, errors.Is(err, context.Canceled):
		// The language's own cancellation propagates unwrapped.
		return err
	}
	// Any other error is the app's (SPEC §13 "The executor's own errors are
	// the app's"): the same instance, not wrapped as network, copied or
	// re-rendered.
	return err
}

// defaultTransportError is what the default executor returns when its
// transport fails: the caller's cancellation as it is, an error already the
// SDK's (a download hop's projection) as it is, and the network error
// otherwise. An SDK error a wrapped default executor throws passes through a
// client as itself (SPEC §13), so the default executor maps its own
// transport's failures rather than leave a raw *url.Error to reach the
// caller.
func defaultTransportError(ctx context.Context, err error) error {
	var sdkErr *Error
	switch {
	case errors.As(err, &sdkErr), ctx.Err() != nil, errors.Is(err, context.Canceled):
		return err
	}
	return ErrNetwork(err)
}

// errCacheMissStatus is a 504 answering only-if-cached (SPEC §6 step 10).
func errCacheMissStatus(requestID string, retryAfter int) *Error {
	return &Error{
		Code:       CodeCacheMiss,
		Message:    "Cache miss (504)",
		Hint:       "The request was cache-only (Cache-Control: only-if-cached) and nothing was stored",
		HTTPStatus: http.StatusGatewayTimeout,
		RetryAfter: retryAfter,
		RequestID:  requestID,
	}
}

// DefaultExecutor is the SDK's own request stack as an Executor, for an app
// that wraps it (to log, or to route some operations to its own runtime)
// rather than replace it: the auth strategy and a 401 token refresh and
// replay (with an *AuthManager token provider), the retry policy of SPEC §7
// for idempotent requests (the operation's declared retry set and attempt
// ceiling, Retry-After honoured), the ETag cache, and the transport, all
// configured with the same ClientOptions as NewClient.
//
// A client built without WithExecutor does not route through a
// DefaultExecutor; it keeps its own stack, which this one mirrors.
type DefaultExecutor struct {
	c *Client
}

// NewDefaultExecutor returns a DefaultExecutor configured like
// NewClient(cfg, tokenProvider, opts...). WithExecutor among opts is refused
// with a usage *Error panic.
func NewDefaultExecutor(cfg *Config, tokenProvider TokenProvider, opts ...ClientOption) *DefaultExecutor {
	c := NewClient(cfg, tokenProvider, opts...)
	if c.executor != nil {
		panic(ErrUsage("basecamp: NewDefaultExecutor cannot take WithExecutor"))
	}
	return &DefaultExecutor{c: c}
}

// SupportsUploadProgress is true: the default executor opens the body through
// NewHTTPRequest, which reports progress as net/http reads it.
func (d *DefaultExecutor) SupportsUploadProgress() bool { return true }

// Execute sends req with the default stack's policy and returns the final
// response, whatever its status.
func (d *DefaultExecutor) Execute(ctx context.Context, req *ExecutorRequest) (*http.Response, error) {
	c := d.c
	if req == nil || req.URL == nil {
		return nil, ErrUsage("executor request has no URL")
	}

	// The policy is the request's own, all of it (SPEC §13 item 2): a
	// wrapper that narrows or caps it before delegating is obeyed. A request
	// built by hand carries none (MaxAttempts 0, which the SDK never hands
	// on) and runs on this executor's own settings, as before.
	policy := req.RetryPolicy
	if policy.MaxAttempts == 0 {
		policy = c.clientRetryPolicy(req.OperationID, req.Idempotent, req.isDownloadHop())
	}
	maxAttempts := policy.MaxAttempts
	retryOn := policy.RetryOn

	// The call's options are the request's, as a wrapper may have changed
	// them, whatever the context it hands the request on under carries.
	ctx = context.WithValue(ctx, requestOptionsKey{}, req.RequestOptions)
	var doer generated.HttpRequestDoer = &etagDoer{client: c, next: c.httpClient}
	// Download hop 1 is recognised from the request itself, so a wrapper
	// that hands it on under a context of its own is still served right: it
	// never follows a redirect (the SDK's hop 2 fetches the Location, without
	// credentials), and its URL and errors are projected (SPEC §9, §14).
	if req.isDownloadHop() || isDownloadRequest(ctx) {
		ctx = markDownloadRequest(ctx)
		noFollow := *c.httpClient
		noFollow.CheckRedirect = func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }
		// No client-level timeout, as on the direct path: a direct 2xx is
		// the file, streamed for as long as the caller reads it.
		noFollow.Timeout = 0
		// A direct 2xx is a file even when it is JSON with an ETag. The
		// API cache would read and retain it before the caller can stream
		// it (or ResolveDownloadURL can close it unread).
		doer = &noFollow
	}
	refreshed := false
	for attempt := 1; ; attempt++ {
		hr, err := req.NewHTTPRequest(contextWithAttempt(ctx, attempt))
		if err != nil {
			return nil, err
		}
		if err := c.assertCredentialOrigin(hr); err != nil {
			if hr.Body != nil {
				_ = hr.Body.Close()
			}
			return nil, err
		}
		if err := c.authenticate(ctx, hr); err != nil {
			if hr.Body != nil {
				_ = hr.Body.Close()
			}
			return nil, err
		}

		resp, err := doer.Do(hr) // #nosec G704 -- SDK HTTP client: URL is on the configured origin
		if err != nil && isDownloadRequest(ctx) {
			// A *url.Error renders the signed URL: what OnRetry and the
			// caller see is the bare context sentinel or the projection.
			err = downloadTransportError(ctx.Err(), err)
		}
		var lastErr error
		switch {
		case err != nil:
			if ctx.Err() != nil || !req.Idempotent {
				return nil, defaultTransportError(ctx, keyedTransportErrorFor(hr.Context(), req.createKey(), err))
			}
			lastErr = err
		case resp.StatusCode == http.StatusUnauthorized && !refreshed:
			// SPEC §4: refresh once and replay, outside the retry budget.
			am, ok := c.tokenProvider.(*AuthManager)
			replay := ok && am.Refresh(ctx) == nil
			if !replay {
				return resp, nil
			}
			refreshed = true
			drainAndClose(resp)
			attempt--
			continue
		case c.cache != nil && cachePolicyOf(hr) == CachePolicyCacheOnly && generated.IsCacheMissResponse(hr, resp):
			// The store's own miss, nothing sent, said as the typed miss:
			// the caller's mapping reads the SDK's request, whose
			// Cache-Control may be the caller's rather than only-if-cached.
			drainAndClose(resp)
			return nil, ErrCacheMiss
		case generated.IsCacheMissResponse(hr, resp) || !req.Idempotent ||
			!containsStatus(retryOn, resp.StatusCode) && !retriesInProgress(hr, resp):
			// A keyed create also retries a 409 whose error body's code is
			// idempotency_in_progress: its first attempt is still running
			// (SPEC §13 "Idempotency Keys"). Its Retry-After is honoured
			// below.
			return resp, nil
		default:
			lastErr = ErrAPI(resp.StatusCode, fmt.Sprintf("Request failed (HTTP %d)", resp.StatusCode))
		}

		if attempt >= maxAttempts {
			if err != nil {
				return nil, defaultTransportError(ctx, keyedTransportErrorFor(hr.Context(), req.createKey(), err))
			}
			return resp, nil
		}

		delay := policy.delay(attempt) + c.jitter()
		if resp != nil {
			if seconds := parseRetryAfter(resp.Header.Get("Retry-After")); seconds > 0 {
				delay = time.Duration(seconds) * time.Second
			}
			drainAndClose(resp)
		}
		c.hooks.OnRetry(ctx, RequestInfo{Method: req.Method, URL: displayURLFor(req.URL, isDownloadRequest(ctx)), Attempt: attempt}, attempt+1, lastErr)
		if err := ctx.Err(); err != nil {
			return nil, err
		}
		select {
		case <-ctx.Done():
			return nil, ctx.Err()
		case <-time.After(delay):
		}
	}
}

func containsStatus(set []int, status int) bool {
	for _, s := range set {
		if s == status {
			return true
		}
	}
	return false
}

func drainAndClose(resp *http.Response) {
	_, _ = io.Copy(io.Discard, io.LimitReader(resp.Body, MaxErrorBodyBytes))
	_ = resp.Body.Close()
}

// executorEditor is the generated client's request editor on a client with an
// executor: the descriptive headers and the caller's validated headers, and
// no Authorization (SPEC §13 "Request Executor").
func (c *Client) executorEditor(ctx context.Context, req *http.Request) error {
	if err := c.assertCredentialOrigin(req); err != nil {
		return err
	}
	callerHdr, err := callerHeaders(ctx)
	if err != nil {
		return err
	}
	c.setDescriptiveHeaders(req)
	setCachePolicyHeader(req)
	c.attachFreshAfter(req, callerHdr)
	setIdempotencyKey(req)
	setCallerHeaders(req, callerHdr)
	// A RequestBody can be sent again (a keyless resend after a refused
	// key): GetBody hands the generated retry loop a fresh, unopened reader
	// over the same RequestBody, which execute hands the executor as it is.
	// Nothing is opened or buffered here.
	if rb := requestBodyOf(req.Body); rb != nil {
		req.GetBody = func() (io.ReadCloser, error) { return newRequestBodyReader(rb), nil }
	}
	return nil
}

// setDescriptiveHeaders sets the three SDK headers that describe a request.
func (c *Client) setDescriptiveHeaders(req *http.Request) {
	req.Header.Set("User-Agent", c.userAgent)
	if requestHasBody(req) && req.Header.Get("Content-Type") == "" {
		req.Header.Set("Content-Type", "application/json")
	}
	req.Header.Set("Accept", "application/json")
}

// prepareStreamBody gives a request built over a RequestBody its length and a
// GetBody that reopens the source, so net/http frames it and can resend it.
func prepareStreamBody(req *http.Request) {
	rb := requestBodyOf(req.Body)
	if rb == nil {
		return
	}
	req.ContentLength = max(rb.ContentLength(), 0)
	if req.ContentLength == 0 && knownEmpty(rb) {
		// Zero bytes (a direct upload of an empty file): net/http frames a
		// body it can't see is empty as chunked, so send none, with
		// Content-Length: 0, as the executor path does for empty Bytes.
		_ = req.Body.Close()
		req.Body = http.NoBody
		req.GetBody = func() (io.ReadCloser, error) { return http.NoBody, nil }
		return
	}
	req.GetBody = func() (io.ReadCloser, error) { return rb.Reader() }
}
