package basecamp

import (
	"context"
	"encoding/json"
	"errors"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"testing"
)

const directUploadSGID = "BAh7CEkiCGdpZAY6BkVUSSIrZ2lkOi8vYmMzL0F0dGFjaG1lbnQvMTA0NjYyODUxMw--f4fec6f98ff48e45ceb144416a3a68234452a864"

type recordedUploadRequest struct {
	Method string
	Path   string
	Header http.Header
	Body   []byte
	// ContentLength and TransferEncoding are as net/http parsed them; the
	// server takes both out of Header.
	ContentLength    int64
	TransferEncoding []string
}

// directUploadServer answers the create with createStatus (a direct upload
// naming directUploadURL on 200) and the PUT with putStatus, recording every
// request.
type directUploadServer struct {
	*httptest.Server
	mu       sync.Mutex
	requests []recordedUploadRequest
}

func newDirectUploadServer(t *testing.T, createStatus, putStatus int, directUploadURL string) *directUploadServer {
	t.Helper()
	s := &directUploadServer{}
	s.Server = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		body, _ := io.ReadAll(r.Body)
		s.mu.Lock()
		s.requests = append(s.requests, recordedUploadRequest{Method: r.Method, Path: r.URL.Path, Header: r.Header.Clone(), Body: body, ContentLength: r.ContentLength, TransferEncoding: r.TransferEncoding})
		s.mu.Unlock()

		switch {
		case r.Method == http.MethodPost && r.URL.Path == "/999/attachments/direct_uploads.json":
			w.Header().Set("Content-Type", "application/json")
			w.WriteHeader(createStatus)
			if createStatus != http.StatusOK {
				_, _ = w.Write([]byte("{}"))
				return
			}
			url := directUploadURL
			if url == "" {
				url = s.URL + "/999/attachments/direct_uploads/" + directUploadSGID
			}
			_, _ = w.Write([]byte(`{
				"id": 1046628513,
				"attachable_sgid": "` + directUploadSGID + `",
				"filename": "logo.png",
				"content_type": "image/png",
				"byte_size": 12,
				"previewable": true,
				"preview_status_url": "https://3.basecampapi.com/999/attachments/` + directUploadSGID + `.json",
				"direct_upload": {"url": "` + url + `", "headers": {"Content-type": "image/png"}}
			}`))
		case r.Method == http.MethodPut && r.URL.Path == "/999/attachments/direct_uploads/"+directUploadSGID:
			w.WriteHeader(putStatus)
		default:
			w.WriteHeader(http.StatusTeapot)
		}
	}))
	t.Cleanup(s.Close)
	return s
}

func (s *directUploadServer) recorded() []recordedUploadRequest {
	s.mu.Lock()
	defer s.mu.Unlock()
	return append([]recordedUploadRequest(nil), s.requests...)
}

func (s *directUploadServer) attachments() *AttachmentsService {
	cfg := DefaultConfig()
	cfg.BaseURL = s.URL
	return NewClient(cfg, &StaticTokenProvider{Token: "test-token"}).ForAccount("999").Attachments()
}

