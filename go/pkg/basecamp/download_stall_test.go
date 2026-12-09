package basecamp

import (
	"context"
	"errors"
	"io"
	"net"
	"net/http"
	"net/http/httptest"
	"net/url"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
	"time"
)

// Hop 2's bounds (signed_stall.go, signed_transport.go). Every test here sends
// hop 2 on the transport the client builds by default; only the stall bound is
// shortened, through signedStall. The black-hole proxy test sets a proxy on
// that same transport, since ProxyFromEnvironment never proxies loopback.

const signedSecret = "SECRET-SIG"

// rawStorage is a storage service at a raw TCP listener: it accepts every
// connection and hands it to serve, counting them.
type rawStorage struct {
	ln       net.Listener
	accepted atomic.Int32
	mu       sync.Mutex
	conns    []net.Conn
}

func newRawStorage(t *testing.T, serve func(net.Conn)) *rawStorage {
	t.Helper()
	ln, err := (&net.ListenConfig{}).Listen(t.Context(), "tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	s := &rawStorage{ln: ln}
	go func() {
		for {
			conn, err := ln.Accept()
			if err != nil {
				return
			}
			s.accepted.Add(1)
			s.mu.Lock()
			s.conns = append(s.conns, conn)
			s.mu.Unlock()
			go serve(conn)
		}
	}()
	t.Cleanup(func() {
		_ = ln.Close()
		s.mu.Lock()
		defer s.mu.Unlock()
		for _, c := range s.conns {
			_ = c.Close()
		}
	})
	return s
}

func (s *rawStorage) url(scheme string) string {
	return scheme + "://" + s.ln.Addr().String() + "/bucket/file.bin?X-Amz-Signature=" + signedSecret
}

// readsAndNeverAnswers takes the request and never says a word.
func readsAndNeverAnswers(conn net.Conn) { _, _ = io.Copy(io.Discard, conn) }

// answersThen reads the request head, writes head, then runs rest.
func answersThen(head string, rest func(net.Conn)) func(net.Conn) {
	return func(conn net.Conn) {
		buf := make([]byte, 4096)
		var got strings.Builder
		for !strings.Contains(got.String(), "\r\n\r\n") {
			n, err := conn.Read(buf)
			if err != nil {
				return
			}
			got.Write(buf[:n])
		}
		if _, err := io.WriteString(conn, head); err != nil {
			return
		}
		rest(conn)
	}
}

// signedStallClient is an account client whose hop 1 answers 302 to location,
// and whose hop 2 goes on the default signed transport with the stall bound
// shortened to stall.
func signedStallClient(t *testing.T, location string, stall time.Duration) *AccountClient {
	t.Helper()
	api := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Location", location)
		w.WriteHeader(http.StatusFound)
	}))
	t.Cleanup(api.Close)
	cfg := DefaultConfig()
	cfg.BaseURL = api.URL
	c := NewClient(cfg, &StaticTokenProvider{Token: "t"}, WithMaxRetries(1))
	c.signedStall = stall
	return c.ForAccount("12345")
}

const anyDownload = "https://storage.3.basecamp.com/999/blobs/abc/download/file.bin"

// assertSignedStall checks err is hop 2's timeout in phase: a retryable
// network error whose cause is a net.Error timeout, not a cancellation or a
// deadline the caller set, naming the phase and none of the signed URL.
func assertSignedStall(t *testing.T, err error, phase signedPhase) {
	t.Helper()
	var e *Error
	if !errors.As(err, &e) {
		t.Fatalf("got %T %v, want *Error", err, err)
	}
	if e.Code != CodeNetwork || !e.Retryable {
		t.Errorf("code %s, retryable %v; want a retryable network error (%v)", e.Code, e.Retryable, err)
	}
	var netErr net.Error
	if !errors.As(err, &netErr) || !netErr.Timeout() {
		t.Errorf("not a net.Error timeout: %#v", err)
	}
	if errors.Is(err, context.Canceled) || errors.Is(err, context.DeadlineExceeded) {
		t.Errorf("reads as a cancellation or deadline: %v", err)
	}
	if !strings.Contains(err.Error(), "while "+phase.String()) {
		t.Errorf("error doesn't name the phase %q: %v", phase, err)
	}
	if strings.Contains(err.Error(), signedSecret) || strings.Contains(err.Error(), "127.0.0.1") {
		t.Errorf("error renders the URL: %v", err)
	}
}

