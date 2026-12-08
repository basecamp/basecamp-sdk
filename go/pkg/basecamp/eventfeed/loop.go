package eventfeed

import (
	"context"
	"errors"
	"fmt"
	"strconv"
	"sync"
	"sync/atomic"
	"time"
)

// The connector run loop (SPEC.md §23 "State Machine"). The whole protocol
// executes on the consumer's goroutine — ranging Events IS the state machine
// (design decision 3) — with one auxiliary reader pump per live socket, one
// transient goroutine per in-flight poll seam call (catchup.go's pollPage,
// which carries no state: the state machine stays the only mutator), and no
// mutex-guarded connector state. This file carries Idle through
// the confirm/reject/deadline paths (§23 transitions 1–15, the universal
// Closed edge, and the out-of-inventory usage / mint_failed /
// invalid_cable_url / buffer_overflow edges), the reconnect cycle every
// continuable failure returns to, and the frame pump with the staleness
// policy it feeds; a confirmed subscription hands off at the typed
// catchUpHandoff boundary below to the catch-up walk, the entry boundary, and
// streaming, which live in catchup.go.
//
// What a reconnect preserves and what it rebuilds is a §23 distinction, not
// an implementation detail. Preserved on the loop, across every attempt: the
// in-memory position (authoritative for resume within the run — the store is
// never re-read after its one load), the highest id the poll lane has served
// (the reset cursor a 400-position or 409 re-enters at), the delivered-id
// LRU, the live buffer of admitted-but-undelivered events, and the shared
// authorization counter, which only a successful poll page resets. Rebuilt
// per attempt: a freshly minted ticket (the connector never stores a mint URL
// across attempts), the socket, the pump, the staleness holder, every timer,
// and the consecutive-poll-failure index. The failed-cycle count grows per
// failed cycle and resets on confirmation.

// connState enumerates SPEC.md §23's 11 states. String renders the tier-2
// fixture spelling (snake_case).
type connState int

const (
	stateIdle connState = iota
	stateBackoff
	stateMinting
	stateConnecting
	stateAwaitingWelcome
	stateAwaitingConfirmation
	stateCatchingUp
	stateDraining
	stateStreaming
	stateTerminal
	stateClosed
)

// String renders the fixture spelling of the state.
func (s connState) String() string {
	switch s {
	case stateIdle:
		return "idle"
	case stateBackoff:
		return "backoff"
	case stateMinting:
		return "minting"
	case stateConnecting:
		return "connecting"
	case stateAwaitingWelcome:
		return "awaiting_welcome"
	case stateAwaitingConfirmation:
		return "awaiting_confirmation"
	case stateCatchingUp:
		return "catching_up"
	case stateDraining:
		return "draining"
	case stateStreaming:
		return "streaming"
	case stateTerminal:
		return "terminal"
	case stateClosed:
		return "closed"
	default:
		return fmt.Sprintf("connState(%d)", int(s))
	}
}

// Timer kinds (SPEC.md §23 "Clock, Timers, and Virtual Time": eight kinds,
// kebab-case; the four armed by the lifecycle are here, `repair-poll` and
// `poll-retry` are armed by the walk, in catchup.go, and `renew-due` and
// `renew-ack-deadline` by the in-band renewal, in renew.go).
const (
	timerHandshakeDeadline    = "handshake-deadline"
	timerConfirmationDeadline = "confirmation-deadline"
	timerBackoff              = "backoff"
	timerStaleness            = "staleness"
)

// Disconnect reason literals (class-1 wire literals, SPEC.md §23 "Disconnect
// Dispatch"). Dispatch is on the reason string, never the reconnect flag
// alone; `remote` and unrecognized reasons need no literal here — they take
// the socket-drop default.
const (
	disconnectReasonUnauthorized  = "unauthorized"
	disconnectReasonProtocolFatal = "invalid_event_stream_command"
)

// sincePresent is the `since` value that enters at the server's present head
// (the bare entry is equivalent). Every cursor spelled with it is
// present-class (SPEC.md §23 "Entry Boundary").
const sincePresent = "now"

// errStaleConnection reports a staleness teardown.
var errStaleConnection = errors.New("event feed connection stale: no inbound frames within the staleness window")

// errNilSeamError is what a seam's typed-nil error value is classified as: a
// non-nil error interface holding a nil *MintError, *PollError, *DialError or
// *CloseError. errors.As reports a match and leaves the target nil, so the
// classification that follows would dereference it and panic on the
// consumer's goroutine. The value is not retained as a cause — rendering it
// is the same dereference.
var errNilSeamError = errors.New("event feed seam returned a typed-nil error value")

// attempt is one connect cycle's mutable ownership: its cancellation scope
// (cancelled on teardown, so an in-flight seam call or dial belonging to the
// attempt returns promptly) and, once dialed, the live connection.
type attempt struct {
	ctx    context.Context
	cancel context.CancelFunc
	lc     *liveConn
	// phase is the attempt's currently armed phase timer — handshake or
	// confirmation deadline, repair cadence, or poll-retry — retained so
	// panic unwinding can stop it. Ordinary teardown paths stop these
	// through disposal's own parameter; this field exists for the one
	// unwinding that cannot name them: a host-code panic, where a timer
	// left registered contaminates a product clock indefinitely. Stop is
	// idempotent, so double-stopping a normally disposed timer is free.
	phase Timer
	// renew is the socket's in-band renewal (renew.go), present only when
	// its welcome advertised a usable stream deadline. Disposal stops it.
	renew *renewal
}

// pumpDepth is the frame pump's bounded hand-off queue depth (SPEC.md §23
// "Cable Protocol Details": bounded, blocking, never dropping — the
// state-machine-owned live buffer is the only place a frame can ever be
// dropped).
const pumpDepth = 256

// pumpItem is one hand-off from the reader pump: a raw frame, or the read
// error that ended the pump.
type pumpItem struct {
	data []byte
	err  error
	// seq is the frame's place in the socket's read order, stamped by the
	// pump as it reads — what lets the renewal tell a reply read after its
	// command went out from one that was already queued (renew.go).
	seq uint64
}

// seamPanic is a panic captured on a worker goroutine, carried back to the
// state machine's goroutine and re-raised there. Three seam calls run on
// workers so the state machine can keep selecting while they are in flight
// — Dial, WriteFrame, and Poll — and Go's recovery is goroutine-local: a
// host seam panicking on one of them would end the process, bypassing
// runCycle's recovery, where the same panic on the consumer's goroutine
// disposes the attempt and propagates to the consumer. The worker recovers,
// the receiving arm re-panics, and runCycle's deferred recovery runs as for
// any host-code panic.
type seamPanic struct{ value any }

// capturePanic runs f, converting a panic into a seamPanic for the caller
// to re-raise on its own goroutine.
func capturePanic(f func()) (p *seamPanic) {
	defer func() {
		if r := recover(); r != nil {
			p = &seamPanic{value: r}
		}
	}()
	f()
	return nil
}

// liveConn is one live socket with its reader pump and staleness holder.
type liveConn struct {
	conn   CableConn
	frames chan pumpItem
	stale  *staleHolder
	hooks  testHooks
	// read counts the frames the pump has read off the socket; each frame's
	// seq is the count at its read.
	read atomic.Uint64
}

// newLiveConn arms staleness (socket open) and then starts the pump, in that
// order, so the timer exists before the first frame can reset it.
func newLiveConn(ctx context.Context, conn CableConn, clock Clock, staleAfter time.Duration, hooks testHooks) *liveConn {
	lc := &liveConn{
		conn:   conn,
		frames: make(chan pumpItem, pumpDepth),
		stale:  newStaleHolder(clock, staleAfter),
		hooks:  hooks,
	}
	go lc.pump(ctx)
	return lc
}

// pump reads frames and hands them to the state machine over the bounded
// queue. The staleness reset happens HERE, at frame receipt — pump-side, so
// frame-vs-deadline ordering is defined at the transport boundary regardless
// of queue depth or consumer latency (SPEC.md §23 "Cable Protocol Details").
// The pump exits by sending the terminating read error (unless the attempt
// was already cancelled) and closing the channel; the closed channel is the
// join signal disposal drains to.
func (lc *liveConn) pump(ctx context.Context) {
	defer close(lc.frames)
	for {
		data, err := lc.conn.ReadFrame(ctx)
		if err != nil {
			lc.handOff(ctx, pumpItem{err: err})
			return
		}
		// Stamped the moment the read returns, so a frame that was on the
		// wire before a renewal's command went out carries a place below
		// that command's cutoff in all but the instant between the two.
		seq := lc.read.Add(1)
		lc.stale.reset()
		if !lc.handOff(ctx, pumpItem{data: data, seq: seq}) {
			return
		}
	}
}

// handOff passes one item to the state machine over the bounded queue. The
// queue never drops: at capacity the pump BLOCKS, propagating back-pressure
// through the socket to TCP (SPEC.md §23 "Cable Protocol Details" — the
// state-machine-owned live buffer is the only place a frame can be dropped).
// A blocked hand-off suspends the staleness EVALUATION for as long as it
// lasts: a full queue proves the peer is sending faster than the connector
// consumes — the opposite of a dead peer — and a pump that is not reading
// cannot observe the resets that would prove liveness, so the absence of one
// is not evidence. It reports whether the item was handed off.
func (lc *liveConn) handOff(ctx context.Context, item pumpItem) bool {
	select {
	case lc.frames <- item:
		lc.handedOff(item)
		return true
	default:
	}
	lc.stale.suspend()
	defer func() {
		lc.stale.resume()
		if lc.hooks.pumpReleased != nil {
			lc.hooks.pumpReleased()
		}
	}()
	if lc.hooks.pumpBlocked != nil {
		lc.hooks.pumpBlocked()
	}
	select {
	case lc.frames <- item:
		lc.handedOff(item)
		return true
	case <-ctx.Done():
		return false
	}
}

func (lc *liveConn) handedOff(item pumpItem) {
	if lc.hooks.pumpHandedOff != nil {
		lc.hooks.pumpHandedOff(item.err != nil)
	}
}

// dispose tears the live connection down: closes the socket, cancels the
// attempt (its in-flight seam calls and the pump — same context), joins the
// pump, and stops the staleness timer.
//
// The CLOSE COMES FIRST, and the order is load-bearing rather than
// stylistic. §23 requires the connector to close the still-open socket
// explicitly — the rejected subscription Action Cable leaves open, and every
// terminal — and a close is only observable to the peer as a close frame.
// Cancellation is allowed to kill the connection outright (the seam contract
// says a cancelled read returns promptly, and the default transport's library
// aborts the socket to do it), so cancelling first races the close handshake
// and the peer sees an abrupt teardown instead. Close is documented to unblock
// ReadFrame, so the pump still exits; the cancel that follows is what returns
// any in-flight seam call promptly.
func (lc *liveConn) dispose(cancel context.CancelFunc) {
	_ = lc.conn.Close(closeCodeNormal, "")
	cancel()
	for range lc.frames { //nolint:revive // draining to the pump's close is the join
	}
	lc.stale.stop()
}