func TestAttachmentsService_Upload_CreatesThenPutsBySGID(t *testing.T) {
	server := newDirectUploadServer(t, http.StatusOK, http.StatusNoContent, "")
	ctx := WithRequestOptions(context.Background(), RequestOptions{Header: http.Header{"X-Request-Tag": {"upload-1"}}})

	uploaded, err := server.attachments().Upload(ctx, BytesBody("", []byte("hello upload")), &UploadOptions{
		Filename:    "logo.png",
		ContentType: "image/png",
	})
	if err != nil {
		t.Fatalf("Upload: %v", err)
	}

	reqs := server.recorded()
	if len(reqs) != 2 {
		t.Fatalf("expected 2 requests, got %d", len(reqs))
	}
	create, put := reqs[0], reqs[1]
	if create.Method != http.MethodPost || create.Path != "/999/attachments/direct_uploads.json" {
		t.Errorf("create: got %s %s", create.Method, create.Path)
	}
	blob := decodeJSONBytes(t, create.Body)["blob"].(map[string]any)
	if blob["filename"] != "logo.png" || blob["content_type"] != "image/png" || blob["byte_size"] != float64(12) {
		t.Errorf("create blob: got %v", blob)
	}
	if put.Method != http.MethodPut || put.Path != "/999/attachments/direct_uploads/"+directUploadSGID {
		t.Errorf("put: got %s %s", put.Method, put.Path)
	}
	if string(put.Body) != "hello upload" {
		t.Errorf("put body: got %q", put.Body)
	}
	if got := put.Header.Get("Content-Type"); got != "image/png" {
		t.Errorf("put Content-Type: got %q", got)
	}
	for i, r := range reqs {
		if got := r.Header.Get("X-Request-Tag"); got != "upload-1" {
			t.Errorf("request %d: request option header X-Request-Tag = %q, want upload-1", i, got)
		}
	}

	if uploaded.AttachableSGID != directUploadSGID {
		t.Errorf("AttachableSGID: got %q", uploaded.AttachableSGID)
	}
	if uploaded.Filename != "logo.png" || uploaded.ContentType != "image/png" || uploaded.ByteSize != 12 {
		t.Errorf("result: got %+v", uploaded)
	}
	if uploaded.Previewable == nil || !*uploaded.Previewable {
		t.Errorf("Previewable: got %v", uploaded.Previewable)
	}
	if !strings.HasSuffix(uploaded.PreviewStatusURL, directUploadSGID+".json") {
		t.Errorf("PreviewStatusURL: got %q", uploaded.PreviewStatusURL)
	}
}

func TestAttachmentsService_Upload_IgnoresDirectUploadURL(t *testing.T) {
	foreign := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		t.Errorf("the PUT followed direct_upload.url: %s %s (Authorization %q)", r.Method, r.URL.Path, r.Header.Get("Authorization"))
		w.WriteHeader(http.StatusNoContent)
	}))
	defer foreign.Close()
	server := newDirectUploadServer(t, http.StatusOK, http.StatusNoContent, foreign.URL+"/elsewhere/"+directUploadSGID)

	if _, err := server.attachments().Upload(context.Background(), BytesBody("image/png", []byte("hello upload")), &UploadOptions{Filename: "logo.png"}); err != nil {
		t.Fatalf("Upload: %v", err)
	}
	reqs := server.recorded()
	if len(reqs) != 2 || reqs[1].Path != "/999/attachments/direct_uploads/"+directUploadSGID {
		t.Fatalf("expected the PUT on the configured origin at the sgid route, got %+v", reqs)
	}
	if reqs[1].Header.Get("Authorization") != "Bearer test-token" {
		t.Errorf("PUT Authorization: got %q", reqs[1].Header.Get("Authorization"))
	}
}

func TestAttachmentsService_Upload_ErrorHints(t *testing.T) {
	tests := []struct {
		name         string
		createStatus int
		putStatus    int
		wantRequests int
		wantCode     string
		wantHint     string
	}{
		{"507 on create", http.StatusInsufficientStorage, http.StatusNoContent, 1, CodeLimitExceeded, uploadStorageLimitHint},
		{"404 on PUT", http.StatusOK, http.StatusNotFound, 2, CodeNotFound, uploadNotFoundHint},
		{"403 on PUT", http.StatusOK, http.StatusForbidden, 2, CodeForbidden, uploadForbiddenHint},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			server := newDirectUploadServer(t, tt.createStatus, tt.putStatus, "")
			_, err := server.attachments().Upload(context.Background(), BytesBody("image/png", []byte("hello upload")), &UploadOptions{Filename: "logo.png"})
			var apiErr *Error
			if !errors.As(err, &apiErr) {
				t.Fatalf("expected *Error, got %v", err)
			}
			if apiErr.Code != tt.wantCode {
				t.Errorf("Code: got %q, want %q", apiErr.Code, tt.wantCode)
			}
			if apiErr.Hint != tt.wantHint {
				t.Errorf("Hint: got %q, want %q", apiErr.Hint, tt.wantHint)
			}
			if got := len(server.recorded()); got != tt.wantRequests {
				t.Errorf("requests: got %d, want %d", got, tt.wantRequests)
			}
		})
	}
}