func TestSignedTransportBoundsTheConnection(t *testing.T) {
	tr, ok := newSignedTransport().(*http.Transport)
	if !ok {
		t.Fatalf("signed transport is %T", newSignedTransport())
	}
	if tr.TLSHandshakeTimeout != signedTLSHandshakeTimeout || tr.DialContext == nil {
		t.Errorf("TLS handshake %s, dialer set %v", tr.TLSHandshakeTimeout, tr.DialContext != nil)
	}
	// The watchdog bounds the answer; a transport timer would race it and
	// name no phase.
	if tr.ResponseHeaderTimeout != 0 {
		t.Errorf("ResponseHeaderTimeout = %s", tr.ResponseHeaderTimeout)
	}
	if signedStallTimeout != 2*time.Minute || signedConnectTimeout != 30*time.Second || signedTLSHandshakeTimeout != 10*time.Second {
		t.Errorf("bounds %s/%s/%s", signedStallTimeout, signedConnectTimeout, signedTLSHandshakeTimeout)
	}
	if (&Client{}).signedStallLimit() != signedStallTimeout {
		t.Error("an unset override doesn't fall back to signedStallTimeout")
	}
}

func TestSignedHop_StorageThatNeverAnswersStalls(t *testing.T) {
	storage := newRawStorage(t, readsAndNeverAnswers)
	ac := signedStallClient(t, storage.url("http"), 200*time.Millisecond)

	start := time.Now()
	_, err := ac.DownloadURL(context.Background(), anyDownload)
	if elapsed := time.Since(start); elapsed > 5*time.Second {
		t.Errorf("took %s", elapsed)
	}
	assertSignedStall(t, err, signedAwaiting)
	if n := storage.accepted.Load(); n != 1 {
		t.Errorf("storage saw %d connections; hop 2 is never retried", n)
	}
}

func TestSignedHop_TLSHandshakeThatNeverCompletesStalls(t *testing.T) {
	// An https Location to a listener that takes the ClientHello and says
	// nothing: the hop never gets past connecting.
	storage := newRawStorage(t, readsAndNeverAnswers)
	ac := signedStallClient(t, storage.url("https"), 200*time.Millisecond)

	_, err := ac.DownloadURL(context.Background(), anyDownload)
	assertSignedStall(t, err, signedConnecting)
}

func TestSignedHop_BlackHoleProxyStalls(t *testing.T) {
	// A proxy that accepts the CONNECT and never answers it. The target is a
	// name nothing resolves, so the hop can only get anywhere through the proxy.
	proxy := newRawStorage(t, readsAndNeverAnswers)
	ac := signedStallClient(t, "https://storage.invalid/bucket/file.bin?X-Amz-Signature="+signedSecret, 200*time.Millisecond)
	proxyURL, _ := url.Parse("http://" + proxy.ln.Addr().String())
	tr := newSignedTransport().(*http.Transport)
	tr.Proxy = http.ProxyURL(proxyURL)
	ac.parent.signedTransport = tr

	_, err := ac.DownloadURL(context.Background(), anyDownload)
	assertSignedStall(t, err, signedConnecting)
	if proxy.accepted.Load() == 0 {
		t.Fatal("the proxy was never dialled")
	}
}

func TestSignedHop_StalledBodyFailsTheRead(t *testing.T) {
	storage := newRawStorage(t, answersThen(
		"HTTP/1.1 200 OK\r\nContent-Length: 100\r\n\r\nfirst",
		readsAndNeverAnswers))
	ac := signedStallClient(t, storage.url("http"), 200*time.Millisecond)

	result, err := ac.DownloadURL(context.Background(), anyDownload)
	if err != nil {
		t.Fatal(err)
	}
	defer result.Body.Close()
	got, err := io.ReadAll(result.Body)
	if string(got) != "first" {
		t.Errorf("read %q before the stall", got)
	}
	assertSignedStall(t, err, signedReceiving)
}

