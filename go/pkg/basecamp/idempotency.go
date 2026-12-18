package basecamp

import (
	"context"
	"crypto/rand"
	"encoding/hex"
	"net/http"
	"sync"

	"github.com/basecamp/basecamp-sdk/go/pkg/generated"
)

// SPEC §13 "Idempotency Keys".
//
// Every call of a generated POST operation that is not idempotent carries an
// Idempotency-Key: the caller's, sent as given, or one minted per call. A
// server that honours the key for an operation says so on its answer, and
// from then on the client retries that operation's calls under its declared
// retry policy (SPEC §7 Gate 2), every attempt carrying the call's one key.

// idempotencyKeyKey carries a call's minted key from RetryGate.BeginCall to
// the request editor, which sets it on every attempt of the call.
type idempotencyKeyKey struct{}

// mintIdempotencyKey is a lowercase random (version 4) UUID as a
// structured-field string: the UUID between double quotes.
func mintIdempotencyKey() string {
	var b [16]byte
	_, _ = rand.Read(b[:]) // never fails (crypto/rand, Go 1.24+)
	b[6] = b[6]&0x0f | 0x40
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

// setIdempotencyKey sets the call's minted key on req, if it has one. It runs
// before the caller's headers, so a caller's Idempotency-Key replaces it.
func setIdempotencyKey(req *http.Request) {
	if key, ok := req.Context().Value(idempotencyKeyKey{}).(string); ok {
		req.Header.Set("Idempotency-Key", key)
	}
}

// confirmsIdempotencyKey reports whether resp says the server honours the
// Idempotency-Key req carried: it echoes the value verbatim, or sends
// Idempotency-Key-Honored: ?1. Anything else confirms nothing.
func confirmsIdempotencyKey(req *http.Request, resp *http.Response) bool {
	sent := req.Header.Values("Idempotency-Key")
	if len(sent) != 1 || resp == nil {
		return false
	}
	if echo := resp.Header.Values("Idempotency-Key"); len(echo) == 1 && echo[0] == sent[0] {
		return true
	}
	honored := resp.Header.Values("Idempotency-Key-Honored")
	return len(honored) == 1 && honored[0] == "?1"
}

// confirmedOperations is the set of operations a response confirmed honour
// Idempotency-Key, for one client and its account clients, for the client's
// lifetime. It is never persisted, and nothing removes an operation from it.
type confirmedOperations struct {
	mu  sync.Mutex
	ops map[string]bool
}

func (s *confirmedOperations) add(op string) {
	if s == nil {
		return
	}
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.ops == nil {
		s.ops = map[string]bool{}
	}
	s.ops[op] = true
}

func (s *confirmedOperations) has(op string) bool {
	if s == nil {
		return false
	}
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.ops[op]
}

// recordConfirmation adds req's generated operation to the confirmed set when
// resp confirms the key req carried, whatever its status.
func (c *Client) recordConfirmation(req *http.Request, resp *http.Response) {
	if req.Method != http.MethodPost {
		return
	}
	op, _, ok := generated.OperationFromContext(req.Context())
	if !ok || op == "" || !confirmsIdempotencyKey(req, resp) {
		return
	}
	c.confirmed.add(op)
}

// idempotencyGate is the client's generated.RetryGate: it mints each call's
// key and makes a call retry-eligible when its operation was confirmed when
// the call started.
type idempotencyGate struct{ c *Client }

func (g idempotencyGate) BeginCall(ctx context.Context, operationID string) (context.Context, bool) {
	ctx = context.WithValue(ctx, idempotencyKeyKey{}, mintIdempotencyKey())
	return ctx, g.c.confirmed.has(operationID)
}

// RetryResponse retries a 409 that itself confirms the call's key: the server
// saying the first attempt is still running. Any other 409 stays final.
func (g idempotencyGate) RetryResponse(req *http.Request, resp *http.Response) bool {
	return retriesConfirmingConflict(req, resp)
}

// retriesConfirmingConflict reports whether resp is a 409 confirming the key
// of the POST req (SPEC §13 "Idempotency Keys": retried like a 503).
func retriesConfirmingConflict(req *http.Request, resp *http.Response) bool {
	return resp != nil && resp.StatusCode == http.StatusConflict && req.Method == http.MethodPost && confirmsIdempotencyKey(req, resp)
}

// guardTransportReplay keeps net/http from resending req on its own. net/http
// treats a request carrying Idempotency-Key as replayable and resends it after
// a reused connection fails, which for a create no server has confirmed
// honours the key is the duplicate the key exists to prevent (SPEC §13: no
// create is retried until a response confirms its operation). Without
// GetBody a request with a body is not replayable. The SDK never follows a
// write's redirect, the other reader of GetBody, and its own retry loops
// rebuild each attempt.
//
// A keyed POST with no body stays replayable to net/http whatever GetBody is
// (a nil body is), and neither req.Close nor an empty body helps: Close does
// not keep the request off an idle reused connection, and an empty non-NoBody
// body on a POST is sent chunked. Three generated creates are bodiless
// (JoinProject, PinMessage, EnableTool); a resend of each after a keep-alive
// race repeats an act that lands the same state, so the residual is accepted.
func guardTransportReplay(req *http.Request) {
	if req.Header.Get("Idempotency-Key") == "" && req.Header.Get("X-Idempotency-Key") == "" {
		return
	}
	idempotent := naturallyIdempotent(req.Method)
	if _, opIdempotent, ok := generated.OperationFromContext(req.Context()); ok {
		idempotent = opIdempotent
	}
	if !idempotent {
		req.GetBody = nil
	}
}
