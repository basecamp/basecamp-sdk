package basecamp

import (
	"bytes"
	"context"
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"errors"
	"io"
	"net"
	"net/http"
	"net/url"
	"strings"
	"sync/atomic"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// SPEC §13 "Idempotency Keys".
//
// Every call of a generated POST operation that is not idempotent carries an
// Idempotency-Key: the caller's, sent as given, or a UUIDv7 minted at the
// call's first send. The client learns from its API origin's responses
// whether that origin honours keys, and while it does, such a create retries
// under its declared retry policy (SPEC §7 Gate 2), every attempt carrying
// the call's one key. While the client does not know yet, a create that fails
// ambiguously sends one GetMyProfile to find out.

// Support states for the client's API origin.
const (
	supportUnknown int32 = iota
	supportHonoured
	supportNotHonoured
)

// idempotencySupport is what a client knows about its API origin's handling
// of Idempotency-Key: unknown until a response says, for the client's
// lifetime, shared by its account clients, never persisted.
type idempotencySupport struct{ state atomic.Int32 }

func (s *idempotencySupport) honoured() bool { return s.state.Load() == supportHonoured }
func (s *idempotencySupport) unknown() bool  { return s.state.Load() == supportUnknown }

// observe reads one API-origin response: Idempotency-Key-Honored: ?1, at any
// status, makes the origin honoured; a 2xx without it makes it not honoured.
// Nothing else changes it. A 200 the ETag cache answered for a 304 is read as
// the 304 it was.
func (s *idempotencySupport) observe(resp *http.Response) {
	switch {
	case advertisesKeys(resp.Header):
		s.state.Store(supportHonoured)
	case resp.StatusCode >= 200 && resp.StatusCode < 300 && !isRevalidated(resp):
		s.state.Store(supportNotHonoured)
	}
}

// revalidatedKey marks the request of a 200 the ETag cache made of a 304.
type revalidatedKey struct{}

func markRevalidated(resp *http.Response) *http.Response {
	if resp.Request != nil {
		resp.Request = resp.Request.WithContext(context.WithValue(resp.Request.Context(), revalidatedKey{}, true))
	}
	return resp
}

func isRevalidated(resp *http.Response) bool {
	if resp.Request == nil {
		return false
	}
	revalidated, _ := resp.Request.Context().Value(revalidatedKey{}).(bool)
	return revalidated
}

// advertisesKeys reports whether h carries Idempotency-Key-Honored: ?1, the
// structured-field true, exactly once.
func advertisesKeys(h http.Header) bool {
	v := h.Values("Idempotency-Key-Honored")
	return len(v) == 1 && strings.TrimSpace(v[0]) == "?1"
}

// keyedCall is one call of a POST operation that is not idempotent: the key
// the SDK minted for it (empty when the caller passed their own), and whether
// it has probed. It rides the call's context to every attempt.
type keyedCall struct {
	key string
	// probed holds SPEC §13's "at most once per call". Nothing reaches it
	// twice today (support never returns to unknown, and a call retries
	// only while honoured), so it states the rule rather than enforcing it.
	probed bool
}

type keyedCallKey struct{}

func keyedCallOf(ctx context.Context) *keyedCall {
	call, _ := ctx.Value(keyedCallKey{}).(*keyedCall)
	return call
}

// withoutKeyedCall masks a call's state from ctx: for the probe, and for the
// one request a refused minted key is resent as, neither of which carries a
// key.
func withoutKeyedCall(ctx context.Context) context.Context {
	return context.WithValue(ctx, keyedCallKey{}, (*keyedCall)(nil))
}

// mintIdempotencyKey is a lowercase version 7 UUID (RFC 9562) as a
// structured-field string, the UUID between double quotes: the first 48 bits
// are now in Unix milliseconds, then the version, 12 random bits, the variant
// and 62 more random bits, all read from random.
func mintIdempotencyKey(now time.Time, random io.Reader) string {
	var b [16]byte
	if _, err := io.ReadFull(random, b[6:]); err != nil {
		panic("basecamp: reading random bytes for an Idempotency-Key: " + err.Error())
	}
	ms := uint64(now.UnixMilli())
	for i := 5; i >= 0; i-- {
		b[i] = byte(ms)
		ms >>= 8
	}
	b[6] = b[6]&0x0f | 0x70
	b[8] = b[8]&0x3f | 0x80
	h := hex.EncodeToString(b[:])
	return `"` + h[0:8] + "-" + h[8:12] + "-" + h[12:16] + "-" + h[16:20] + "-" + h[20:32] + `"`
}

// validIdempotencyKey reports whether a header can carry v as a key: 1 to
// 257 characters (255 between a pair of quotes), every one from 0x20-0x7E.
// The form is the caller's: a bare token and a structured-field string both
// pass, and neither is quoted nor unquoted (SPEC §13 "The key.").
func validIdempotencyKey(v string) bool {
	if len(v) == 0 || len(v) > 257 {
		return false
	}
	for i := 0; i < len(v); i++ {
		if c := v[i]; c < 0x20 || c > 0x7e {
			return false
		}
	}
	return true
}

// callerPassesKey reports whether the call's request options carry an
// Idempotency-Key, matched case-insensitively.
func callerPassesKey(ctx context.Context) bool {
	opts, _ := ctx.Value(requestOptionsKey{}).(RequestOptions)
	for name := range opts.Header {
		if strings.EqualFold(name, "Idempotency-Key") {
			return true
		}
	}
	return false
}

// setIdempotencyKey sets the call's minted key on req, if it has one. It runs
// before the caller's headers; a call whose caller passed a key mints none.
func setIdempotencyKey(req *http.Request) {
	if call := keyedCallOf(req.Context()); call != nil && call.key != "" && req.Method == http.MethodPost {
		req.Header.Set("Idempotency-Key", call.key)
	}
}

// sentIdempotencyKey is the Idempotency-Key req sent as a keyed POST (the
// caller's or the SDK's), or "" for any other request.
func sentIdempotencyKey(req *http.Request) string {
	if req == nil || req.Method != http.MethodPost || keyedCallOf(req.Context()) == nil {
		return ""
	}
	return idempotencyKeyIn(req.Header)
}

// createKey is the Idempotency-Key req carries as a keyed create, or "" for
// any other request: a POST of a generated operation that is not idempotent,
// the requests sentIdempotencyKey keys. It reads the request alone, not the
// context it arrives on, so DefaultExecutor serves a wrapper that hands req on
// under a context of its own as it serves the client: an idempotent POST or a
// PUT carrying a caller's key stays keyless, and the keyless resend after a
// refused key carries none to find.
func (req *ExecutorRequest) createKey() string {
	if req.Method != http.MethodPost || req.OperationID == "" || generated.IsIdempotent(req.OperationID) {
		return ""
	}
	return idempotencyKeyIn(req.Header)
}

// idempotencyKeyIn is the Idempotency-Key h carries, under its canonical name
// or the lowercase one guardTransportReplay moves a bodiless create's key to.
// A request net/http sent is the one resp.Request holds, so a response's
// request reads the key here, never with Header.Get alone.
func idempotencyKeyIn(h http.Header) string {
	if v := h.Get("Idempotency-Key"); v != "" {
		return v
	}
	if v := h["idempotency-key"]; len(v) > 0 { //nolint:staticcheck // SA1008: the non-canonical name is the point (guardTransportReplay)
		return v[0]
	}
	return ""
}

// errorBodyCode is the top-level "code" string of an error body (SPEC §6),
// or "" when there is none.
func errorBodyCode(body []byte) string {
	var parsed struct {
		Code json.RawMessage `json:"code"`
	}
	if json.Unmarshal(body, &parsed) != nil {
		return ""
	}
	var code string
	if json.Unmarshal(parsed.Code, &code) != nil {
		return ""
	}
	return code
}

// peekErrorBodyCode reads resp's error body code, leaving the body for its
// reader: the bytes read are put back in front of the rest.
func peekErrorBodyCode(resp *http.Response) string {
	if resp == nil || resp.Body == nil || resp.Body == http.NoBody {
		return ""
	}
	prefix, _ := io.ReadAll(io.LimitReader(resp.Body, MaxErrorBodyBytes))
	resp.Body = struct {
		io.Reader
		io.Closer
	}{io.MultiReader(bytes.NewReader(prefix), resp.Body), resp.Body}
	return errorBodyCode(prefix)
}

// Refusal codes a server that honours keys answers with (SPEC §13
// "Refusals").
const (
	refusalInProgress     = "idempotency_in_progress"
	refusalOutcomeUnknown = "idempotency_outcome_unknown"
	refusalUnreplayable   = "idempotency_unreplayable"
	refusalKeyExpired     = "idempotency_key_expired"
	refusalUnsupported    = "idempotency_unsupported"
)

// retriesInProgress reports whether resp is the 409 a server answers a keyed
// POST with while the key's first attempt is still running, retried like a
// 503 (its Retry-After honoured). Any other 409 is final.
func retriesInProgress(req *http.Request, resp *http.Response) bool {
	return resp != nil && resp.StatusCode == http.StatusConflict && req != nil && req.Method == http.MethodPost &&
		idempotencyKeyIn(req.Header) != "" && peekErrorBodyCode(resp) == refusalInProgress
}

// outcomeUnknownError is the error a keyed POST's refusal maps to when the
// create may or may not have happened, or nil for any other answer.
func outcomeUnknownError(status int, code, message, key, requestID string, retryAfter int) *Error {
	switch {
	case status == http.StatusConflict && (code == refusalOutcomeUnknown || code == refusalUnreplayable),
		status == http.StatusGone && code == refusalKeyExpired:
	default:
		return nil
	}
	return &Error{
		Code:           CodeOutcomeUnknown,
		Message:        msgOrDefault(message, "the create may or may not have happened"),
		Hint:           "Check whether it happened, or resend it under the same Idempotency-Key",
		HTTPStatus:     status,
		RetryAfter:     retryAfter,
		RequestID:      requestID,
		IdempotencyKey: key,
	}
}

// withIdempotencyKey adds the key a keyed POST sent to err, the error it
// failed with, when err is the SDK's own.
func withIdempotencyKey(err error, key string) error {
	var sdkErr *Error
	if key != "" && errors.As(err, &sdkErr) && sdkErr.IdempotencyKey == "" {
		sdkErr.IdempotencyKey = key
	}
	return err
}

// keyedLostResponse is err, the SDK's own network error for an attempt whose
// response never came, as a keyed POST's: carrying key and not retryable. err
// passes as it is when key is "" or err is not the SDK's.
func keyedLostResponse(err error, key string) error {
	var sdkErr *Error
	if key != "" && errors.As(err, &sdkErr) && sdkErr.Code == CodeNetwork {
		sdkErr.IdempotencyKey = key
		sdkErr.Retryable = false
	}
	return err
}

// keyedTransportError is a keyed POST's transport failure as the network
// error carrying the key it sent. The caller's own cancellation, and any
// error that is already the SDK's, pass through as they are.
func keyedTransportError(req *http.Request, err error) error {
	return keyedTransportErrorFor(req.Context(), sentIdempotencyKey(req), err)
}

// keyedTransportErrorFor is keyedTransportError for a request sent on ctx that
// carried key as a keyed create ("" for any other request).
func keyedTransportErrorFor(ctx context.Context, key string, err error) error {
	// The caller's own cancellation or deadline is the request's context; the
	// client's timeout (WithTimeout) also satisfies DeadlineExceeded, and is
	// a lost response like any other.
	if key == "" || err == nil || ctx.Err() != nil || errors.Is(err, context.Canceled) {
		return err
	}
	var sdkErr *Error
	if errors.As(err, &sdkErr) {
		return err
	}
	mapped := ErrNetwork(err)
	mapped.IdempotencyKey = key
	// A create's lost response is not safe to resend blind: only under this
	// key, to a server that honours it, which the caller must judge.
	mapped.Retryable = false
	return mapped
}

// keyedResponseError is the error a generated call fails with when its
// response arrived but its body could not be read whole (bodyFailed) or
// decoded. For a keyed create's answer it carries the key that request sent
// (SPEC §13 "Support, per origin": a response whose body fails is an answer
// lost): a read failure is the lost response keyedTransportError makes of a
// transport's failure, and a decode failure the api_error of a malformed
// answer, err kept as the cause either way. Any other answer's, and the
// keyless resend's, fail with err as it is. It carries the key alone: no
// probe, retry or resend follows from it.
func keyedResponseError(ctx context.Context, rsp *http.Response, err error, bodyFailed bool) error {
	key := sentIdempotencyKey(rsp.Request)
	var sdkErr *Error
	switch {
	case key == "":
		return err
	case bodyFailed:
		// The call's context, not the response's request's: net/http
		// cancels that one itself once a body under its client timeout
		// fails, which is no cancellation of the caller's.
		return withIdempotencyKey(keyedTransportErrorFor(ctx, key, err), key)
	case errors.As(err, &sdkErr):
		return withIdempotencyKey(err, key)
	}
	return &Error{
		Code:           CodeAPI,
		Message:        "Failed to decode response: " + err.Error(),
		Hint:           "The create may have happened: check, or resend it under the same Idempotency-Key",
		HTTPStatus:     rsp.StatusCode,
		Cause:          err,
		IdempotencyKey: key,
	}
}

// ambiguousFailure reports whether an attempt's response was lost: a
// transport error once the request may have been sent (not one that failed to
// connect). A status, 5xx included, is an answer: an honoured origin resends
// only what its retry block names, so a probe after one could never lead to a
// resend.
func ambiguousFailure(err error) bool {
	if err == nil {
		return false
	}
	// The caller's cancellation; its deadline is the call context's, which
	// Probe checks. The client's own timeout is ambiguous.
	if errors.Is(err, context.Canceled) {
		return false
	}
	// net/http reports a connection it never opened, a failed lookup
	// included, as a dial error: nothing was sent.
	var opErr *net.OpError
	return !errors.As(err, &opErr) || opErr.Op != "dial"
}

// probeKey marks the probe's context: its response tells the client the
// origin's support and nothing else.
type probeKey struct{}

func isProbe(ctx context.Context) bool {
	probe, _ := ctx.Value(probeKey{}).(bool)
	return probe
}

// accountOf is the account a generated request addresses: the first path
// segment after the API origin's own path, when it is a number.
func (c *Client) accountOf(u *url.URL) string {
	base, err := url.Parse(c.cfg.BaseURL)
	if err != nil || u == nil {
		return ""
	}
	rest, ok := strings.CutPrefix(u.Path, strings.TrimSuffix(base.Path, "/")+"/")
	if !ok {
		return ""
	}
	account, _, _ := strings.Cut(rest, "/")
	if account == "" || strings.Trim(account, "0123456789") != "" {
		return ""
	}
	return account
}

// idempotencyGate is the client's generated.RetryGate.
type idempotencyGate struct{ c *Client }

// BeginCall mints the call's key, unless its caller passed one, immediately
// before its first attempt.
func (g idempotencyGate) BeginCall(ctx context.Context, _ string) context.Context {
	call := &keyedCall{}
	if !callerPassesKey(ctx) {
		call.key = mintIdempotencyKey(time.Now(), rand.Reader)
	}
	return context.WithValue(ctx, keyedCallKey{}, call)
}

// Eligible: a keyed create is retry-eligible while its origin honours keys.
func (g idempotencyGate) Eligible(ctx context.Context) bool {
	return keyedCallOf(ctx) != nil && g.c.idempotency.honoured()
}

func (g idempotencyGate) RetryResponse(req *http.Request, resp *http.Response) bool {
	return retriesInProgress(req, resp)
}

// Probe sends one GetMyProfile on the create's account when the create
// failed ambiguously while its origin's support is unknown, through the
// generated wire method and the client's own stack, with no Fresh-After and
// none of the call's request options or key. Only what its response says
// about support counts; its body, status and any failure are discarded. A
// call probes at most once, and never under an app executor, whose retries
// are its own.
func (g idempotencyGate) Probe(ctx context.Context, req *http.Request, resp *http.Response, err error) {
	call := keyedCallOf(ctx)
	// A probe that can't lead to a resend only delays the error: none when
	// the client makes one attempt (WithMaxRetries(0) or 1), or the call's
	// context is already done. The generated loop asks only while the call
	// has an attempt left, which covers a call sent once by its own limit.
	if call == nil || call.probed || g.c.executor != nil || !g.c.idempotency.unknown() ||
		g.c.httpOpts.MaxRetries <= 1 || ctx.Err() != nil || !ambiguousFailure(err) {
		return
	}
	account := g.c.accountOf(req.URL)
	if account == "" {
		return
	}
	call.probed = true
	probeCtx := withoutKeyedCall(WithRequestOptions(ctx, RequestOptions{Freshness: FreshnessOmit}))
	probeCtx = generated.WithSingleAttempt(context.WithValue(probeCtx, probeKey{}, true))
	if r, probeErr := g.c.gen.GetMyProfile(probeCtx, account); probeErr == nil && r != nil && r.Body != nil {
		_, _ = io.Copy(io.Discard, io.LimitReader(r.Body, MaxErrorBodyBytes))
		_ = r.Body.Close()
	}
}

// Resend: a 400 idempotency_unsupported refusing the key the SDK minted is
// sent once more without it. A caller's key fails as any 400.
func (g idempotencyGate) Resend(ctx context.Context, req *http.Request, resp *http.Response) (context.Context, bool) {
	call := keyedCallOf(ctx)
	if call == nil || call.key == "" || resp.StatusCode != http.StatusBadRequest ||
		idempotencyKeyIn(req.Header) != call.key || peekErrorBodyCode(resp) != refusalUnsupported {
		return ctx, false
	}
	return withoutKeyedCall(ctx), true
}

// guardTransportReplay returns the request to hand net/http, kept from
// resending it on its own. net/http treats a request carrying Idempotency-Key
// as replayable and resends it after a reused connection fails, which for a
// create on an origin not known to honour keys is the duplicate the key exists
// to prevent (SPEC §13). A keyed attempt built while its origin honours keys
// is idempotent by its context (RetryGate.Eligible), and goes as it is.
//
// The request handed on is a clone when it has to change (hideKeyFromReplay):
// the caller keeps the original. net/http hands the clone back as
// resp.Request, so whatever reads the key off a response's request reads it
// with idempotencyKeyIn.
func guardTransportReplay(req *http.Request) *http.Request {
	if !carriesKey(req.Header) {
		return req
	}
	idempotent := naturallyIdempotent(req.Method)
	if _, opIdempotent, ok := generated.OperationFromContext(req.Context()); ok {
		idempotent = opIdempotent
	}
	if idempotent {
		return req
	}
	req.GetBody = nil
	if req.Body != nil && req.Body != http.NoBody {
		return req
	}
	hidden := req.Clone(req.Context())
	hideKeyFromReplay(hidden)
	return hidden
}

// carriesKey reports whether h carries an Idempotency-Key or
// X-Idempotency-Key, the two names net/http's replay check reads.
func carriesKey(h http.Header) bool {
	return h.Get("Idempotency-Key") != "" || h.Get("X-Idempotency-Key") != ""
}

// hideKeyFromReplay keeps net/http from resending req, a request that is not
// idempotent and carries a key, on its own.
//
// With a body, dropping GetBody is enough: a request with a body and no
// GetBody is not replayable. The SDK never follows a write's redirect, the
// other reader of GetBody, and its own retry loops rebuild each attempt.
//
// Without one (JoinProject, PinMessage, EnableTool), net/http counts a nil
// body as replayable whatever GetBody is, and only the key header makes a POST
// replayable at all. So the key moves to the non-canonical name
// "idempotency-key": net/http's replay check looks the header up by its exact
// canonical name and misses it, while the same bytes go on the wire (header
// names are case-insensitive, and HTTP/2 lowercases them anyway). Neither
// req.Close nor an empty body helps: Close does not keep the request off an
// idle reused connection, and an empty non-NoBody body on a POST is sent
// chunked.
func hideKeyFromReplay(req *http.Request) {
	req.GetBody = nil
	if req.Body != nil && req.Body != http.NoBody {
		return
	}
	for _, name := range []string{"Idempotency-Key", "X-Idempotency-Key"} {
		if values, ok := req.Header[name]; ok {
			delete(req.Header, name)
			req.Header[strings.ToLower(name)] = values
		}
	}
}