// staleHolder owns the per-socket staleness timer: armed at socket open,
// re-armed by the pump on every inbound frame of any kind. Because the pump
// swaps timers concurrently with the state machine's select, firings carry a
// generation: a firing whose generation is no longer current was superseded
// by a frame the pump received first, and is disregarded.
//
// Suspension while the pump is blocked on a full hand-off queue is realized
// AT EVALUATION, not at arming (SPEC.md §23 "Cable Protocol Details"): the
// timer stays armed throughout — `staleness` remains in every socket-open
// state's exact timer set — and a firing whose window overlapped a
// pump-blocked interval is disregarded and re-armed rather than dispatched. A
// firing whose window the pump spent reading is authoritative.
type staleHolder struct {
	mu      sync.Mutex
	clock   Clock
	d       time.Duration
	timer   Timer
	gen     int
	last    time.Time // last frame receipt (or arm); Now readings, deltas only
	stopped bool
	// blocked counts hand-offs currently blocked on the full queue, and
	// suspended latches whether the ARMED window has overlapped one: a firing
	// is evidence of a dead peer only if the pump spent the whole window able
	// to observe frames.
	blocked   int
	suspended bool
	// expired latches an AUTHORITATIVE firing that the state machine has not
	// observed yet — a window that closed while the consumer was inside a
	// delivery or a callback, with the pump reading throughout. Once latched
	// nothing re-arms over it: the fired timer stays put so the next select
	// the state machine runs still picks the firing up, and evaluate reports
	// it whatever else has happened since.
	expired bool
	// rearm wakes the state machine when the window is swapped from the pump
	// goroutine: a select pass holds ONE timer, so a swap is invisible to a
	// parked select until something else wakes it.
	rearm chan struct{}
}

func newStaleHolder(clock Clock, d time.Duration) *staleHolder {
	// The window's origin is read BEFORE the timer is armed, here and in arm.
	// Arming publishes the timer — a virtual clock's advance, or a real
	// clock's scheduler, can run between the two — and a `last` taken after
	// that lands INSIDE the window, understating the silence the expiry
	// reports (0s for a full expiry, once the advance is the one that fires
	// it). Taken before, it can only sit at or fractionally ahead of the
	// window's start, so the reported age is never short.
	last := clock.Now()
	return &staleHolder{
		clock: clock,
		d:     d,
		timer: clock.NewTimer(d, timerStaleness),
		last:  last,
		rearm: make(chan struct{}, 1),
	}
}

// rearmed is the wake channel for window swaps.
func (h *staleHolder) rearmed() <-chan struct{} { return h.rearm }

// current returns the armed timer and its generation for one select pass.
func (h *staleHolder) current() (Timer, int) {
	h.mu.Lock()
	defer h.mu.Unlock()
	return h.timer, h.gen
}

// reset re-arms the timer — pump-side, per inbound frame. The frame's receipt
// instant becomes the new window's origin only if the window was actually
// re-armed; a frame that arrived after the deadline had already fired does
// not move it (see arm).
func (h *staleHolder) reset() {
	h.mu.Lock()
	defer h.mu.Unlock()
	if h.stopped {
		return
	}
	// Read before arming, for newStaleHolder's reason.
	now := h.clock.Now()
	if h.arm() {
		h.last = now
	}
}

// arm replaces the armed timer with a fresh window, reporting whether it did.
// Callers hold h.mu.
//
// Stop's result is the ORDERING DISCRIMINATOR, not a formality: it reports
// whether the timer was still pending, so a false return means the deadline
// had already fired before this call. The generation guard's own premise is
// that a superseding frame is one "the pump received first" — but a bare
// gen++ supersedes unconditionally, including for a frame that arrived AFTER
// the window closed. SPEC.md §23 pins that ordering the other way: the reset
// happens pump-side at frame receipt precisely "so frame-vs-deadline ordering
// is well-defined at the transport boundary regardless of queue depth or
// consumer latency: a fired staleness deadline observed on return from a slow
// delivery is authoritative". Re-arming over such a firing erases it — and
// the state machine, which may be inside a slow delivery or an Observer
// callback and holding no timer at all, would never see the expired window,
// nor the timer that carried it once it was swapped out.
//
// So an already-fired window is LATCHED rather than superseded, and nothing
// re-arms afterwards. The one exemption is a window that overlapped a blocked
// hand-off: a full queue is a fast peer, not a dead one, so that firing is
// not evidence and re-arms as before.
func (h *staleHolder) arm() bool {
	if h.expired {
		return false
	}
	if !h.timer.Stop() && !h.suspended {
		h.expired = true
		return false
	}
	h.timer = h.clock.NewTimer(h.d, timerStaleness)
	h.gen++
	select {
	case h.rearm <- struct{}{}:
	default:
	}
	// The new window starts suspended only if the pump is blocked right now:
	// it is already unable to observe a reset.
	h.suspended = h.blocked > 0
	return true
}

// suspend marks the armed window as overlapping a blocked hand-off. A full
// queue means the peer is sending faster than the connector consumes — the
// opposite of a dead peer — and a pump that is not reading cannot observe the
// resets that would prove liveness.
func (h *staleHolder) suspend() {
	h.mu.Lock()
	defer h.mu.Unlock()
	h.blocked++
	h.suspended = true
}

// resume releases one blocked hand-off. When the last one clears, the window
// is re-armed fresh: the hand-off completing is itself proof the peer was
// sending, and the only window that can testify to a dead peer is one the pump
// spent reading from end to end.
func (h *staleHolder) resume() {
	h.mu.Lock()
	defer h.mu.Unlock()
	h.blocked--
	if h.blocked == 0 && !h.stopped {
		// suspended is true here by construction (suspend set it, and only arm
		// clears it — which cannot have run with blocked > 0), so this never
		// latches: a firing over a blocked window is not evidence. It is still
		// a no-op if an expiry was latched BEFORE the block, which is right —
		// that window closed while the pump was reading.
		h.arm()
	}
}

// evaluate decides one observed firing, returning the age of the silence when
// the firing is authoritative. It is disregarded when a frame the pump
// received first already superseded it (a stale generation), and when its
// window overlapped a pump-blocked interval — in which case the window is
// re-armed here, so the state's exact timer set is unchanged.
//
// A LATCHED expiry outranks both tests: it was already decided authoritative
// at the moment the deadline beat the frame that followed it (arm), and by
// then the window is over — a hand-off that blocks afterwards says nothing
// about it, and no re-arm can have moved the generation, since the latch
// stops them.
func (h *staleHolder) evaluate(gen int) (time.Duration, bool) {
	h.mu.Lock()
	defer h.mu.Unlock()
	if h.stopped {
		return 0, false
	}
	if h.expired {
		return h.clock.Now().Sub(h.last), true
	}
	if gen != h.gen {
		return 0, false
	}
	if h.suspended {
		h.arm()
		return 0, false
	}
	return h.clock.Now().Sub(h.last), true
}

// graceWake re-arms the staleness timer purely as a WAKE, after an
// authoritative expiry has already been decided and parked. It is the grace
// phase's only source of wake-ups (SPEC.md §23 "the bound on a superseded poll
// seam call"), and it is deliberately not a re-armed staleness WINDOW: the
// verdict is already rendered, and nothing re-evaluates it.
//
// Two things make it that rather than an ordinary re-arm, and both are
// requirements of the phase it wakes rather than conveniences.
//
// It LATCHES the expiry, which is what makes the phase immune to frame resets
// and to suspension. Once expired is set, arm returns false to everyone: the
// pump's per-frame reset no longer swaps the timer out, and neither does a
// blocked hand-off's release. The wake therefore lands at a fixed instant no
// peer can push, which is the property the phase needs — it bounds how long the
// connector waits for an abandoned seam call, and that has nothing to do with
// whether the peer is still talking.
//
// And it replaces the FIRED timer rather than leaving it. An authoritative
// firing is consumed from the channel, and latching stops anything from arming
// another, so after the expiry there is no wake left at all — which is exactly
// how the bounded wait became unbounded again.
//
// The caller names the wake's distance — the remainder to ITS deadline, not a
// window. An earlier revision always armed a full window, and a firing that
// landed late in the grace phase then pushed the only remaining wake almost a
// whole window past the deadline: the wait ended nearly two windows after the
// deferral instead of one. A non-positive remainder arms at zero — the
// deadline is due, and the immediate firing is the wake that lets the
// post-select check say so.
//
// It arms the same `staleness` kind: SPEC.md §23 pins its closed set of timer
// kinds and every state's exact timer set, both asserted by the cross-SDK
// fixtures, so a dedicated grace timer would be a spec change across six
// SDKs. The outstanding set is unchanged — {staleness} stays {staleness}.
func (h *staleHolder) graceWake(d time.Duration) {
	h.mu.Lock()
	defer h.mu.Unlock()
	if h.stopped {
		return
	}
	h.expired = true
	h.timer.Stop()
	h.timer = h.clock.NewTimer(max(d, 0), timerStaleness)
}

// latched reports an expiry the holder has already decided authoritative —
// arm's Stop-false verdict — with the silence it measured, whether or not the
// fired timer's channel has delivered yet. The two are not the same instant:
// the shipped SystemClock fires through time.AfterFunc, whose callback
// deregisters and THEN sends, so Stop reports false a moment before the
// channel is ready, and a probe that consults the channel alone would act
// on a socket whose verdict is already in.
func (h *staleHolder) latched() (time.Duration, bool) {
	h.mu.Lock()
	defer h.mu.Unlock()
	if h.stopped || !h.expired {
		return 0, false
	}
	return h.clock.Now().Sub(h.last), true
}

// stop cancels the timer permanently.
func (h *staleHolder) stop() {
	h.mu.Lock()
	defer h.mu.Unlock()
	h.stopped = true
	h.timer.Stop()
}

// liveBuffer is the state-machine-owned live-event buffer (SPEC.md §23
// "Semantic Signals"): only event-bearing frames are admitted, so it is
// denominated in events and every dropped entry has an id.
type liveBuffer struct {
	capacity int
	// events is the physical store, a head-indexed ring once it has grown to
	// capacity. It grows by append while filling (an idle consumer's buffer
	// stays small) and is never reallocated after that: the reslice-and-
	// append shape this replaced burned one slot of slice capacity per
	// overflow admit, so sustained overflow periodically reallocated and
	// copied the whole backing — an O(capacity) copy spike, and a transient
	// SECOND buffer's worth of retained payload at each growth step, the
	// exact retention class add's zeroing exists to prevent. Entries live at
	// [head, head+size) modulo len(events), and the layout invariant that
	// makes growth safe is that a wrap exists ONLY once the store has reached
	// capacity: below it the occupied range is contiguous and ends at or
	// before len(events), so an insert that lands at len(events) appends and
	// leaves every existing index valid under the grown modulus. A drain's
	// shifts move head off zero long before capacity, which is why the
	// insert has to ask "has the store reached capacity?" and never "does the
	// tail's index fall below the head?" — the latter is true of a
	// pre-capacity store whose tail has reached len(events), and wrapping
	// there and growing afterwards strands the wrapped entry under a modulus
	// it was not written against (2, 3, 4 read back as 2, 4, 3).
	events []Event
	head   int
	size   int
	// onChange reports the buffer's occupancy after every change. Test-only
	// (testHooks.bufferOccupancy); nil in production.
	onChange func(int)
}

func newLiveBuffer(capacity int, onChange func(int)) *liveBuffer {
	return &liveBuffer{capacity: capacity, onChange: onChange}
}