func TestAttachmentsService_Upload_KeepsServerHint(t *testing.T) {
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusInsufficientStorage)
		_, _ = w.Write([]byte(`{"error": "full", "error_description": "Server hint"}`))
	}))
	defer server.Close()
	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	attachments := NewClient(cfg, &StaticTokenProvider{Token: "t"}).ForAccount("999").Attachments()

	_, err := attachments.Upload(context.Background(), BytesBody("image/png", []byte("x")), &UploadOptions{Filename: "a.png"})
	var apiErr *Error
	if !errors.As(err, &apiErr) || apiErr.Hint != "Server hint" {
		t.Fatalf("expected the server's hint kept, got %v", err)
	}
}

func TestAttachmentsService_Upload_StreamWithoutSizeRefused(t *testing.T) {
	server := newDirectUploadServer(t, http.StatusOK, http.StatusNoContent, "")
	stream := StreamBody("image/png", 0, func() (io.ReadCloser, error) {
		return io.NopCloser(strings.NewReader("hello upload")), nil
	})
	_, err := server.attachments().Upload(context.Background(), stream, &UploadOptions{Filename: "logo.png"})
	var apiErr *Error
	if !errors.As(err, &apiErr) || apiErr.Code != CodeUsage {
		t.Fatalf("expected a usage error, got %v", err)
	}
	if got := len(server.recorded()); got != 0 {
		t.Errorf("expected no request, got %d", got)
	}
}

func TestAttachmentsService_Upload_BytesWithoutFilenameRefused(t *testing.T) {
	server := newDirectUploadServer(t, http.StatusOK, http.StatusNoContent, "")
	_, err := server.attachments().Upload(context.Background(), BytesBody("image/png", []byte("x")), nil)
	var apiErr *Error
	if !errors.As(err, &apiErr) || apiErr.Code != CodeUsage {
		t.Fatalf("expected a usage error, got %v", err)
	}
	if got := len(server.recorded()); got != 0 {
		t.Errorf("expected no request, got %d", got)
	}
}

func TestAttachmentsService_Upload_StreamWithSize(t *testing.T) {
	server := newDirectUploadServer(t, http.StatusOK, http.StatusNoContent, "")
	stream := StreamBody("", 12, func() (io.ReadCloser, error) {
		return io.NopCloser(strings.NewReader("hello upload")), nil
	})
	if _, err := server.attachments().Upload(context.Background(), stream, &UploadOptions{Filename: "notes.unknownext"}); err != nil {
		t.Fatalf("Upload: %v", err)
	}
	reqs := server.recorded()
	blob := decodeJSONBytes(t, reqs[0].Body)["blob"].(map[string]any)
	if blob["byte_size"] != float64(12) || blob["content_type"] != "application/octet-stream" {
		t.Errorf("create blob: got %v", blob)
	}
	if string(reqs[1].Body) != "hello upload" {
		t.Errorf("put body: got %q", reqs[1].Body)
	}
}

func TestAttachmentsService_Upload_FilePathDefaults(t *testing.T) {
	server := newDirectUploadServer(t, http.StatusOK, http.StatusNoContent, "")
	path := filepath.Join(t.TempDir(), "report.pdf")
	if err := os.WriteFile(path, []byte("%PDF-1.7 body"), 0o600); err != nil {
		t.Fatal(err)
	}

	var calls [][2]int64
	_, err := server.attachments().Upload(context.Background(), &RequestBody{Path: path}, &UploadOptions{
		OnProgress: func(sent, total int64) { calls = append(calls, [2]int64{sent, total}) },
	})
	if err != nil {
		t.Fatalf("Upload: %v", err)
	}
	reqs := server.recorded()
	blob := decodeJSONBytes(t, reqs[0].Body)["blob"].(map[string]any)
	if blob["filename"] != "report.pdf" || blob["byte_size"] != float64(13) || blob["content_type"] != "application/pdf" {
		t.Errorf("create blob: got %v", blob)
	}
	if got := reqs[1].Header.Get("Content-Type"); got != "application/pdf" {
		t.Errorf("put Content-Type: got %q", got)
	}
	if string(reqs[1].Body) != "%PDF-1.7 body" {
		t.Errorf("put body: got %q", reqs[1].Body)
	}
	if len(calls) == 0 || calls[len(calls)-1] != [2]int64{13, 13} {
		t.Errorf("progress: expected to end at (13, 13), got %v", calls)
	}
}

