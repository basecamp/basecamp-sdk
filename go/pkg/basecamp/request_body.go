package basecamp

import (
	"bytes"
	"errors"
	"io"
	"net/http"
	"os"
	"sync"
)

// RequestBody is a request body the caller builds from bytes, a file or a
// stream factory, so a large upload is never held in memory and its progress
// reaches the caller (SPEC §13 "Request Executor", "Bodies"). JSON bodies
// reach an executor as bytes; the raw octet-stream uploads
// (AttachmentsService.CreateFromBody, CampfiresService.CreateUploadFromBody)
// take one the caller builds.
//
// Exactly one source is set: Bytes, Path or Open. Build one with BytesBody,
// FileBody or StreamBody.
type RequestBody struct {
	// ContentType is the body's media type.
	ContentType string
	// Length is the body's size in bytes when known. Zero or negative means
	// unknown, and the body is then sent chunked; a Bytes source is always
	// its own length.
	Length int64
	// Bytes is an in-memory source.
	Bytes []byte
	// Path is a file source, opened afresh for each send.
	Path string
	// Open is a stream source. It may be called again for a resend (a retry
	// attempt, a token-refresh replay, or a 307/308 an app executor follows;
	// the SDK's own stack never follows a write's redirect), and must then
	// yield the same bytes from the start.
	Open func() (io.ReadCloser, error)
	// OnProgress, when set, is told how many bytes have been read for the
	// send in progress, and the total when known (-1 otherwise). A resend
	// starts again from zero. Whoever sends the body reports it: the default
	// stack, and an app executor that reads the body through Reader.
	OnProgress func(sent, total int64)

	// sized is set by FileBody: Length is the file's measured size then, so
	// a Length of zero means an empty file, not an unknown one.
	sized bool
}

// BytesBody returns a RequestBody over b.
func BytesBody(contentType string, b []byte) *RequestBody {
	if b == nil {
		b = []byte{} // nil is zero bytes, still a Bytes source
	}
	return &RequestBody{ContentType: contentType, Bytes: b, Length: int64(len(b))}
}

// FileBody returns a RequestBody that streams the file at path, opened afresh
// for each send. Its length is the file's size when FileBody runs.
func FileBody(contentType, path string) (*RequestBody, error) {
	info, err := os.Stat(path)
	if err != nil {
		return nil, err
	}
	if info.IsDir() {
		return nil, ErrUsage("request body path is a directory")
	}
	return &RequestBody{ContentType: contentType, Path: path, Length: info.Size(), sized: true}, nil
}

// StreamBody returns a RequestBody whose bytes come from open, called once per
// send. length is the size in bytes, or zero or negative when unknown.
func StreamBody(contentType string, length int64, open func() (io.ReadCloser, error)) *RequestBody {
	return &RequestBody{ContentType: contentType, Length: length, Open: open}
}

// ContentLength returns the body's length in bytes, or -1 when unknown.
func (b *RequestBody) ContentLength() int64 {
	switch {
	case b == nil:
		return 0
	case b.Bytes != nil:
		return int64(len(b.Bytes))
	case b.Length > 0:
		return b.Length
	}
	return -1
}

// Reader opens the body from its start for one send. When OnProgress is set,
// reading the returned stream reports progress. The caller closes it.
func (b *RequestBody) Reader() (io.ReadCloser, error) {
	var rc io.ReadCloser
	switch {
	case b == nil:
		return http.NoBody, nil
	case b.Bytes != nil:
		rc = io.NopCloser(bytes.NewReader(b.Bytes))
	case b.Path != "":
		f, err := os.Open(b.Path)
		if err != nil {
			return nil, err
		}
		rc = f
	case b.Open != nil:
		s, err := b.Open()
		if err != nil {
			return nil, err
		}
		if s == nil {
			return nil, errors.New("basecamp: request body Open returned no stream")
		}
		rc = s
	default:
		return nil, ErrUsage("request body has no source: set Bytes, Path or Open")
	}
	if b.OnProgress != nil {
		rc = &progressReader{rc: rc, total: b.ContentLength(), report: b.OnProgress}
	}
	return rc, nil
}

// validate checks a raw body for the octet-stream creates: exactly one
// source, and not an empty byte slice.
func (b *RequestBody) validate() error {
	if err := b.validateSource(); err != nil {
		return err
	}
	if b.Bytes != nil && len(b.Bytes) == 0 {
		return ErrUsage("file data is required")
	}
	return nil
}