// add admits ev, returning the ids of any events dropped to make room —
// oldest first. Vacated and evicted slots are zeroed for shift's reason: a
// slot that no longer counts toward occupancy must not keep its event's
// strings reachable — under sustained overflow that is a second buffer's
// worth of payload held beyond the ceiling §23 publishes.
func (b *liveBuffer) add(ev Event) []int64 {
	var dropped []int64
	for b.size >= b.capacity {
		dropped = append(dropped, b.events[b.head].Key())
		b.events[b.head] = Event{}
		b.head = (b.head + 1) % len(b.events)
		b.size--
	}
	switch pos := b.head + b.size; {
	case pos < len(b.events):
		b.events[pos] = ev
	case len(b.events) < b.capacity:
		// Still filling: the occupied range is contiguous below capacity, so
		// pos == len(events) here and the store grows. Growing is the ONLY
		// move that keeps order once head has moved off zero — see the
		// layout invariant on the events field.
		b.events = append(b.events, ev)
	default:
		// Wrapped: the store is at capacity and the tail circles back below
		// the head (size < capacity == len(events) after the drops above, so
		// pos-len(events) < head).
		b.events[pos-len(b.events)] = ev
	}
	b.size++
	b.changed()
	return dropped
}

// shift removes and returns the oldest buffered event, reporting false when
// the buffer is empty. It is the drain's ONLY read, one event at a time: an
// event leaves the buffer exactly when it is about to be delivered, so
// occupancy always accounts for everything still pending and the capacity
// stays a bound on events held at once.
//
// Taking the whole buffer in one batch instead — the shape this replaced —
// let a drain hold `capacity` events outside the buffer while the buffer
// refilled to `capacity` behind them, so a slow drain retained twice the
// configured number of events and twice SPEC.md §23's published memory
// ceiling. Counting that batch against admission instead of removing it would
// need the batch to be evictable too (an overflow drops the OLDEST, which
// during a drain are precisely the taken ones), which is this method with a
// second container in front of it.
func (b *liveBuffer) shift() (Event, bool) {
	if b.size == 0 {
		return Event{}, false
	}
	ev := b.events[b.head]
	// Zeroing the vacated slot is what lets the payload go while the ring
	// retains its backing.
	b.events[b.head] = Event{}
	b.head = (b.head + 1) % len(b.events)
	b.size--
	b.changed()
	return ev, true
}

// snapshot returns the buffered events in logical, oldest-first order —
// the ring's physical layout is an implementation detail no reader may see.
func (b *liveBuffer) snapshot() []Event {
	out := make([]Event, 0, b.size)
	for i := range b.size {
		out = append(out, b.events[(b.head+i)%len(b.events)])
	}
	return out
}

func (b *liveBuffer) changed() {
	if b.onChange != nil {
		b.onChange(b.size)
	}
}

// catchUpHandoff is the typed boundary between the subscription lifecycle
// (this file) and the catch-up walk (SPEC.md §23 transitions 16–26): it
// carries everything a freshly confirmed subscription owns. The walk consumes
// it in catchup.go through loop.catchUp; the lifecycle side does not change
// shape for what the walk does with it.
type catchUpHandoff struct {
	// at is the live attempt: its cancellation scope, the open socket, the
	// running frame pump, and the armed staleness holder.
	at *attempt
	// entry is the selected entry cursor for the catch-up walk.
	entry Cursor
	// presentClass reports whether entry resolves at the server's present
	// head — the Entry Boundary's hold-then-save discipline applies — rather
	// than in served history (per-page saves).
	presentClass bool
	// buffer holds live events admitted before confirmation; its pre-cut
	// contents become the entry snapshot.
	buffer *liveBuffer
}

// cycleOutcome is what one connect cycle (or the catch-up continuation)
// reports back to the outer run loop.
type cycleOutcome struct {
	kind outcomeKind
	// retryAfter floors the next Backoff delay (server-directed; cap-exempt).
	retryAfter time.Duration
	// term is the terminal error element (outcomeTerminal only).
	term *TerminalError
}

type outcomeKind int

const (
	// outcomeFailed — a continuable failure: the attempt is already disposed
	// and the loop enters Backoff (transitions 4/7/9/14/15).
	outcomeFailed outcomeKind = iota + 1
	// outcomeTerminal — the feed ends with exactly one typed error element.
	outcomeTerminal
	// outcomeClosed — close()/cancellation: the universal edge to Closed, no
	// error element.
	outcomeClosed
)

// loop is one Events consumption's state machine. It runs entirely on the
// consumer's goroutine.
type loop struct {
	cfg    *config
	hooks  testHooks
	runCtx context.Context
	yield  func(Event, error) bool

	state connState
	// failedCycles is the reconnect-cycle failure count n — incremented per
	// failed cycle, reset on confirmation (transition 11 resets only this).
	failedCycles int
	// authFailures is the shared connection-level authorization counter:
	// unauthorized mints, `unauthorized` disconnects, and unauthorized polls
	// increment it; it resets ONLY on a successful poll page (catchup.go) —
	// never on confirmation.
	authFailures int

	// pollFailures is the consecutive-poll-failure index k behind the
	// `poll-retry` timer — separate from failedCycles, reset by any
	// successful poll page and by socket teardown.
	pollFailures int
	// position is the connector's in-memory position: authoritative for
	// resume and repair within the run, seeded by the checkpoint load under
	// the resume entry mode and advanced only by accepted poll pages. The
	// store is write-through durability; this field is never re-read from it
	// mid-run.
	position string
	// reentry latches the cursor a re-entry selected (transitions 17/18/19)
	// as RECONNECT state, held until a page replaces it. A re-entry's cursor
	// is the connector's whole answer to a position the server refused, went
	// gone on, or whose lineage a filter change ended — and it lives only in
	// the walk that chose it. Without the latch, a socket torn down before
	// the re-entry's first page lands drops back to a position the server
	// already rejected, or to the configured start mode, which for a
	// poll-served reset cursor means silently jumping to the present.
	reentry *reentryCursor
	// lastPollServedID is the highest event id the POLL lane has served on
	// this run — the reset cursor transitions 18/19 re-enter at, tracked
	// independently of delivery, dedupe, and the live lane (a live-delivered
	// id is never a reset cursor). Empty pages advance nothing; with no
	// poll-served id the re-entry is present-class.
	lastPollServedID int64
	// stopped latches a consumer break (a false yield): nothing is ever
	// yielded after it.
	stopped bool

	identifier     string
	subscribeFrame []byte
	buffer         *liveBuffer
	dedupe         *dedupe

	// deferred is the one pump receive the in-flight-poll servicing took out
	// of band and left for the walk's ordinary dispatch point (catchup.go's
	// pollPage). It belongs to the attempt that produced it: disposal clears
	// it, so a dead attempt's last frame can never leak into the next one.
	deferred *deferredFrame

	// catchUp is the post-confirmation continuation: the catch-up walk, the
	// entry boundary, the drain, and streaming (catchup.go).
	catchUp func(catchUpHandoff) cycleOutcome
}

func newLoop(runCtx context.Context, cfg *config, hooks testHooks) *loop {
	l := &loop{
		cfg:    cfg,
		hooks:  hooks,
		runCtx: runCtx,
		state:  stateIdle,
		buffer: newLiveBuffer(cfg.liveBufferCapacity, hooks.bufferOccupancy),
		dedupe: newDedupe(cfg.dedupeCapacity),
	}
	// Built once; identical bytes on every (re)connection and retransmit.
	l.identifier = subscribeIdentifier(cfg.lane, cfg.filters)
	l.subscribeFrame = subscribeCommand(l.identifier)
	l.catchUp = l.runCatchUp
	return l
}

func (l *loop) setState(s connState) {
	l.state = s
	if l.hooks.stateChanged != nil {
		l.hooks.stateChanged(s)
	}
}

// run executes the state machine. The checkpoint load comes first — exactly
// once, before the first mint, so its failure is terminal with zero wire
// attempts. Transition 1: the first cycle is then immediate — no backoff.
// Terminal outcomes yield exactly one error element; the universal Closed
// edge yields none.
func (l *loop) run(yield func(Event, error) bool) {
	l.yield = yield
	if l.runCtx.Err() != nil {
		l.setState(stateClosed)
		return
	}
	if terr := l.loadCheckpoint(); terr != nil {
		l.emitTerminal(terr)
		return
	}
	var delay time.Duration
	for {
		out := l.runCycle(delay)
		switch out.kind {
		case outcomeClosed:
			l.setState(stateClosed)
			return
		case outcomeTerminal:
			l.emitTerminal(out.term)
			return
		case outcomeFailed:
			// Close outranks the announcement here as everywhere: the failed
			// cycle's own observer callbacks (Disconnected, StaleConnection)
			// are supported Close sites, and runCtx is then already
			// cancelled when this outcome arrives — announcing Backoff and
			// asking the product clock for a reconnect timer would be
			// reconnect acts performed after Close returned, and a host
			// clock that blocks in NewTimer would keep the iteration and
			// Wait from reaching Closed at all.
			if l.runCtx.Err() != nil {
				l.setState(stateClosed)
				return
			}
			// The failed attempt is fully disposed, so the exact
			// outstanding-timer set on entry to Backoff is {backoff} — and
			// the timer is armed BEFORE the state is announced, as every
			// state's timer is, so an observer reacting to the announcement
			// sees the set §23 publishes for it rather than the empty set a
			// statement earlier.
			l.failedCycles++
			d := reconnectDelay(out.retryAfter, l.failedCycles, l.cfg.rand)
			t := l.cfg.clock.NewTimer(d, timerBackoff)
			l.setState(stateBackoff)
			select {
			case <-t.C():
				// Transition 2: Backoff → Minting; a fresh ticket is ALWAYS
				// minted next.
				delay = d
			case <-l.runCtx.Done():
				t.Stop()
				l.setState(stateClosed)
				return
			}
		}
	}
}

// runCycle runs one pass Minting → Connecting → AwaitingWelcome →
// AwaitingConfirmation, continuing into the catch-up handoff on
// confirmation. Every exit path has disposed the attempt (socket closed,
// pump joined, timers stopped) before returning — except the confirmed
// handoff, which transfers ownership to the catch-up continuation.
// emitTerminal is the ONE place a terminal element reaches the consumer, and
// it defers to Close.
//
// §23 makes close() a universal edge from every non-absorbing state and ends
// the iterator with NO error element, so a terminal must never outrank a Close
// the consumer has already taken. The race is real and is not hypothetical
// scheduling paranoia: the frame pump runs from socket open, so by the time a
// consumer callback calls Close there can already be a fatal frame queued, and
// the state machine's next select has two ready cases with no ordering between
// them. Go may take the frame.
//
// Checking here rather than at each select is deliberate. There are many
// selects and one exit, so the invariant belongs at the exit — a per-select
// check is a rule every future select has to remember, which is the shape that
// produced this defect in the first place.
func (l *loop) emitTerminal(term *TerminalError) {
	// The claim is atomic against Close (see Connector.claimTerminal), and
	// what it closes is narrow enough to name exactly. Close latches isClosed
	// and THEN cancels, both inside one critical section; a reader of runCtx
	// landing between those two statements sees a live context while Close is
	// already committed and about to return, and publishes a terminal element
	// to a consumer that closed. Deciding against the latch under the lock
	// that owns it has no such interval — the claim runs wholly before or
	// wholly after Close's critical section.
	//
	// No test discriminates this, and pretending otherwise would be worse than
	// saying so: the window is two adjacent statements inside Close, reaching
	// it needs a hook in production code that exists for nothing else, and
	// even then the behaviour it replaces is racy rather than reliably wrong.
	// It is kept because deciding against the authoritative latch is simply
	// the correct shape, not because a red proof forced it.
	//
	// Caller cancellation is the same universal edge — §23 draws it as
	// "close() / cancellation / consumer break", and Events promises all
	// three end iteration with no error element — but no mutex serializes
	// it: the caller's cancel is not Close and holds no connector lock, so
	// there is no latch to consult. The run-context read below is the
	// achievable ordering — best-effort, at the same one exit the claim
	// guards. A cancel observed here takes the Closed edge even though the
	// terminal outcome was already selected (the teardown between selection
	// and publication can span a socket close, so the cancel may precede
	// this point by an arbitrarily long, fully observable interval); one
	// landing after the read publishes the already-claimed terminal, the
	// same tolerance the claim's comment grants a Close that cancels a
	// moment after losing the claim.
	if l.runCtx.Err() != nil || !l.cfg.claimTerminal() {
		l.setState(stateClosed)
		return
	}
	l.setState(stateTerminal)
	l.yield(Event{}, term)
}