func TestAttachmentsService_UploadDirectUpload_OneRequest(t *testing.T) {
	server := newDirectUploadServer(t, http.StatusOK, http.StatusNoContent, "")
	if err := server.attachments().UploadDirectUpload(context.Background(), directUploadSGID, "image/png", []byte("hello upload")); err != nil {
		t.Fatalf("UploadDirectUpload: %v", err)
	}
	reqs := server.recorded()
	if len(reqs) != 1 || reqs[0].Method != http.MethodPut {
		t.Fatalf("expected exactly one PUT, got %+v", reqs)
	}
}

func TestAttachmentsService_CreateDirectUpload_DecodesTarget(t *testing.T) {
	server := newDirectUploadServer(t, http.StatusOK, http.StatusNoContent, "https://uploads.example.net/x")
	created, err := server.attachments().CreateDirectUpload(context.Background(), &DirectUploadBlob{Filename: "logo.png", ByteSize: 12, ContentType: "image/png"})
	if err != nil {
		t.Fatalf("CreateDirectUpload: %v", err)
	}
	if len(server.recorded()) != 1 {
		t.Fatalf("expected one request")
	}
	if created.ID != 1046628513 || created.AttachableSGID != directUploadSGID {
		t.Errorf("got %+v", created)
	}
	if created.DirectUpload.URL != "https://uploads.example.net/x" || created.DirectUpload.Headers["Content-type"] != "image/png" {
		t.Errorf("target: got %+v", created.DirectUpload)
	}
}

func TestUploadedAttachment_RichTextTag(t *testing.T) {
	a := &UploadedAttachment{AttachableSGID: "abc--123"}
	if got, want := a.RichTextTag(""), `<bc-attachment sgid="abc--123"></bc-attachment>`; got != want {
		t.Errorf("without caption: got %q, want %q", got, want)
	}
	got := a.RichTextTag(`Tom & Jerry's <"best"> day`)
	want := `<bc-attachment sgid="abc--123" caption="Tom &amp; Jerry&#39;s &lt;&quot;best&quot;&gt; day"></bc-attachment>`
	if got != want {
		t.Errorf("with caption: got %q, want %q", got, want)
	}
	odd := &UploadedAttachment{AttachableSGID: `a"b`}
	if got := odd.RichTextTag(""); got != `<bc-attachment sgid="a&quot;b"></bc-attachment>` {
		t.Errorf("sgid escaping: got %q", got)
	}
}

func decodeJSONBytes(t *testing.T, data []byte) map[string]any {
	t.Helper()
	var m map[string]any
	if err := json.Unmarshal(data, &m); err != nil {
		t.Fatalf("decode %q: %v", data, err)
	}
	return m
}