func TestSignedHop_SlowButProgressingDownloadSucceeds(t *testing.T) {
	// Twelve chunks 100ms apart: 1.2s in all, three times the stall bound,
	// with every gap a quarter of it. A whole-transfer timeout would fail this.
	const chunks = 12
	storage := newRawStorage(t, answersThen(
		"HTTP/1.1 200 OK\r\nContent-Length: 12\r\n\r\n",
		func(conn net.Conn) {
			for range chunks {
				time.Sleep(100 * time.Millisecond)
				if _, err := io.WriteString(conn, "x"); err != nil {
					return
				}
			}
		}))
	ac := signedStallClient(t, storage.url("http"), 400*time.Millisecond)

	start := time.Now()
	result, err := ac.DownloadURL(context.Background(), anyDownload)
	if err != nil {
		t.Fatal(err)
	}
	defer result.Body.Close()
	got, err := io.ReadAll(result.Body)
	if err != nil {
		t.Fatalf("progressing download failed after %s: %v", time.Since(start), err)
	}
	if string(got) != strings.Repeat("x", chunks) {
		t.Errorf("body %q", got)
	}
	if elapsed := time.Since(start); elapsed < time.Second {
		t.Errorf("took only %s; the test didn't outlast the bound", elapsed)
	}
}

func TestSignedHop_TimeTheCallerIsntReadingDoesntCount(t *testing.T) {
	// More than the socket buffers hold, so most of the file is still on the
	// storage side while the caller isn't reading: a watchdog that counted
	// that time would end the connection under it.
	const size = 16 << 20
	storage := newRawStorage(t, answersThen(
		"HTTP/1.1 200 OK\r\nContent-Length: 16777216\r\n\r\n",
		func(conn net.Conn) { _, _ = io.Copy(conn, io.LimitReader(zeroReader{}, size)) }))
	ac := signedStallClient(t, storage.url("http"), 100*time.Millisecond)

	result, err := ac.DownloadURL(context.Background(), anyDownload)
	if err != nil {
		t.Fatal(err)
	}
	defer result.Body.Close()
	time.Sleep(500 * time.Millisecond) // the caller is busy elsewhere
	buf := make([]byte, 64<<10)
	var total int
	for {
		n, err := result.Body.Read(buf)
		total += n
		if err == io.EOF {
			break
		}
		if err != nil {
			t.Fatalf("read %d bytes, then %v", total, err)
		}
		if total < 1<<20 {
			time.Sleep(time.Millisecond) // and slow between reads at first
		}
	}
	if total != size {
		t.Errorf("read %d bytes", total)
	}
}

type zeroReader struct{}

func (zeroReader) Read(p []byte) (int, error) {
	clear(p)
	return len(p), nil
}

// cancelOnceReached runs cancel once storage has taken a connection, so the
// cancellation lands on hop 2 and never on hop 1.
func cancelOnceReached(t *testing.T, storage *rawStorage, cancel func()) {
	t.Helper()
	go func() {
		deadline := time.Now().Add(5 * time.Second)
		for storage.accepted.Load() == 0 && time.Now().Before(deadline) {
			time.Sleep(5 * time.Millisecond)
		}
		time.Sleep(50 * time.Millisecond)
		cancel()
	}()
}

func TestSignedHop_CallerCancelCauseProjectsToItsSentinel(t *testing.T) {
	storage := newRawStorage(t, readsAndNeverAnswers)
	ac := signedStallClient(t, storage.url("http"), time.Hour)

	ctx, cancel := context.WithCancelCause(context.Background())
	cancelOnceReached(t, storage, func() { cancel(errors.New("the caller's own reason")) })
	_, err := ac.DownloadURL(ctx, anyDownload)
	if err != context.Canceled {
		t.Fatalf("got %v, want context.Canceled itself", err)
	}
}

func TestSignedHop_CallerCancellationIsNotAStall(t *testing.T) {
	storage := newRawStorage(t, readsAndNeverAnswers)
	ac := signedStallClient(t, storage.url("http"), time.Hour)

	ctx, cancel := context.WithTimeout(context.Background(), time.Second)
	defer cancel()
	_, err := ac.DownloadURL(ctx, anyDownload)
	if !errors.Is(err, context.DeadlineExceeded) {
		t.Fatalf("got %v, want the caller's deadline", err)
	}
	if storage.accepted.Load() == 0 {
		t.Fatal("the deadline ended hop 1; hop 2 never reached storage")
	}
	var te *signedTimeoutError
	if errors.As(err, &te) {
		t.Errorf("the caller's deadline reads as a stall: %v", err)
	}
}