func (l *loop) runCycle(delay time.Duration) cycleOutcome {
	at := &attempt{}
	at.ctx, at.cancel = context.WithCancel(l.runCtx) //nolint:gosec // G118: deferred on the next line; the field is what disposeAttempt cancels early
	defer at.cancel()
	// Host code — observers, the signal handler, the checkpoint store, and
	// the consumer's own range body — runs on this goroutine, and any of it
	// can panic. An outer recovery that keeps the process alive must not
	// inherit a stranded attempt: a compliant CableConn is only required to
	// unblock reads when CLOSED, so an undisposed socket leaves its pump
	// parked forever, and a later Connector.Close cannot reach it (cancelRun
	// is cleared on unwind). Disposal is idempotent, so a panic past a path
	// that already disposed re-disposes harmlessly; the panic itself
	// propagates untouched. Phase timers held as locals are deliberately not
	// chased: unfired, they fire into nothing.
	// conn is declared ahead of the recovery so a socket that was dialed but
	// not yet owned by a liveConn — the product Clock panicking inside
	// newLiveConn, between the dial and the assignment of at.lc — is closed
	// on unwind rather than leaked with its pump never started.
	var conn CableConn
	defer func() {
		if r := recover(); r != nil {
			switch {
			case at.lc != nil:
				l.disposeAttempt(at, at.phase)
			default:
				if conn != nil {
					_ = conn.Close(closeCodeNormal, "")
				}
				if at.phase != nil {
					at.phase.Stop()
				}
			}
			panic(r)
		}
	}()

	// Transitions 1/2 → Minting. No timers are armed here (per-state
	// invariant: Minting's set is {}); mint cancellation rides the attempt
	// context.
	l.setState(stateMinting)
	// Close outranks the announcement, not just the act. A Connecting callback
	// after Close tells the host a connect attempt is beginning when §23's
	// universal Closed edge has already ruled one out — and the check that used
	// to be the only one here sat AFTER the callback, so it caught a Close
	// taken INSIDE the callback and missed every Close taken before it.
	if l.runCtx.Err() != nil {
		return cycleOutcome{kind: outcomeClosed}
	}
	if l.cfg.observer.Connecting != nil {
		l.cfg.observer.Connecting(l.failedCycles+1, delay)
	}
	// The observer runs on this goroutine and may Close from inside it, which
	// cancels synchronously (Connector.Close). Re-checking here is what turns
	// that cancellation into the universal Closed edge BEFORE the run's first
	// wire act, rather than one mint after it.
	if l.runCtx.Err() != nil {
		return cycleOutcome{kind: outcomeClosed}
	}
	ticket, err := l.cfg.minter.MintStreamTicket(at.ctx)
	if l.runCtx.Err() != nil {
		return cycleOutcome{kind: outcomeClosed}
	}
	if err != nil {
		return l.classifyMintFailure(err)
	}

	// Transition 3 → Connecting: dial the mint's url verbatim. The handshake
	// deadline arms on entry to Connecting, BEFORE dial — it spans
	// dial-to-welcome, so a stalled dial expires it (transition 7) — and
	// before the state is announced, so the announcement is made with the
	// set §23 publishes for Connecting already outstanding. The cable-URL
	// policy pre-check follows: a policy violation recurs on every re-mint,
	// so it is Terminal(invalid_cable_url), never Backoff, and the deadline
	// is stopped on the way out (a terminal's set is {}). The error never
	// carries the URL: the ticket rides in its query string.
	hs := l.cfg.clock.NewTimer(handshakeDeadline, timerHandshakeDeadline)
	at.phase = hs
	l.setState(stateConnecting)
	if derr := checkCableURL(ticket.URL, l.cfg.devHosts); derr != nil {
		hs.Stop()
		return cycleOutcome{kind: outcomeTerminal, term: &TerminalError{
			Reason: ReasonInvalidCableURL, Msg: derr.Reason, Err: derr,
		}}
	}
	type dialResult struct {
		conn     CableConn
		err      error
		panicked *seamPanic
	}
	dialCh := make(chan dialResult, 1)
	go func() {
		var r dialResult
		r.panicked = capturePanic(func() {
			r.conn, r.err = l.cfg.transport.Dial(at.ctx, ticket.URL, maxFrameBytes)
		})
		dialCh <- r
	}()
	select {
	case r := <-dialCh:
		if r.panicked != nil {
			// Re-raised here, on the state machine's goroutine: runCycle's
			// recovery stops the handshake deadline (no liveConn exists yet)
			// and the panic reaches the consumer as a host-code panic does.
			panic(r.panicked.value)
		}
		if l.runCtx.Err() != nil {
			hs.Stop()
			if r.conn != nil {
				_ = r.conn.Close(closeCodeNormal, "")
			}
			return cycleOutcome{kind: outcomeClosed}
		}
		if r.err != nil {
			hs.Stop()
			// A seam may return BOTH a connection and an error — Go permits
			// it and a transport that fails during the handshake can easily
			// do it — and the connection is ours to dispose of the moment we
			// decline it. Not closing leaked a socket per failed dial, which
			// under the reconnect cycle is a leak per backoff round.
			if r.conn != nil {
				_ = r.conn.Close(closeCodeNormal, "")
			}
			var derr *DialError
			if errors.As(r.err, &derr) && derr != nil && derr.Kind == DialPolicy {
				// The KIND is read; the text is not. This DialError came out
				// of CableTransport.Dial, a documented extension point, so
				// its Reason and its cause are host-authored — and the dialed
				// URL carries the ticket in its query string. Copying either
				// into the terminal would hand it to every consumer through
				// the channel Observer.Disconnected was hardened for, so the
				// message is the connector's own and no cause is retained.
				//
				// The pre-check above keeps its text and is not the same
				// case: its reasons are written in transport.go, and its two
				// interpolations are a URL scheme and a port, which url.Parse
				// constrains to alphanumerics and digits respectively.
				return cycleOutcome{kind: outcomeTerminal, term: &TerminalError{
					Reason: ReasonInvalidCableURL,
					Msg:    "the cable transport refused the mint's url as a policy violation",
				}}
			}
			return cycleOutcome{kind: outcomeFailed} // transition 7
		}
		if r.conn == nil {
			// (nil, nil) from a seam. Proceeding would install a nil
			// CableConn and panic on the first read; treating it as a
			// transient dial failure keeps the reconnect cycle honest and
			// costs one backoff round against a transport that is already
			// violating its contract.
			//
			// The handshake deadline is stopped FIRST, exactly as the error
			// branch above does. Leaving it armed carries it into Backoff,
			// whose exact outstanding-timer set is {backoff} — and a
			// transport returning this repeatedly accumulates one ghost
			// handshake-deadline per cycle, each of which fires later into a
			// state that has no edge for it.
			hs.Stop()
			return cycleOutcome{kind: outcomeFailed}
		}
		conn = r.conn
	case <-hs.C():
		// Transition 7: the deadline expired mid-dial — cancel the pending
		// dial (the seam contract requires a prompt return) and dispose any
		// connection it raced to open. A dial that answers cancellation by
		// panicking is a host panic like any other: re-raised once the
		// connection it may have returned is closed.
		at.cancel()
		if r := <-dialCh; r.conn != nil || r.panicked != nil {
			if r.conn != nil {
				_ = r.conn.Close(closeCodeNormal, "")
			}
			if r.panicked != nil {
				panic(r.panicked.value)
			}
		}
		return cycleOutcome{kind: outcomeFailed}
	case <-l.runCtx.Done():
		at.cancel()
		if r := <-dialCh; r.conn != nil || r.panicked != nil {
			if r.conn != nil {
				_ = r.conn.Close(closeCodeNormal, "")
			}
			if r.panicked != nil {
				hs.Stop()
				panic(r.panicked.value)
			}
		}
		hs.Stop()
		return cycleOutcome{kind: outcomeClosed}
	}

	// The dial's result can race the deadline: both ready, the select above
	// is random, and accepting the dial then installed the pump and announced
	// Connected for an attempt whose handshake window had already closed —
	// transition 7 bypassed by a coin flip. The deadline is authoritative,
	// the same expired-timer ordering the welcome and confirm branches read
	// Stop for — expressed here as a drain, because a deadline that has NOT
	// fired must keep running to `welcome` (it spans dial-to-welcome), so
	// Stop cannot be the probe.
	select {
	case <-hs.C():
		// Transition 7, exactly as if the deadline's own case had won.
		at.cancel()
		_ = conn.Close(closeCodeNormal, "")
		return cycleOutcome{kind: outcomeFailed}
	default:
	}

	// Transition 6 → AwaitingWelcome: staleness arms at socket open, the
	// pump starts, and the handshake deadline keeps running to `welcome`.
	//
	// The arming comes FIRST, before Observer.Connected, and the order is
	// load-bearing rather than stylistic (#763). Observer callbacks are host
	// code running on the consumer's goroutine — a log write, a metrics
	// emission, an error-tracker breadcrumb — and this one sat between the
	// socket opening and the window that measures silence on it. Whatever it
	// spent became time the window did not count: newStaleHolder reads its
	// origin at construction, so the window began when the callback returned,
	// not when the socket opened, and a peer that went silent immediately was
	// given that much extra grace before staleness could fire. §23 says the
	// window arms at socket open, and this line is what that means.
	//
	// Starting the pump ahead of the callback is the same trade and harmless:
	// the pump only fills a bounded channel that this goroutine drains later,
	// so nothing is observed out of order — Connected is observability, not a
	// gate.
	at.lc = newLiveConn(at.ctx, conn, l.cfg.clock, l.cfg.staleAfter, l.hooks)
	// The state is announced BEFORE Observer.Connected, for the same reason
	// the arming is: transition 6 is "dial ok; frame pump started", and both
	// are true the moment newLiveConn returns. Announced after, the callback
	// runs with staleness armed — AwaitingWelcome's exact timer set — while
	// the last announced state is still Connecting, whose set is
	// {handshake-deadline} alone, and host telemetry sampling both sees a
	// pair §23's per-state invariants say cannot exist.
	l.setState(stateAwaitingWelcome)
	if l.cfg.observer.Connected != nil {
		l.cfg.observer.Connected()
	}
	return l.awaitConfirmation(at, hs)
}