// A create answer without an attachable_sgid is the server's fault: an
// api_error before any PUT, and the PUT's operation never starts.
func TestAttachmentsService_Upload_CreateWithoutSGIDIsAPIError(t *testing.T) {
	for name, answer := range map[string]string{"absent": "{}", "empty": `{"attachable_sgid":""}`} {
		t.Run(name, func(t *testing.T) {
			var mu sync.Mutex
			var reqs []string
			server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				mu.Lock()
				reqs = append(reqs, r.Method+" "+r.URL.Path)
				mu.Unlock()
				w.Header().Set("Content-Type", "application/json")
				_, _ = w.Write([]byte(answer))
			}))
			t.Cleanup(server.Close)
			hooks := &opRecordingHooks{}
			cfg := DefaultConfig()
			cfg.BaseURL = server.URL
			attachments := NewClient(cfg, &StaticTokenProvider{Token: "t"}, WithHooks(hooks)).ForAccount("999").Attachments()

			_, err := attachments.Upload(context.Background(), BytesBody("image/png", []byte("x")), &UploadOptions{Filename: "a.png"})
			var apiErr *Error
			if !errors.As(err, &apiErr) || apiErr.Code != CodeAPI {
				t.Fatalf("expected an api_error, got %v", err)
			}
			mu.Lock()
			defer mu.Unlock()
			if len(reqs) != 1 {
				t.Errorf("expected only the create, got %v", reqs)
			}
			hooks.mu.Lock()
			defer hooks.mu.Unlock()
			for _, op := range append(append([]OperationInfo{}, hooks.gates...), hooks.starts...) {
				if op.Operation == "UploadDirectUpload" {
					t.Errorf("UploadDirectUpload hooks fired: %+v", op)
				}
			}
		})
	}
}

// Zero bytes is a file like any other: byte_size 0, an empty PUT with
// Content-Length 0, and OnProgress(0, 0) exactly once.
func TestAttachmentsService_Upload_ZeroBytes(t *testing.T) {
	sources := map[string]*RequestBody{
		"empty bytes": BytesBody("text/plain", []byte{}),
		"nil bytes":   BytesBody("text/plain", nil),
	}
	for name, source := range sources {
		t.Run(name, func(t *testing.T) {
			server := newDirectUploadServer(t, http.StatusOK, http.StatusNoContent, "")
			var calls [][2]int64
			uploaded, err := server.attachments().Upload(context.Background(), source, &UploadOptions{
				Filename:   "empty.txt",
				OnProgress: func(sent, total int64) { calls = append(calls, [2]int64{sent, total}) },
			})
			if err != nil {
				t.Fatalf("Upload: %v", err)
			}
			reqs := server.recorded()
			if len(reqs) != 2 {
				t.Fatalf("expected create then PUT, got %d requests", len(reqs))
			}
			blob := decodeJSONBytes(t, reqs[0].Body)["blob"].(map[string]any)
			if blob["byte_size"] != float64(0) {
				t.Errorf("create byte_size: got %v", blob["byte_size"])
			}
			if reqs[1].Method != http.MethodPut || len(reqs[1].Body) != 0 {
				t.Errorf("put: got %s with %d bytes", reqs[1].Method, len(reqs[1].Body))
			}
			if reqs[1].ContentLength != 0 || len(reqs[1].TransferEncoding) != 0 {
				t.Errorf("put: expected Content-Length 0, got %d %v", reqs[1].ContentLength, reqs[1].TransferEncoding)
			}
			if len(calls) != 1 || calls[0] != [2]int64{0, 0} {
				t.Errorf("progress: expected [(0, 0)], got %v", calls)
			}
			if uploaded.AttachableSGID != directUploadSGID {
				t.Errorf("sgid: got %q", uploaded.AttachableSGID)
			}
		})
	}
}

// A stream's Length of 0 (or below) means unknown: refused before any
// request, and never opened, so an idle stream can't block Upload. Zero-byte
// uploads go through BytesBody.
func TestAttachmentsService_Upload_UnknownLengthStreamNeverOpened(t *testing.T) {
	for _, length := range []int64{0, -1} {
		server := newDirectUploadServer(t, http.StatusOK, http.StatusNoContent, "")
		opened := 0
		stream := StreamBody("text/plain", length, func() (io.ReadCloser, error) {
			opened++
			return io.NopCloser(strings.NewReader("")), nil
		})
		_, err := server.attachments().Upload(context.Background(), stream, &UploadOptions{Filename: "a.txt"})
		var apiErr *Error
		if !errors.As(err, &apiErr) || apiErr.Code != CodeUsage {
			t.Errorf("length %d: expected a usage error, got %v", length, err)
		}
		if opened != 0 {
			t.Errorf("length %d: the stream was opened %d times", length, opened)
		}
		if got := len(server.recorded()); got != 0 {
			t.Errorf("length %d: expected no request, got %d", length, got)
		}
	}
}

