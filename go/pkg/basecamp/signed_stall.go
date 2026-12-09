package basecamp

import (
	"context"
	"fmt"
	"io"
	"net"
	"sync"
	"time"
)

// Download hop 2's bounds (SPEC §14 "Hop Transports"). The signed storage GET
// is bounded in every phase where no bytes move and never as a whole: a large
// file on a slow but progressing link must arrive. The stall watchdog bounds
// every phase through the request's context: connecting (dial, TLS, a proxy's
// CONNECT), the wait for the answer, and a stalled body. The transport adds
// none of its own (newSignedTransport inherits the process's), though any it
// inherits still apply, as does net/http's own one-minute proxy CONNECT bound
// (transport.go's testHookProxyConnectTimeout, not configurable).
//
// signedStallTimeout is how long hop 2 may go with no bytes moving: from the
// start until the request is sent, from then to the answer's headers, and
// between the body's chunks while the caller is reading it.
const signedStallTimeout = 2 * time.Minute

// signedPhase is how far a hop-2 attempt has got. Phases only advance.
type signedPhase int

const (
	signedConnecting signedPhase = iota
	signedAwaiting
	signedReceiving
)

var signedPhaseNames = [...]string{
	signedConnecting: "connecting to the storage service",
	signedAwaiting:   "waiting for the storage service to answer",
	signedReceiving:  "reading the file from the storage service",
}

func (p signedPhase) String() string { return signedPhaseNames[p] }

// signedTimeoutError is why hop 2 was given up: no bytes moved for after while
// it was in phase (the watchdog's stall) or, with after zero, one of the
// transport's own bounds (dial, TLS handshake, proxy CONNECT) lapsed. It is a
// net.Error whose Timeout is true, and neither context.Canceled nor
// context.DeadlineExceeded: the caller cancelled nothing and set no deadline.
// It names no URL: the signed URL is a credential (SPEC §9).
type signedTimeoutError struct {
	phase signedPhase
	after time.Duration
}

func (e *signedTimeoutError) Error() string {
	if e.after > 0 {
		return fmt.Sprintf("stalled: no bytes moved for %s while %s", e.after, e.phase)
	}
	return "timed out while " + e.phase.String()
}

func (e *signedTimeoutError) Timeout() bool   { return true }
func (e *signedTimeoutError) Temporary() bool { return true }

var _ net.Error = (*signedTimeoutError)(nil)

// signedTimeout is the SDK's network error for a hop-2 timeout: retryable as
// every network error is, though the SDK never retries hop 2 itself (SPEC §14
// step 4a).
func signedTimeout(te *signedTimeoutError) *Error {
	return &Error{
		Code:      CodeNetwork,
		Message:   "Download " + te.Error(),
		Hint:      "Check your network connection",
		Retryable: true,
		Cause:     te,
	}
}

// signedWatchdog fails hop 2 when no bytes move for limit: it cancels the
// hop's own context with a *signedTimeoutError naming the phase. It is armed
// before the connection is made; reaching a phase re-arms it. Once the answer
// has arrived it runs only while the caller is inside a Read of the body, so
// time the caller spends not reading counts for nothing: each Read re-arms it,
// and a Read that returns pauses it. It bounds no phase as a whole.
type signedWatchdog struct {
	parent context.Context
	limit  time.Duration
	cancel context.CancelCauseFunc

	mu      sync.Mutex
	timer   *time.Timer
	cause   *signedTimeoutError // the stall this watchdog recorded, if any
	last    time.Time
	phase   signedPhase
	paused  bool
	stopped bool
}

func startSignedWatchdog(ctx context.Context, limit time.Duration) (context.Context, *signedWatchdog) {
	hop, cancel := context.WithCancelCause(ctx)
	w := &signedWatchdog{parent: ctx, limit: limit, cancel: cancel, last: time.Now()}
	w.mu.Lock()
	w.timer = time.AfterFunc(limit, w.fire)
	w.mu.Unlock()
	return hop, w
}

// fire runs when the timer lapses. A stall is recorded only while the
// caller's context is live: once it is done, its own error stands.
func (w *signedWatchdog) fire() {
	w.mu.Lock()
	defer w.mu.Unlock()
	if w.stopped || w.paused || w.parent.Err() != nil {
		return
	}
	if remaining := w.limit - time.Since(w.last); remaining > 0 {
		w.timer.Reset(remaining)
		return
	}
	w.stopped = true
	w.cause = &signedTimeoutError{phase: w.phase, after: w.limit}
	w.cancel(w.cause)
}

// enter records the hop reaching phase, which re-arms the clock.
func (w *signedWatchdog) enter(phase signedPhase) {
	w.mu.Lock()
	defer w.mu.Unlock()
	if phase > w.phase {
		w.phase = phase
		w.last = time.Now()
	}
}

// current is the phase the hop is in.
func (w *signedWatchdog) current() signedPhase {
	w.mu.Lock()
	defer w.mu.Unlock()
	return w.phase
}

// arm restarts a full bound from now: a body Read has begun.
func (w *signedWatchdog) arm() {
	w.mu.Lock()
	defer w.mu.Unlock()
	w.paused = false
	w.last = time.Now()
	if !w.stopped {
		w.timer.Reset(w.limit)
	}
}

// pause stops the clock: the caller isn't waiting on the body.
func (w *signedWatchdog) pause() {
	w.mu.Lock()
	defer w.mu.Unlock()
	w.paused = true
}

// stop ends the watchdog and releases the hop's context.
func (w *signedWatchdog) stop() {
	w.mu.Lock()
	w.stopped = true
	w.timer.Stop()
	w.mu.Unlock()
	w.cancel(nil)
}

// stalled is the stall this watchdog recorded, if it ended the hop. Only its
// own: a caller's context can carry another download's stall as its cause (an
// errgroup cancelling siblings), which is the caller's cancellation here.
func (w *signedWatchdog) stalled(hop context.Context) *signedTimeoutError {
	w.mu.Lock()
	s := w.cause
	w.mu.Unlock()
	if s != nil && context.Cause(hop) == error(s) {
		return s
	}
	return nil
}

// signedBody is hop 2's answer body as the caller reads it: the watchdog runs
// only while a Read is under way, and a stall surfaces as the SDK's network
// error naming the phase, not as the cancellation that ended the read.
type signedBody struct {
	rc  io.ReadCloser
	hop context.Context
	w   *signedWatchdog
}

func (b *signedBody) Read(p []byte) (int, error) {
	b.w.arm()
	n, err := b.rc.Read(p)
	b.w.pause()
	if err != nil && err != io.EOF {
		if s := b.w.stalled(b.hop); s != nil {
			return n, signedTimeout(s)
		}
		// The caller's cancellation or deadline, whatever cause it was given,
		// reads as its bare sentinel.
		if ctxErr := b.w.parent.Err(); ctxErr != nil {
			return n, ctxErr
		}
	}
	return n, err
}

// Close stops the watchdog before closing the body: a Read blocked inside the
// transport (a gzip header that never comes, holding the decoder's lock) is
// released by the hop's cancellation rather than left for the watchdog to
// report as a stall.
func (b *signedBody) Close() error {
	b.w.stop()
	return b.rc.Close()
}