// classifyMintFailure maps a failed mint seam call onto transitions 4/5 or
// the out-of-inventory mint_failed edge. An error the adapter did not
// classify (not a *MintError) is treated as unrecoverable: the seam contract
// maps every generated outcome onto exactly one kind, and retrying an
// unclassifiable failure risks a tight loop on a permanent condition.
func (l *loop) classifyMintFailure(err error) cycleOutcome {
	var me *MintError
	if !errors.As(err, &me) {
		return cycleOutcome{kind: outcomeTerminal, term: &TerminalError{
			Reason: ReasonMintFailed, Msg: "unclassified mint failure", Err: err,
		}}
	}
	if me == nil {
		return cycleOutcome{kind: outcomeTerminal, term: &TerminalError{
			Reason: ReasonMintFailed, Msg: "unclassified mint failure", Err: errNilSeamError,
		}}
	}
	switch me.Kind {
	case MintTransient:
		return cycleOutcome{kind: outcomeFailed} // transition 4
	case MintThrottled:
		// Transition 4; Retry-After floors the next Backoff delay.
		return cycleOutcome{kind: outcomeFailed, retryAfter: me.RetryAfter}
	case MintUnauthorized:
		// Transition 4 below the threshold; transition 5 — the shared
		// connection-level counter's terminal — at the 3rd consecutive.
		l.authFailures++
		if l.authFailures >= authFailureThreshold {
			// The cause is rebuilt WITHOUT the generated error, as the poll
			// lane's threshold terminal rebuilds its own: §23's terminal table
			// attaches the generated error to mint_failed and poll_failed
			// only, and authorization_failed's contract is its counter
			// message alone. A generated error renders the request and the
			// response's own text, neither of which this terminal is
			// entitled to hand the consumer.
			return cycleOutcome{kind: outcomeTerminal, term: &TerminalError{
				Reason: ReasonAuthorizationFailed,
				Msg:    fmt.Sprintf("%d consecutive connection-level authorization failures", l.authFailures),
				Err:    &MintError{Kind: MintUnauthorized},
			}}
		}
		// No retryAfter: SPEC pins `unauthorized` as "a kind carrying no
		// retry_after" (row 4: "the backoff draw alone governs"), so a
		// seam-supplied value is a contract violation and must not floor
		// the reconnect delay.
		return cycleOutcome{kind: outcomeFailed}
	case MintUnrecoverable:
		return cycleOutcome{kind: outcomeTerminal, term: &TerminalError{Reason: ReasonMintFailed, Err: err}}
	default:
		return cycleOutcome{kind: outcomeTerminal, term: &TerminalError{
			Reason: ReasonMintFailed, Msg: fmt.Sprintf("unknown mint error kind %d", int(me.Kind)), Err: err,
		}}
	}
}

// awaitConfirmation drives AwaitingWelcome and AwaitingConfirmation
// (transitions 8–15 plus the state-generic protocol-fatal and invalid-frame
// dispatch). The caller has already taken transition 6 — the state is
// AwaitingWelcome on entry, announced before Observer.Connected fired.
// deadline is the running handshake-deadline on entry; `welcome` re-arms it
// as the confirmation-deadline (transition 8).
func (l *loop) awaitConfirmation(at *attempt, deadline Timer) cycleOutcome {
	for {
		staleTimer, staleGen := at.lc.stale.current()
		select {
		case <-l.runCtx.Done():
			l.disposeAttempt(at, deadline)
			return cycleOutcome{kind: outcomeClosed}
		case <-deadline.C():
			// Transition 9 (handshake lapse) or 14 (confirmation lapse):
			// full teardown — conn, pump, and ALL the attempt's timers —
			// then a jittered fresh-ticket retry. A verdict the pump has
			// already queued outranks the lapse: the frame arm would have
			// dispatched it, but a deadline firing in the same instant is a
			// both-ready select, and losing that coin flip must not turn a
			// terminal rejection into a reconnect.
			return l.lapse(at)
		case <-at.lc.stale.rearmed():
			continue
		case <-staleTimer.C():
			age, ok := at.lc.stale.evaluate(staleGen)
			if !ok {
				// Superseded by a frame the pump received first, or suspended
				// by a blocked hand-off and re-armed.
				continue
			}
			// Staleness expiry — rows 9/15's staleness trigger.
			return l.staleTeardown(at, deadline, age)
		case item, ok := <-at.lc.frames:
			if !ok {
				// The pump exited without a terminating error — only
				// possible under a cancellation race; treat as a socket
				// failure.
				l.disposeAttempt(at, deadline)
				l.observeDisconnected("", errors.New("event feed frame pump exited"))
				return cycleOutcome{kind: outcomeFailed}
			}
			// Close outranks a ready item: cancellation makes the conforming
			// ReadFrame return its cancellation error, the pump hands it
			// off, and both this case and runCtx.Done() are then ready —
			// dispatching the item would report the consumer's own Close to
			// Observer.Disconnected as a socket failure, after Close
			// returned. The universal edge wins the both-ready race.
			if l.runCtx.Err() != nil {
				l.disposeAttempt(at, deadline)
				return cycleOutcome{kind: outcomeClosed}
			}
			// A latched expiry outranks a ready frame, exactly as on the
			// Streaming frame arm (catchup.go): a frame received after the
			// window fired did not reset it, and handling it first admits a
			// correlated message to the loop-wide buffer — which survives
			// the teardown and resurfaces after reconnect — or hands a
			// confirmation a live catch-up on a socket whose staleness
			// verdict is already in. evaluate arbitrates: a frame the pump
			// received first moved the generation and is handled as ever —
			// except a terminal verdict in hand, which outranks the expiry as
			// it outranks every recoverable teardown.
			if f, ok := l.serverVerdict(item); ok {
				return l.dispatchServerVerdict(at, deadline, f)
			}
			if out, done := l.expiredStaleness(at, deadline); done {
				return out
			}
			if out, done := l.handleFrame(at, &deadline, item); done {
				return out
			}
		}
	}
}

// writeSubscribe sends the subscribe command, BOUNDED by the phase deadline
// that is running when it is sent.
//
// This is the one place the state machine hands control to the transport
// synchronously while a deadline governs the phase, and left synchronous it
// defeats that deadline outright. `CableConn.WriteFrame` may block — a peer
// whose receive window has closed, or any seam implementation that returns
// only when its context is cancelled — and the context in question is
// `at.ctx`, which nothing cancels but a teardown this very write is blocking.
// The state machine cannot return to its select, so neither the handshake nor
// the confirmation deadline can ever be observed, and the feed hangs after
// `welcome` until the consumer closes the connector.
//
// Running the write on its own goroutine and selecting the deadline against
// it restores the bound: a lapse takes transition 9/14 exactly as it would
// have had the write never blocked, and disposal's cancel is what returns the
// abandoned write (the seam contract requires a cancelled write to return
// promptly, and Close is documented to unblock it too).
//
// Staleness is in this select too. An earlier revision left it out on the
// stated premise that the phase deadline is always the tighter bound, and the
// premise is false twice over: the 7.5s staleness window undercuts even the
// default 10s handshake deadline on an immediate first welcome, and a
// duplicate welcome resends the subscribe under the confirmation deadline,
// which is configurable to anything — a dead socket then sat blocked in the
// write arbitrarily past the expiry that rows 9/15 say tears it down. So this
// wait carries the case like every other socket-open wait, generation dance
// and all.
func (l *loop) writeSubscribe(at *attempt, deadline *Timer) (cycleOutcome, bool) {
	type writeResult struct {
		err      error
		panicked *seamPanic
	}
	written := make(chan writeResult, 1)
	go func() {
		var r writeResult
		r.panicked = capturePanic(func() { r.err = at.lc.conn.WriteFrame(at.ctx, l.subscribeFrame) })
		written <- r
	}()
	for {
		staleTimer, staleGen := at.lc.stale.current()
		select {
		case r := <-written:
			if r.panicked != nil {
				// Re-raised on the state machine's goroutine; runCycle's
				// recovery disposes the live attempt.
				panic(r.panicked.value)
			}
			werr := r.err
			// Close outranks the write's result: cancellation surfaces
			// through a conforming WriteFrame as its own error, so `written`
			// and runCtx.Done() can be ready together — and dispatching the
			// result reported the consumer's own Close to
			// Observer.Disconnected as a socket failure, after Close
			// returned. The Closed edge wins the both-ready race, for a
			// clean completion exactly as for an error: either is post-Close
			// work.
			if l.runCtx.Err() != nil {
				l.disposeAttempt(at, *deadline)
				return cycleOutcome{kind: outcomeClosed}, true
			}
			// The expired window outranks the write's result too: both can be
			// ready, and accepting a completed subscribe on a socket whose
			// staleness verdict is already in announces AwaitingConfirmation
			// and arms a confirmation deadline for one select turn on a dead
			// socket — or reports a failed write as the failure, where the
			// verdict was the window's. The teardown it takes is the stale
			// arm's, queued-verdict scan included: which arm won the select
			// must not decide whether a queued rejection is honoured.
			if out, done := l.expiredStaleness(at, *deadline); done {
				return out, true
			}
			if werr != nil {
				return l.failSocket(at, *deadline, werr), true
			}
			if l.hooks.subscribeWritten != nil {
				l.hooks.subscribeWritten()
			}
			return cycleOutcome{}, false
		case <-l.runCtx.Done():
			l.disposeAttempt(at, *deadline)
			return cycleOutcome{kind: outcomeClosed}, true
		case <-(*deadline).C():
			// The server's own verdict outranks the lapse: this wait has no
			// frame arm — a write in flight cannot dispatch frames without
			// re-entering the handshake it is part of — so a disconnect or a
			// correlated rejection the pump queued while a conforming
			// transport kept the write blocked would otherwise die with the
			// socket, and the connector would reconnect into a verdict §23
			// says is terminal with zero reconnects. lapse scans first.
			return l.lapse(at), true
		case <-at.lc.stale.rearmed():
		case <-staleTimer.C():
			age, ok := at.lc.stale.evaluate(staleGen)
			if !ok {
				continue
			}
			// Rows 9/15's staleness trigger, observed mid-write; disposal's
			// cancel is what returns the abandoned write.
			return l.staleTeardown(at, *deadline, age), true
		}
	}
}

// errDeadlineLapsed names the deadline that lapsed in the given state.
func errDeadlineLapsed(s connState) error {
	if s == stateAwaitingWelcome {
		return errors.New("event feed handshake deadline lapsed before welcome")
	}
	return errors.New("event feed confirmation deadline lapsed before confirm_subscription")
}