// An empty file's known length is 0: the PUT goes out with Content-Length 0,
// not as an empty chunked body.
func TestAttachmentsService_UploadDirectUploadFromBody_EmptyFile(t *testing.T) {
	server := newDirectUploadServer(t, http.StatusOK, http.StatusNoContent, "")
	path := filepath.Join(t.TempDir(), "empty.txt")
	if err := os.WriteFile(path, nil, 0o600); err != nil {
		t.Fatal(err)
	}
	body, err := FileBody("text/plain", path)
	if err != nil {
		t.Fatal(err)
	}
	if err := server.attachments().UploadDirectUploadFromBody(context.Background(), directUploadSGID, body); err != nil {
		t.Fatalf("UploadDirectUploadFromBody: %v", err)
	}
	reqs := server.recorded()
	if len(reqs) != 1 || reqs[0].Method != http.MethodPut || len(reqs[0].Body) != 0 {
		t.Fatalf("expected one empty PUT, got %+v", reqs)
	}
	if reqs[0].ContentLength != 0 || len(reqs[0].TransferEncoding) != 0 {
		t.Errorf("put: expected Content-Length 0, got %d %v", reqs[0].ContentLength, reqs[0].TransferEncoding)
	}
}

func TestAttachmentsService_UploadDirectUpload_ZeroBytes(t *testing.T) {
	for name, data := range map[string][]byte{"empty": {}, "nil": nil} {
		t.Run(name, func(t *testing.T) {
			server := newDirectUploadServer(t, http.StatusOK, http.StatusNoContent, "")
			if err := server.attachments().UploadDirectUpload(context.Background(), directUploadSGID, "text/plain", data); err != nil {
				t.Fatalf("UploadDirectUpload: %v", err)
			}
			reqs := server.recorded()
			if len(reqs) != 1 || reqs[0].Method != http.MethodPut || len(reqs[0].Body) != 0 {
				t.Fatalf("expected one empty PUT, got %+v", reqs)
			}
			if reqs[0].ContentLength != 0 || len(reqs[0].TransferEncoding) != 0 {
				t.Errorf("put: expected Content-Length 0, got %d %v", reqs[0].ContentLength, reqs[0].TransferEncoding)
			}
		})
	}
}

// The non-upload raw bodies still refuse empty bytes.
func TestRequestBody_ValidateStillRefusesEmptyBytes(t *testing.T) {
	if err := BytesBody("text/plain", []byte{}).validate(); err == nil {
		t.Error("validate accepted empty bytes")
	}
	if err := BytesBody("text/plain", []byte{}).validateSource(); err != nil {
		t.Errorf("validateSource refused empty bytes: %v", err)
	}
}

// knownEmpty trusts only a size FileBody measured: a hand-built Path body's
// Length of zero is unknown, and a FileBody of a non-empty file is not empty.
func TestKnownEmpty_TrustsOnlyAMeasuredFileSize(t *testing.T) {
	dir := t.TempDir()
	empty := filepath.Join(dir, "empty.txt")
	full := filepath.Join(dir, "full.txt")
	if err := os.WriteFile(empty, nil, 0o600); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(full, []byte("x"), 0o600); err != nil {
		t.Fatal(err)
	}
	emptyBody, err := FileBody("text/plain", empty)
	if err != nil {
		t.Fatal(err)
	}
	fullBody, err := FileBody("text/plain", full)
	if err != nil {
		t.Fatal(err)
	}
	if !knownEmpty(emptyBody) {
		t.Error("a FileBody of an empty file is known empty")
	}
	if knownEmpty(fullBody) {
		t.Error("a FileBody of a non-empty file is not empty")
	}
	if knownEmpty(&RequestBody{ContentType: "text/plain", Path: full}) {
		t.Error("a hand-built Path body's zero Length is unknown, not empty")
	}
}