// validateSource checks that a body has exactly one source. A direct upload
// accepts zero bytes, so its paths check only this.
func (b *RequestBody) validateSource() error {
	if b == nil {
		return ErrUsage("request body is required")
	}
	sources := 0
	if b.Bytes != nil {
		sources++
	}
	if b.Path != "" {
		sources++
	}
	if b.Open != nil {
		sources++
	}
	if sources != 1 {
		return ErrUsage("request body needs exactly one source: Bytes, Path or Open")
	}
	return nil
}

// progressReader counts the bytes read through it and reports each read.
type progressReader struct {
	rc     io.ReadCloser
	sent   int64
	total  int64
	report func(sent, total int64)
}

func (p *progressReader) Read(buf []byte) (int, error) {
	n, err := p.rc.Read(buf)
	if n > 0 {
		p.sent += int64(n)
		p.report(p.sent, p.total)
	}
	return n, err
}

func (p *progressReader) Close() error { return p.rc.Close() }

// requestBodyReader carries a RequestBody through a generated operation's
// io.Reader parameter. It is an io.ReadCloser, so net/http keeps it as the
// request's Body unwrapped and the client finds the RequestBody behind it:
// the default stack sets ContentLength and a GetBody that reopens the source,
// and an app executor receives the RequestBody itself, unopened. It opens the
// source on first read.
type requestBodyReader struct {
	body *RequestBody

	mu     sync.Mutex
	rc     io.ReadCloser
	err    error
	closed bool
}

func newRequestBodyReader(b *RequestBody) *requestBodyReader {
	return &requestBodyReader{body: b}
}

func (r *requestBodyReader) Read(p []byte) (int, error) {
	r.mu.Lock()
	if r.rc == nil && r.err == nil {
		if r.closed {
			r.err = errors.New("basecamp: request body read after close")
		} else {
			r.rc, r.err = r.body.Reader()
		}
	}
	rc, err := r.rc, r.err
	r.mu.Unlock()
	if err != nil {
		return 0, err
	}
	return rc.Read(p)
}

func (r *requestBodyReader) Close() error {
	r.mu.Lock()
	defer r.mu.Unlock()
	r.closed = true
	if r.rc != nil {
		rc := r.rc
		r.rc = nil
		return rc.Close()
	}
	return nil
}

// requestBodyOf returns the RequestBody behind a request body the client
// built from one, or nil.
func requestBodyOf(body io.ReadCloser) *RequestBody {
	if r, ok := body.(*requestBodyReader); ok {
		return r.body
	}
	return nil
}

// knownEmpty reports whether a body is known to hold zero bytes: empty Bytes,
// or a FileBody whose file measured empty, the size it is declared at as any
// FileBody is. A stream's Length of 0, or a hand-built Path body's, means
// unknown, not empty. No filesystem call here: FileBody already measured it.
func knownEmpty(rb *RequestBody) bool {
	switch {
	case rb.Bytes != nil:
		return len(rb.Bytes) == 0
	case rb.Path != "":
		return rb.sized && rb.Length == 0
	}
	return false
}

// reopenLazily is a GetBody that defers reopening the source until net/http
// reads the body. net/http calls GetBody to build a 307 or 308 hop before
// CheckRedirect sees it, and the SDK refuses every redirect of a write (SPEC
// §13 "Redirect Handling"): an eager reopen would open a file or a caller's
// stream for a hop never sent, and a source that cannot be reopened would
// replace the 3xx, with its status and request id, by its open error. A resend
// net/http makes itself (a request it never wrote on a reused connection)
// reads the body, so it opens the source then.
func reopenLazily(open func() (io.ReadCloser, error)) func() (io.ReadCloser, error) {
	return func() (io.ReadCloser, error) { return &lazyBody{open: open}, nil }
}

type lazyBody struct {
	open func() (io.ReadCloser, error)

	mu     sync.Mutex
	rc     io.ReadCloser
	err    error
	closed bool
}

func (l *lazyBody) reader() (io.ReadCloser, error) {
	l.mu.Lock()
	defer l.mu.Unlock()
	if l.closed {
		return nil, errors.New("basecamp: request body read after close")
	}
	if l.rc == nil && l.err == nil {
		l.rc, l.err = l.open()
		if l.err == nil && l.rc == nil {
			l.err = errors.New("basecamp: request body reopen returned no stream")
		}
	}
	return l.rc, l.err
}

func (l *lazyBody) Read(p []byte) (int, error) {
	rc, err := l.reader()
	if err != nil {
		return 0, err
	}
	return rc.Read(p)
}

func (l *lazyBody) Close() error {
	l.mu.Lock()
	defer l.mu.Unlock()
	l.closed = true
	if l.rc != nil {
		return l.rc.Close()
	}
	return nil
}