// queuedServerVerdict scans what the pump has already handed off — plus the
// one frame a blocked hand-off is holding, the same pumpDepth+1 bound the
// drain's scan carries — for the server's own verdict on the socket
// (serverVerdict), and dispatches it when one is found. It runs wherever the
// connector is about to tear the attempt down for a LOCAL reason — a lapsed
// deadline, an expired window, a read or write error, an invalid frame —
// because a queued disconnect or rejection is the server's last word and
// outranks every one of those: a garbled frame ahead of a queued
// invalid_event_stream_command reconnected into the rejection, a lapse
// ahead of a queued pre-welcome `unauthorized` skipped the shared counter.
// Everything else it dequeues is discarded: every other frame is either
// liveness, which the teardown makes moot, or a socket outcome that ends the
// attempt exactly as the teardown is about to.
func (l *loop) queuedServerVerdict(at *attempt, pending Timer) (cycleOutcome, bool) {
	for range pumpDepth + 1 {
		select {
		case item, ok := <-at.lc.frames:
			if !ok {
				return cycleOutcome{}, false
			}
			if f, ok := l.serverVerdict(item); ok {
				return l.dispatchServerVerdict(at, pending, f), true
			}
		default:
			return cycleOutcome{}, false
		}
	}
	return cycleOutcome{}, false
}

// serverVerdict classifies one pump item as the server's own verdict on the
// socket, which outranks any local reason for tearing it down: a raw
// disconnect frame of ANY reason — the reason-string dispatch decides what
// it means (protocol-fatal terminal from every state; a pre-welcome
// `unauthorized` increments the shared counter and is terminal at its
// threshold; `remote` and the rest a socket drop), and only the dispatch may
// decide it, since a scan that recognised the fatal alone would discard an
// `unauthorized` the counter needed — or a correlated `reject_subscription`
// once a subscribe has been sent (transition 12 is drawn from
// AwaitingConfirmation alone, exactly as handleFrame gates it).
func (l *loop) serverVerdict(item pumpItem) (frame, bool) {
	if item.err != nil {
		return frame{}, false
	}
	f, err := parseFrame(item.data)
	if err != nil {
		return frame{}, false
	}
	switch {
	case f.kind == frameDisconnect:
		return f, true
	case f.kind == frameReject && l.state == stateAwaitingConfirmation && f.identifier == l.identifier:
		return f, true
	}
	return frame{}, false
}

// dispatchServerVerdict takes a verdict serverVerdict classified: a
// disconnect through the ordinary reason dispatch, the rejection as
// transition 12 — deadline cancelled, socket explicitly closed, zero
// reconnects.
func (l *loop) dispatchServerVerdict(at *attempt, pending Timer, f frame) cycleOutcome {
	if f.kind == frameDisconnect {
		if l.hooks.frameHandled != nil {
			l.hooks.frameHandled(f.kind)
		}
		return l.dispatchDisconnect(at, pending, f)
	}
	if l.hooks.frameHandled != nil {
		l.hooks.frameHandled(f.kind)
	}
	l.disposeAttempt(at, pending)
	return cycleOutcome{kind: outcomeTerminal, term: &TerminalError{
		Reason: ReasonSubscriptionRejected,
		Msg:    "the server rejected the EventsChannel subscription",
	}}
}

// handleFrame dispatches one pump item in AwaitingWelcome /
// AwaitingConfirmation. It returns done=true when the cycle is over —
// including the confirmed handoff's own outcome flowing back through it.
func (l *loop) handleFrame(at *attempt, deadline *Timer, item pumpItem) (cycleOutcome, bool) {
	if item.err != nil {
		// Socket failure: peer close, read error, or the transport's
		// frame-size rejection (rows 9/15).
		return l.failSocket(at, *deadline, item.err), true
	}
	f, err := parseFrame(item.data)
	if err != nil {
		// Invalid-frame class, parse shape: a peer protocol violation
		// dispatched as a socket failure — never terminal, never a silent
		// skip (SPEC.md §23 "Cable Protocol Details").
		return l.failSocket(at, *deadline, err), true
	}
	if l.hooks.frameHandled != nil {
		l.hooks.frameHandled(f.kind)
	}
	switch f.kind {
	case frameWelcome:
		// Transition 8 on the first welcome; a duplicate welcome resends
		// the identical subscribe bytes (stock behavior — the server
		// absorbs identical retransmits) without touching the deadline.
		if out, done := l.writeSubscribe(at, deadline); done {
			return out, true
		}
		if l.state == stateAwaitingWelcome {
			if !(*deadline).Stop() {
				// The handshake deadline had ALREADY FIRED. Stop's result is
				// the ordering discriminator here for the same reason it is
				// in staleHolder.arm: the frame and the expiry were both
				// ready and the select picked one at random. Re-arming over
				// the firing would swap the expired timer out for a fresh
				// confirmation window and accept a welcome that arrived past
				// the deadline — transition 9's lapse, silently converted
				// into a live handshake half the time it happens.
				return l.lapse(at), true
			}
			*deadline = l.cfg.clock.NewTimer(l.cfg.confirmationDeadline, timerConfirmationDeadline)
			at.phase = *deadline
			// The FIRST welcome's advert is the socket's renewal offer
			// (renew.go); a duplicate welcome is liveness and offers nothing.
			if f.hasExpiresAt {
				at.renew = l.newRenewal(f.expiresAt)
			}
			l.setState(stateAwaitingConfirmation)
			if at.renew != nil && l.cfg.observer.StreamDeadline != nil {
				l.cfg.observer.StreamDeadline(f.expiresAt)
				if l.runCtx.Err() != nil {
					l.disposeAttempt(at, *deadline)
					return cycleOutcome{kind: outcomeClosed}, true
				}
			}
		}
		return cycleOutcome{}, false
	case framePing, frameUnknown, frameRenewed, frameRenewRefused:
		// Liveness only — the pump already reset staleness. Nothing is
		// renewed before confirmation, so no reply here answers anything.
		return cycleOutcome{}, false
	case frameConfirm:
		if l.state != stateAwaitingConfirmation || f.identifier != l.identifier {
			// Pre-subscribe, or a foreign identifier: ignored.
			return cycleOutcome{}, false
		}
		// Transition 11: cancel the deadline, reset the attempt counter
		// (the authorization counter resets only on a successful poll
		// page), select the entry cursor, hand off to catch-up.
		if !(*deadline).Stop() {
			// The confirmation deadline had already fired — the same select
			// race the welcome branch above reads Stop for, and the same
			// answer. Proceeding here is worse than proceeding there: the
			// connector would announce Confirmed and enter catch-up on a
			// subscription whose confirmation arrived past transition 14's
			// deadline, so the lapse is not merely swallowed but overwritten
			// by a successful handoff.
			return l.lapse(at), true
		}
		l.failedCycles = 0
		if l.cfg.observer.Confirmed != nil {
			l.cfg.observer.Confirmed()
		}
		entry, present := l.entryCursor()
		return l.catchUp(catchUpHandoff{at: at, entry: entry, presentClass: present, buffer: l.buffer}), true
	case frameReject:
		if l.state != stateAwaitingConfirmation || f.identifier != l.identifier {
			// A foreign identifier, or a rejection that arrived before the
			// connector had sent any subscribe command at all. §23 draws
			// transition 12 only from AwaitingConfirmation, and the confirm
			// branch above already gates on exactly that. Ungated, this is
			// the connector's single most severe verdict — Terminal with
			// ZERO reconnects — produced against zero subscription attempts
			// by one unsolicited frame from a peer that has only completed
			// the WebSocket handshake.
			return cycleOutcome{}, false
		}
		// Transition 12: always terminal — cancel the deadline, explicitly
		// close the still-open socket (Action Cable leaves a rejected
		// socket open), ZERO reconnects.
		l.disposeAttempt(at, *deadline)
		return cycleOutcome{kind: outcomeTerminal, term: &TerminalError{
			Reason: ReasonSubscriptionRejected,
			Msg:    "the server rejected the EventsChannel subscription",
		}}, true
	case frameDisconnect:
		return l.dispatchDisconnect(at, *deadline, f), true
	case frameMessage:
		if f.identifier != l.identifier {
			return cycleOutcome{}, false
		}
		ev, derr := decodeLiveEvent(l.cfg.lane, f.message)
		if derr != nil {
			// Invalid-frame class, decode shape: same socket-failure
			// disposition as the parse shape.
			return l.failSocket(at, *deadline, derr), true
		}
		return l.admitLive(at, *deadline, ev)
	}
	return cycleOutcome{}, false
}

// dispatchDisconnect applies §23's reason-string dispatch — never the
// reconnect flag alone — to a raw disconnect text frame read pre-confirm.
// The attempt is disposed first either way: a disconnect frame is the
// server's last word on this socket.
func (l *loop) dispatchDisconnect(at *attempt, deadline Timer, f frame) cycleOutcome {
	preWelcome := l.state == stateAwaitingWelcome
	l.disposeAttempt(at, deadline)
	l.observeDisconnected(observableDisconnectReason(f.reason), nil)
	switch f.reason {
	case disconnectReasonProtocolFatal:
		// Transition 13 — and the state-generic rule for AwaitingWelcome:
		// the server's own protocol verdict is terminal from every
		// socket-open state, never retried into.
		return cycleOutcome{kind: outcomeTerminal, term: &TerminalError{
			Reason: ReasonProtocolFatal,
			Msg:    "server disconnected: " + f.reason,
		}}
	case disconnectReasonUnauthorized:
		if preWelcome {
			// Rows 9/10: `unauthorized` arrives only pre-welcome at the
			// verified head — a fresh-ticket retry below the shared
			// counter's threshold, terminal at the 3rd consecutive.
			l.authFailures++
			if l.authFailures >= authFailureThreshold {
				return cycleOutcome{kind: outcomeTerminal, term: &TerminalError{
					Reason: ReasonAuthorizationFailed,
					Msg:    fmt.Sprintf("%d consecutive connection-level authorization failures", l.authFailures),
				}}
			}
			return cycleOutcome{kind: outcomeFailed}
		}
		// Wire-impossible post-welcome: a socket drop (row 15) with NO
		// counter increment — the reconnect cycle re-mints, and a genuinely
		// revoked user's mint then fails and increments the counter.
		return cycleOutcome{kind: outcomeFailed}
	default:
		// `remote`, unrecognized reasons, and any reconnect flag: a socket
		// drop (rows 9/15). Unknown reasons are never guessed into a
		// terminal class and never increment the authorization counter.
		return cycleOutcome{kind: outcomeFailed}
	}
}