// A sibling download's stall, carried in as the cause of the caller's
// cancellation (errgroup.WithContext cancels the group with the first error),
// is the caller's cancellation here, not this download's stall.
func siblingStall() error {
	return signedTimeout(&signedTimeoutError{phase: signedReceiving, after: time.Minute})
}

func TestSignedHop_SiblingStallWhileAwaitingIsTheCallersCancellation(t *testing.T) {
	storage := newRawStorage(t, readsAndNeverAnswers)
	ac := signedStallClient(t, storage.url("http"), time.Hour)

	ctx, cancel := context.WithCancelCause(context.Background())
	cancelOnceReached(t, storage, func() { cancel(siblingStall()) })
	_, err := ac.DownloadURL(ctx, anyDownload)
	if err != context.Canceled {
		t.Fatalf("got %v, want context.Canceled itself", err)
	}
}

func TestSignedHop_CallerCancelCauseWhileReadingProjectsToItsSentinel(t *testing.T) {
	for name, cause := range map[string]error{
		"a sibling's stall":       siblingStall(),
		"the caller's own reason": errors.New("the caller's own reason"),
	} {
		t.Run(name, func(t *testing.T) {
			storage := newRawStorage(t, answersThen(
				"HTTP/1.1 200 OK\r\nContent-Length: 100\r\n\r\nfirst",
				readsAndNeverAnswers))
			ac := signedStallClient(t, storage.url("http"), time.Hour)

			ctx, cancel := context.WithCancelCause(context.Background())
			result, err := ac.DownloadURL(ctx, anyDownload)
			if err != nil {
				t.Fatal(err)
			}
			defer result.Body.Close()
			time.AfterFunc(100*time.Millisecond, func() { cancel(cause) })
			_, err = io.ReadAll(result.Body)
			if err != context.Canceled {
				t.Fatalf("got %v, want context.Canceled itself", err)
			}
		})
	}
}

func TestSignedTransportKeepsTheProcessLegacyDial(t *testing.T) {
	process := http.DefaultTransport.(*http.Transport).Clone()
	process.DialContext = nil
	var routed bool
	process.Dial = func(network, addr string) (net.Conn, error) { //nolint:staticcheck // the legacy hook under test
		routed = true
		return nil, errors.New("the process's dialer")
	}
	saved := http.DefaultTransport
	http.DefaultTransport = process
	t.Cleanup(func() { http.DefaultTransport = saved })

	tr := newSignedTransport().(*http.Transport)
	if tr.DialContext != nil {
		t.Fatal("hop 2 installed a DialContext over the process's Dial")
	}
	_, err := tr.Dial("tcp", "storage.invalid:443") //nolint:staticcheck // the legacy hook under test
	if !routed || err == nil {
		t.Fatalf("hop 2 bypassed the process's Dial: routed=%v err=%v", routed, err)
	}
}

func TestSignedTransportKeepsTheProcessDialerUnderTheConnectBound(t *testing.T) {
	ln, err := (&net.ListenConfig{}).Listen(t.Context(), "tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	defer ln.Close()

	var routed bool
	var deadline time.Time
	process := http.DefaultTransport.(*http.Transport).Clone()
	process.DialContext = func(ctx context.Context, network, addr string) (net.Conn, error) {
		routed = true
		deadline, _ = ctx.Deadline()
		var d net.Dialer
		return d.DialContext(ctx, network, ln.Addr().String())
	}
	saved := http.DefaultTransport
	http.DefaultTransport = process
	t.Cleanup(func() { http.DefaultTransport = saved })

	tr := newSignedTransport().(*http.Transport)
	conn, err := tr.DialContext(context.Background(), "tcp", "storage.invalid:443")
	if err != nil {
		t.Fatal(err)
	}
	conn.Close()
	if !routed {
		t.Fatal("hop 2 bypassed the process's dialer")
	}
	if left := time.Until(deadline); left <= 0 || left > signedConnectTimeout {
		t.Errorf("dial deadline %s away, want within %s", left, signedConnectTimeout)
	}
}