// admitLive admits a live event to the buffer — the live buffer is the only
// carrier of an in-flight-at-entry straggler — and dispatches the
// BufferOverflow semantic signal at drop time, the first consumer-context
// opportunity (SPEC.md §23 "Semantic Signals").
//
// It is the single place a drop is dispatched from, on whichever path observed
// it: the pre-confirmation and Streaming dispatches, the bounded admission
// passes, the drain's scan, and the servicing of frames arriving while a poll
// seam call is in flight. Every one of them runs on the consumer's goroutine,
// which is what makes drop time an opportunity to dispatch on rather than
// something to park until a later cut — a cut a stalled or failing call may
// never reach.
func (l *loop) admitLive(at *attempt, deadline Timer, ev Event) (cycleOutcome, bool) {
	// Close outranks the admission itself. Every path that admits is a
	// receive from the pump's queue, and after Close the queue is being
	// drained toward a buffer the next run never reads — an admission then
	// can only manufacture a drop, and with it a BufferOverflow observer call
	// and a handler dispatch that run after Close returned. Checked HERE, at
	// the one place every admission passes, rather than only at the arms that
	// happen to receive: an accepting handler that closed the connector is
	// then refused its next admission wherever the pass it returned into
	// receives it, instead of continuing until that pass's own dispatch point.
	if l.runCtx.Err() != nil {
		l.disposeAttempt(at, deadline)
		return cycleOutcome{kind: outcomeClosed}, true
	}
	dropped := l.buffer.add(ev)
	if len(dropped) == 0 {
		return cycleOutcome{}, false
	}
	signal := BufferOverflow{DroppedIDs: dropped, DroppedCount: len(dropped)}
	if l.hooks.signalRaised != nil {
		l.hooks.signalRaised(signal)
	}
	if l.cfg.observer.BufferOverflow != nil {
		l.cfg.observer.BufferOverflow(len(dropped))
	}
	// Close outranks the semantic dispatch: the observer above is a
	// supported Close site, and the handler is host code that may block —
	// run after Close returned, it keeps the iteration and Wait from
	// terminating, and its disposition would govern a feed the consumer
	// already ended.
	if l.runCtx.Err() != nil {
		l.disposeAttempt(at, deadline)
		return cycleOutcome{kind: outcomeClosed}, true
	}
	if l.cfg.handler != nil && l.cfg.handler(signal) == Accept {
		// Accept: the consumer owns the acknowledged incompleteness; the
		// feed continues (acceptance is not license to skip retained
		// deliveries — the catch-up slice's save-ordering invariant).
		return cycleOutcome{}, false
	}
	// No handler — or Terminate: Terminal(buffer_overflow), no save.
	l.disposeAttempt(at, deadline)
	return cycleOutcome{kind: outcomeTerminal, term: &TerminalError{
		Reason: ReasonBufferOverflow,
		Msg:    fmt.Sprintf("live buffer overflow: %d event(s) dropped", len(dropped)),
	}}, true
}

// reentryCursor is a latched re-entry: the cursor transitions 17/18/19
// selected and the entry class it carries.
type reentryCursor struct {
	cursor       Cursor
	presentClass bool
}

// acceptPosition records a position an accepted poll page moved the connector
// to. It is also what releases a latched re-entry — "until a page replaces
// it" is exactly this assignment, so a present-class re-entry stays latched
// through its whole walk and drain (nothing durable has moved until the held
// save) while a position-resume one is released by its first saved page.
//
// position is non-empty at both call sites, and must stay that way: the walk
// refuses a page that carries no position outright, and the held save is
// guarded on `held != ""`. An empty one assigned here does not preserve the
// old cursor — entryCursor selects on `l.position != ""`, so it falls through
// to a bare present entry and silently skips history. (`l.position = ""` IS
// legitimate, but only from reenterAtResetCursor, which means it deliberately:
// the server refused the cursor and there is nothing to resume from.)
func (l *loop) acceptPosition(position string) {
	l.position = position
	l.reentry = nil
}

// entryCursor selects the catch-up entry cursor and whether it is
// present-class (SPEC.md §23 "Entry Boundary"). Three sources, in priority
// order, and the distinction between them is the point:
//
//   - A LATCHED re-entry wins outright. It is the connector's live answer to
//     a 410/400-position/409, still unreplaced by a page, and every other
//     source is a cursor the server has already refused or superseded.
//   - The IN-MEMORY position — accepted from a page earlier in this run, or
//     seeded by the checkpoint load under the resume mode — comes next: it is
//     authoritative within a run, so a reconnect resumes where the feed
//     actually got to rather than re-entering at the mode's original cursor.
//   - Otherwise the configured Start mode, which is the ONLY source for the
//     explicit modes on a fresh run. `StartPresent`, `StartBeginning` and
//     `StartAfter` promise `since=now`, `since=0` and `since=<id>`; only
//     `StartResume` is defined as "the stored position if any", which is why
//     the load seeds the in-memory position for that mode alone (see
//     loadCheckpoint) rather than here.
func (l *loop) entryCursor() (Cursor, bool) {
	if l.reentry != nil {
		return l.reentry.cursor, l.reentry.presentClass
	}
	if l.position != "" {
		return Cursor{Position: l.position}, false
	}
	switch l.cfg.start.kind {
	case startPresent:
		return Cursor{Since: sincePresent}, true
	case startBeginning:
		return Cursor{Since: "0"}, false
	case startAfter:
		return Cursor{Since: strconv.FormatInt(l.cfg.start.eventID, 10)}, false
	case startAtPosition:
		return Cursor{Position: l.cfg.start.position}, false
	default: // startResume
		return Cursor{}, true
	}
}

// disposeAttempt tears one attempt down: stops the phase deadline (nil when
// it already fired), cancels the attempt context — which also cancels any
// in-flight seam call or write belonging to it — closes the connection,
// joins the pump, and stops the staleness timer. The next state is entered
// with the attempt's timer set empty.
func (l *loop) disposeAttempt(at *attempt, deadline Timer) {
	// The deferred frame belongs to the attempt that produced it: a disposed
	// attempt's last out-of-band receive is gone with its socket.
	l.deferred = nil
	if deadline != nil {
		deadline.Stop()
	}
	if at.renew != nil {
		at.renew.stop()
	}
	if at.lc != nil {
		at.lc.dispose(at.cancel)
	} else {
		at.cancel()
	}
}

// observeDisconnected reports one socket teardown. Both arguments are reduced
// to closed vocabularies first: reason by observableDisconnectReason, err by
// observableSocketError.
func (l *loop) observeDisconnected(reason string, err error) {
	if l.cfg.observer.Disconnected != nil {
		l.cfg.observer.Disconnected(truncateErrorText(reason), observableSocketError(err))
	}
}

// observeStale reports one staleness teardown: StaleConnection carrying the
// silence the verdict measured, then the same errStaleConnection disconnect
// every staleness edge reports. One helper so the pair cannot drift apart
// between the arms that fire it.
func (l *loop) observeStale(age time.Duration) {
	if l.cfg.observer.StaleConnection != nil {
		l.cfg.observer.StaleConnection(age)
	}
	l.observeDisconnected("", errStaleConnection)
}

// expiredStaleness probes the staleness timer WITHOUT waiting on it, and takes
// the current state's staleness edge when an authoritative expiry is already
// in: full teardown (pending is the state's own timer, stopped with the
// attempt), StaleConnection, then the disconnect. A firing that is not
// evidence — superseded by a frame the pump received first, or overlapping a
// blocked hand-off — is disregarded under the same rule every select applies,
// and evaluate re-arms it.
//
// It is the arbiter every arm that is about to do something ELSE on the
// socket runs first: follow a repair cadence or a poll-retry into a walk,
// accept a subscribe write, dispatch a ready frame, or issue a poll. Each of
// those makes an already-rendered verdict look in-flight — a walk's first
// poll defers it and grants a grace phase, a frame delivers from a socket
// whose death is already decided — where §23 says the state's own failure
// edge fires directly, staleness among its triggers.
func (l *loop) expiredStaleness(at *attempt, pending Timer) (cycleOutcome, bool) {
	age, ok := l.probeStaleness(at)
	if !ok {
		return cycleOutcome{}, false
	}
	return l.staleTeardown(at, pending, age), true
}

// staleTeardown is every staleness edge's teardown: a queued terminal verdict
// first, then the full disposal and the StaleConnection-then-Disconnected
// report. The scan comes first because staleness is a recoverable verdict and
// a queued protocol-fatal disconnect or correlated rejection is not — a
// teardown that discarded one would reconnect into a rejection §23 says is
// terminal with zero reconnects, and which arm of a select observed the
// expiry must not decide that.
func (l *loop) staleTeardown(at *attempt, pending Timer, age time.Duration) cycleOutcome {
	if out, done := l.queuedServerVerdict(at, pending); done {
		return out
	}
	l.disposeAttempt(at, pending)
	l.observeStale(age)
	return cycleOutcome{kind: outcomeFailed}
}

// failSocket is every recoverable socket-failure teardown — a read error, a
// peer close, an invalid frame, a failed write: the server's last word first
// if the pump has already queued it, else the full disposal and the
// Disconnected report carrying the cause. The scan is what keeps a
// recoverable outcome that arrived first from ending the cycle over a
// verdict that arrived behind it — a garbled frame ahead of a queued
// invalid_event_stream_command reconnected into the rejection.
func (l *loop) failSocket(at *attempt, pending Timer, err error) cycleOutcome {
	if out, done := l.queuedServerVerdict(at, pending); done {
		return out
	}
	l.disposeAttempt(at, pending)
	l.observeDisconnected("", err)
	return cycleOutcome{kind: outcomeFailed}
}

// lapse is the phase deadline's teardown (transitions 9 and 14), the same
// scan first: the deadline is spent, so the attempt's timer set is empty
// from here and disposal is handed nil.
func (l *loop) lapse(at *attempt) cycleOutcome {
	if out, done := l.queuedServerVerdict(at, nil); done {
		return out
	}
	lapsed := errDeadlineLapsed(l.state)
	l.disposeAttempt(at, nil)
	l.observeDisconnected("", lapsed)
	return cycleOutcome{kind: outcomeFailed}
}

// probeStaleness is expiredStaleness's verdict without its teardown: the
// non-blocking evaluate alone, for a caller that has something to do between
// learning the window has expired and disposing the attempt.
func (l *loop) probeStaleness(at *attempt) (time.Duration, bool) {
	// The latch outranks the channel: an expiry arm has already decided
	// authoritative is one whether or not the firing has been delivered yet
	// (staleHolder.latched).
	if age, ok := at.lc.stale.latched(); ok {
		return age, true
	}
	staleTimer, staleGen := at.lc.stale.current()
	select {
	case <-staleTimer.C():
		return at.lc.stale.evaluate(staleGen)
	default:
		return 0, false
	}
}

// errSocketFailed is the generic cause an unrecognized socket failure is
// reported as.
var errSocketFailed = errors.New("event feed socket failed")

// observableSocketError reduces a teardown cause to what may be logged.
//
// The connector's OWN errors pass through: they are sentinels and typed values
// it constructs, so their text is its own. Anything else came out of a seam —
// CableConn.ReadFrame, WriteFrame, or a CableTransport's Dial — and a seam is
// host code wrapping a library. CableTransport is a documented extension point,
// and the seam contract requires those errors not to render the cable URL; this
// is what makes the connector not DEPEND on that requirement being met, because
// Observer.Disconnected is a logging surface and the ticket rides in the URL
// the peer was dialed with.
//
// Recognition is by TYPE and sentinel identity, never by matching text, so no
// arm can be widened by something a peer wrote. An unrecognized cause degrades
// to errSocketFailed: the direction of failure is "less diagnostic", never
// "leaks". The typed values the connector needs to ACT on are matched before
// this is ever called — dispatch reads them directly — so nothing here changes
// a verdict.
//
// # "The connector's own" means the connector is the only possible author
//
// Two types used to pass through that fail that test. *DialError and
// *TerminalError are both EXPORTED with exported fields, so a seam can
// construct one, and both render free text — DialError its Reason plus
// Err.Error(), TerminalError its Msg plus Err.Error(). A CableConn.ReadFrame
// returning &TerminalError{Msg: cableURL} therefore reached
// Observer.Disconnected verbatim: recognition by type is only as strong as the
// type's authorship, and neither of those types is authored solely here.
//
// So neither passes through any more. The three that remain are safe by
// construction rather than by convention: the sentinels are package-level
// values whose text is fixed in this package (ErrFrameOversize is exported so
// the transport seam can RETURN it, but a var can only be referenced — unlike
// an exported struct type, it cannot be rebuilt around peer text), *CloseError
// renders an integer code and nothing else, and *invalidFrameError renders one
// of two shape constants.
//
// Nothing is lost on the live path. Dial failures do not reach this function
// at all — they are dispatched before any teardown is observed — and a
// TerminalError's reason and text reach the consumer through the iteration's
// terminal element, which is the semantic channel and keeps its SPEC-mandated
// wording (§23's filter_invalid preserves the server's message). This callback
// is a log, not that channel.
//
// # Every arm returns a value the CONNECTOR owns, never the argument
//
// Matching a sentinel is not the same as being one. errors.Is walks the chain,
// so a seam that returns fmt.Errorf("read %s: %w", cableURL, context.Canceled)
// MATCHES here while its text carries the ticket — and returning err would hand
// that wrapper to Observer.Disconnected verbatim, defeating the whole closed
// vocabulary for precisely the errors most likely to be wrapped. So each arm
// returns the canonical sentinel rather than the argument. errors.Is still
// matches for a consumer that checks, because the sentinel IS what it would
// have matched; what does not survive is the wrapper's text.
//
// The typed arms below are already safe for the same reason by a different
// mechanism: errors.As assigns the INNER typed value, so returning it drops any
// wrapper. That asymmetry — As extracts, Is only reports — is why the two
// halves of this function look different and must.
func observableSocketError(err error) error {
	switch {
	case err == nil:
		return nil
	case errors.Is(err, errStaleConnection):
		return errStaleConnection
	case errors.Is(err, errRenewWriteLapsed):
		return errRenewWriteLapsed
	case errors.Is(err, errCableConnClosed):
		return errCableConnClosed
	case errors.Is(err, ErrFrameOversize):
		// §23's invalid-frame class, size shape. The size check binds inside
		// the transport — the frame is rejected during the read, never
		// materialized — so the sentinel the seam returned IS the
		// classification, and this is what carries the invalid-frame
		// indication to Observer.Disconnected instead of degrading the one
		// transport-decided shape to errSocketFailed. Reduced to the bare
		// package value like every other sentinel arm: the seam's wrapper
		// text is where a cable URL rides.
		return ErrFrameOversize
	case errors.Is(err, context.Canceled):
		return context.Canceled
	case errors.Is(err, context.DeadlineExceeded):
		return context.DeadlineExceeded
	}
	var ce *CloseError
	if errors.As(err, &ce) && ce != nil {
		// REBUILT code-only, not passed along. CloseError.Error renders the
		// integer alone, which is what made passing the value through look
		// safe — but Reason is an exported field holding the peer's string,
		// and it survives the rendering untouched. A host that logs the
		// error's fields, formats it with %+v, or simply reads ce.Reason gets
		// the peer's text on the surface this vocabulary exists to protect.
		// Rendering is not the only way out of a struct.
		return &CloseError{Code: ce.Code}
	}
	var ife *invalidFrameError
	if errors.As(err, &ife) && ife != nil {
		// Flat by construction and renders only its shape, over a closed
		// two-value vocabulary. See invalidFrameError.
		return ife
	}
	return errSocketFailed
}

// disconnectReasonOther is what an unrecognized disconnect reason is reported
// as. Deliberately not the peer's text, and deliberately not a truncation of
// it.
const disconnectReasonOther = "other"

// observableDisconnectReason maps a raw disconnect reason onto the closed set
// the observer may see.
//
// The raw string is PEER-SUPPLIED and Observer.Disconnected is a logging
// surface, so forwarding it — even bounded — hands the peer a channel into the
// host's logs. §23 declares the ticket an "opaque bearer credential; never
// logged", and a peer that echoes the ticket-bearing URL it was dialed with
// puts it there. Truncation does not help: it bounds the length of a leak, not
// whether there is one. This is the identical trap dialFailure documents three
// review rounds of, and the same answer — a closed vocabulary — applies, for
// the same reason: to strip a credential out of arbitrary text you must MODEL
// it, and "opaque" is precisely the assumption that forbids modelling it.
//
// Nothing is lost that the observer could act on. Dispatch reads the raw reason
// itself, so the two reasons that CHANGE behavior are named exactly; everything
// else is, by construction, a reason this connector does not act on. An
// operator needing the verbatim string reads it from the server's own logs,
// where it did not have to cross a trust boundary to arrive.
func observableDisconnectReason(raw string) string {
	switch raw {
	case disconnectReasonUnauthorized, disconnectReasonProtocolFatal:
		return raw
	case "":
		return ""
	default:
		return disconnectReasonOther
	}
}

// checkpointKey is this run's durable identity — all four parts, always. The
// identity type and the store seam it names are in checkpoint.go; only the
// run-scoped derivation and the two calls through the seam are here.
func (l *loop) checkpointKey() CheckpointKey {
	return CheckpointKey{
		Origin:            l.cfg.origin,
		AccountID:         l.cfg.accountID,
		ConsumerNamespace: l.cfg.consumerNamespace,
		FilterKey:         l.cfg.filters.FilterKey(),
		Lane:              laneKeyName(l.cfg.lane),
	}
}

// laneKeyName is the checkpoint identity's lane component: empty for the
// account lane (its flat key is the four-element form), the lane's name
// otherwise.
func laneKeyName(lane Lane) string {
	if lane == AccountLane {
		return ""
	}
	return lane.String()
}

// loadCheckpoint runs the store's load exactly once, on the first iteration
// and BEFORE the first mint. Loaded seeds the in-memory position UNDER THE
// RESUME MODE (which is authoritative from then on); Missing proceeds to a
// present-class entry — no stored cursor is not an error; Failed is
// Terminal(checkpoint_load) with zero wire attempts, because collapsing it to
// Missing would silently start at the present and skip history. It runs
// whenever a store is configured, including under an explicit entry mode: the
// lineage's identity is settled before anything durable can move.
//
// Only `StartResume` is defined as "the stored position if any" (SPEC.md §23
// "Consumer Ergonomics"). `StartPresent`, `StartBeginning` and `StartAfter`
// promise `since=now`, `since=0` and `since=<id>`, and a caller pairing one
// with a store means it: seeding the position from the load would make every
// explicit mode behave as resume the moment the store had anything in it, so
// a checkpointed feed could never be deliberately replayed or reset. The load
// still HAPPENS under those modes — its failure edge and its lineage identity
// are not mode-dependent — the value is simply not what the entry is taken
// from. The store is written under the same key either way, so the run's
// first accepted page repoints the lineage.
func (l *loop) loadCheckpoint() *TerminalError {
	if l.cfg.store == nil {
		return nil
	}
	position, ok, err := l.cfg.store.Load(l.runCtx, l.checkpointKey())
	// One cancellation check, covering EVERY load result rather than only the
	// failing one. The load runs on the first iteration and before the first
	// mint, which is exactly the window a prompt Close lands in, and each
	// result misbehaves differently if it is not checked: a failure becomes
	// Terminal(checkpoint_load) — diagnosing the consumer's store for the
	// consumer's own shutdown — a found-but-empty result becomes the same
	// terminal, and a successful one lets the run walk on and fire
	// Observer.Connecting after Close returned. §23 ends a closed iterator with
	// no error element; the run's next check takes the Closed edge.
	//
	// Checked on the CONTEXT, not on the error's shape: a store is under no
	// obligation to wrap ctx.Err(), and one returning its own error type would
	// be misclassified.
	if l.runCtx.Err() != nil {
		//nolint:nilerr // Deliberate: any error here is real, but it is not a
		// STORE failure — it is this run being closed underneath a load that
		// was already in flight.
		return nil
	}
	if err != nil {
		return &TerminalError{
			Reason: ReasonCheckpointLoad,
			Msg:    "the checkpoint store failed to load the stored position",
			Err:    err,
		}
	}
	if ok && position == "" {
		// A store reporting FOUND with an empty position is a store failure,
		// not a missing checkpoint, and the seam is where that has to be
		// enforced: the built-in FileStore already classifies it this way
		// (filestore.go, "an empty position cannot be told apart from having
		// none"), but a custom store is under no obligation to, and nothing
		// downstream can tell the two apart afterwards.
		//
		// Left unenforced it is a SILENT history skip rather than a loud
		// failure. entryCursor selects on `l.position != ""`, so an empty
		// position falls through to the StartResume default — a bare present
		// entry, which is present-class — and the feed resumes at the server's
		// head having skipped everything between the stored position and now,
		// with no signal of any kind. Terminal(checkpoint_load) before any
		// wire attempt is the same edge a load error takes.
		//
		// Checked regardless of start mode, for this function's stated reason:
		// the load happens under every mode, and its failure edge is not
		// mode-dependent — only which value the entry is taken from is.
		return &TerminalError{
			Reason: ReasonCheckpointLoad,
			Msg:    "the checkpoint store reported a stored position that is empty; an empty position cannot be told apart from having none",
		}
	}
	if ok && l.cfg.start.kind == startResume {
		l.position = position
	}
	return nil
}

// saveCheckpoint write-throughs one accepted position. The connector's own
// position tracking is in-memory and authoritative for resume and repair
// within the run; the store is durability only, so a failed save is reported
// through the observer and the feed continues — subsequent saves are still
// attempted, and the live cursor is neither regressed nor blanked.
func (l *loop) saveCheckpoint(position string) {
	if l.cfg.store == nil {
		return
	}
	// A position that reached here was ACCEPTED, and its events were delivered
	// to the consumer before it was. It is written unconditionally, including
	// after Close: the store is what tells the next run where those deliveries
	// stopped, and dropping the write because the consumer closed a moment
	// earlier silently re-delivers them. Ordering a second connector against
	// this one is the consumer's to arrange, and Connector.Wait is what it
	// arranges with.
	//
	// "Unconditionally" requires DETACHING the context, and passing l.runCtx
	// here made the guarantee empty for half the stores that could implement
	// it. Close cancels runCtx synchronously, so a store that honors its
	// context — which CheckpointStore's contract permits, and says nothing
	// against — receives a cancelled one and returns ctx.Err(). The position
	// is then lost exactly as it was under the durable gate, by a different
	// route. Neither store this package ships honors ctx, which is why every
	// test passed: the defect was invisible to the only implementations it was
	// tested against.
	//
	// WithoutCancel keeps the run's context VALUES — a store carrying a trace
	// or a tenant on the context still sees them — and drops only the
	// cancellation. The trade is that a store which blocks forever now blocks
	// the run's exit, and therefore Wait, rather than being released by Close.
	// That is the lesser harm and the narrower one: a store is already
	// entitled to ignore ctx entirely (the built-in FileCheckpointStore
	// documents that it does), so a blocking store could already do this,
	// while a silently dropped position is unbounded re-delivery with nothing
	// recording that it happened.
	err := l.cfg.store.Save(context.WithoutCancel(l.runCtx), l.checkpointKey(), position)
	if err != nil {
		if l.cfg.observer.CheckpointSaveFailed != nil {
			l.cfg.observer.CheckpointSaveFailed(err)
		}
		return
	}
	if l.cfg.observer.Checkpoint != nil {
		l.cfg.observer.Checkpoint(position)
	}
}
