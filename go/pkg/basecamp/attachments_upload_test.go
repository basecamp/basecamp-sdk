package basecamp

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"strings"
	"sync"
	"sync/atomic"
	"testing"
	"testing/iotest"
	"time"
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
				"created_at": null,
				"updated_at": null,
				"processed_at": null,
				"image_representation_id": null,
				"metadata": {},
				"signed_id": "` + directUploadSGID + `",
				"url": "https://3.basecampapi.com/999/blobs/` + directUploadSGID + `/previews/full",
				"caption": null,
				"previewable": true,
				"preview_status_url": "https://3.basecampapi.com/999/attachments/` + directUploadSGID + `.json",
				"direct_upload": {"url": "` + url + `", "headers": {"Content-type": "image/png"}}
			}`))
		case r.Method == http.MethodPut && r.URL.Path == "/999/attachments/direct_uploads/"+directUploadSGID+".json":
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
	if put.Method != http.MethodPut || put.Path != "/999/attachments/direct_uploads/"+directUploadSGID+".json" {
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
	if len(reqs) != 2 || reqs[1].Path != "/999/attachments/direct_uploads/"+directUploadSGID+".json" {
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

const helloUploadMD5 = "u5DT3gEmPtJ7lZyy7/An+Q=="

// md5Headers is every Content-MD5 value a request carried.
func md5Headers(h http.Header) []string {
	return h.Values("Content-MD5")
}

func TestAttachmentsService_Upload_HintsWordForWord(t *testing.T) {
	if uploadNotFoundHint != "This direct upload can't take a file: its 24 hours to upload have passed, or it no longer exists. Start a new upload." {
		t.Errorf("not-found hint: %q", uploadNotFoundHint)
	}
	if uploadForbiddenHint != "This direct upload already holds a file, or you can't upload to it. Start a new upload." {
		t.Errorf("forbidden hint: %q", uploadForbiddenHint)
	}
	if uploadStorageLimitHint != "The account has reached its storage limit. Free up space or upgrade before uploading." {
		t.Errorf("storage hint: %q", uploadStorageLimitHint)
	}
}

func TestAttachmentsService_Upload_PutCarriesContentMD5AndCreateNone(t *testing.T) {
	server := newDirectUploadServer(t, http.StatusOK, http.StatusNoContent, "")
	if _, err := server.attachments().Upload(context.Background(), BytesBody("", []byte("hello upload")), &UploadOptions{Filename: "logo.png"}); err != nil {
		t.Fatalf("Upload: %v", err)
	}
	reqs := server.recorded()
	if got := md5Headers(reqs[1].Header); len(got) != 1 || got[0] != helloUploadMD5 {
		t.Errorf("PUT Content-MD5: got %q", got)
	}
	if got := md5Headers(reqs[0].Header); len(got) != 0 {
		t.Errorf("create Content-MD5: got %q", got)
	}
}

func TestAttachmentsService_Upload_EachSourceIsHashed(t *testing.T) {
	path := filepath.Join(t.TempDir(), "logo.png")
	if err := os.WriteFile(path, []byte("hello upload"), 0o600); err != nil {
		t.Fatal(err)
	}
	fileBody, err := FileBody("", path)
	if err != nil {
		t.Fatal(err)
	}
	opens := 0
	stream := StreamBody("", 12, func() (io.ReadCloser, error) {
		opens++
		return io.NopCloser(strings.NewReader("hello upload")), nil
	})
	var reports [][2]int64
	stream.OnProgress = func(sent, total int64) { reports = append(reports, [2]int64{sent, total}) }
	sources := map[string]*RequestBody{
		"file":           fileBody,
		"path":           {Path: path},
		"stream factory": stream,
	}
	for name, source := range sources {
		t.Run(name, func(t *testing.T) {
			server := newDirectUploadServer(t, http.StatusOK, http.StatusNoContent, "")
			if _, err := server.attachments().Upload(context.Background(), source, &UploadOptions{Filename: "logo.png"}); err != nil {
				t.Fatalf("Upload: %v", err)
			}
			put := server.recorded()[1]
			if string(put.Body) != "hello upload" {
				t.Errorf("PUT body: got %q", put.Body)
			}
			if got := md5Headers(put.Header); len(got) != 1 || got[0] != helloUploadMD5 {
				t.Errorf("PUT Content-MD5: got %q", got)
			}
		})
	}
	// Once to hash, then as often as a PUT alone opens it; only the send
	// reports progress.
	uploadOpens := opens
	uploadReports := reports
	opens = 0
	server := newDirectUploadServer(t, http.StatusOK, http.StatusNoContent, "")
	alone := *stream
	alone.ContentType = "image/png"
	if err := server.attachments().UploadDirectUploadFromBody(context.Background(), directUploadSGID, &alone); err != nil {
		t.Fatalf("UploadDirectUploadFromBody: %v", err)
	}
	if uploadOpens != opens+1 {
		t.Errorf("Upload opened the stream %d times, a PUT alone %d: want exactly one more", uploadOpens, opens)
	}
	for i := 1; i < len(uploadReports); i++ {
		if uploadReports[i][0] < uploadReports[i-1][0] {
			t.Errorf("progress went backwards (a hashing pass reported): %v", uploadReports)
		}
	}
	if len(uploadReports) == 0 || uploadReports[len(uploadReports)-1] != [2]int64{12, 12} {
		t.Errorf("progress: got %v", uploadReports)
	}
}

func TestAttachmentsService_Upload_UnreadableSourceFailsBeforeCreate(t *testing.T) {
	server := newDirectUploadServer(t, http.StatusOK, http.StatusNoContent, "")
	stream := StreamBody("", 12, func() (io.ReadCloser, error) { return nil, errors.New("gone") })
	if _, err := server.attachments().Upload(context.Background(), stream, &UploadOptions{Filename: "logo.png"}); err == nil {
		t.Fatal("expected an error")
	}
	if got := len(server.recorded()); got != 0 {
		t.Errorf("expected no request, got %d", got)
	}
}

func TestAttachmentsService_Upload_RetriedPutResendsTheSameContentMD5(t *testing.T) {
	var mu sync.Mutex
	var putMD5s [][]string
	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		_, _ = io.ReadAll(r.Body)
		if r.Method == http.MethodPost {
			w.Header().Set("Content-Type", "application/json")
			_, _ = w.Write([]byte(`{"id": 1, "attachable_sgid": "` + directUploadSGID + `", "direct_upload": {"url": "x", "headers": {}}}`))
			return
		}
		mu.Lock()
		putMD5s = append(putMD5s, r.Header.Values("Content-MD5"))
		first := len(putMD5s) == 1
		mu.Unlock()
		if first {
			w.WriteHeader(http.StatusServiceUnavailable)
			return
		}
		w.WriteHeader(http.StatusNoContent)
	}))
	defer server.Close()
	cfg := DefaultConfig()
	cfg.BaseURL = server.URL
	attachments := NewClient(cfg, &StaticTokenProvider{Token: "t"}, WithBaseDelay(time.Millisecond)).ForAccount("999").Attachments()

	if _, err := attachments.Upload(context.Background(), BytesBody("", []byte("hello upload")), &UploadOptions{Filename: "logo.png"}); err != nil {
		t.Fatalf("Upload: %v", err)
	}
	mu.Lock()
	defer mu.Unlock()
	if len(putMD5s) != 2 {
		t.Fatalf("PUTs: got %d, want 2", len(putMD5s))
	}
	for i, got := range putMD5s {
		if len(got) != 1 || got[0] != helloUploadMD5 {
			t.Errorf("PUT %d Content-MD5: got %q", i, got)
		}
	}
}

func TestAttachmentsService_Upload_ReplacesCallersContentMD5OnThePutOnly(t *testing.T) {
	server := newDirectUploadServer(t, http.StatusOK, http.StatusNoContent, "")
	callerHeader := http.Header{"content-md5": {"wrong"}, "X-Trace": {"t1"}}
	ctx := WithRequestOptions(context.Background(), RequestOptions{Header: callerHeader, CachePolicy: CachePolicyNetworkOnly})

	if _, err := server.attachments().Upload(ctx, BytesBody("", []byte("hello upload")), &UploadOptions{Filename: "logo.png"}); err != nil {
		t.Fatalf("Upload: %v", err)
	}
	reqs := server.recorded()
	if got := md5Headers(reqs[1].Header); len(got) != 1 || got[0] != helloUploadMD5 {
		t.Errorf("PUT Content-MD5: got %q", got)
	}
	if reqs[1].Header.Get("X-Trace") != "t1" {
		t.Errorf("PUT lost the caller's other header: %v", reqs[1].Header)
	}
	// The create gets the caller's options as they are.
	if got := md5Headers(reqs[0].Header); len(got) != 1 || got[0] != "wrong" {
		t.Errorf("create Content-MD5: got %q", got)
	}
	opts, _ := RequestOptionsFromContext(ctx)
	//nolint:staticcheck // the caller's non-canonical key, as written, is what must survive
	if len(opts.Header) != 2 || opts.Header["content-md5"][0] != "wrong" || opts.CachePolicy != CachePolicyNetworkOnly {
		t.Errorf("ctx options changed: %+v", opts)
	}
	//nolint:staticcheck // the caller's non-canonical key, as written, is what must survive
	if len(callerHeader) != 2 || callerHeader["content-md5"][0] != "wrong" {
		t.Errorf("caller's header changed: %v", callerHeader)
	}
}

type md5VectorCase struct {
	Name   string  `json:"name"`
	UTF8   *string `json:"utf8"`
	Repeat *struct {
		Byte  string `json:"byte"`
		Count int    `json:"count"`
	} `json:"repeat"`
	ContentMD5 string `json:"contentMD5"`
}

func loadMD5Vectors(t *testing.T) []md5VectorCase {
	t.Helper()
	raw, err := os.ReadFile("../../../conformance/vectors/content-md5.json")
	if err != nil {
		t.Fatal(err)
	}
	var file struct {
		Cases []md5VectorCase `json:"cases"`
	}
	if err := json.Unmarshal(raw, &file); err != nil {
		t.Fatal(err)
	}
	if len(file.Cases) < 20 {
		t.Fatalf("only %d vectors", len(file.Cases))
	}
	return file.Cases
}

func (c md5VectorCase) input() []byte {
	if c.Repeat != nil {
		return []byte(strings.Repeat(c.Repeat.Byte, c.Repeat.Count))
	}
	return []byte(*c.UTF8)
}

// plannedReader hands back the planned chunk sizes in turn, then the rest at
// whatever size is asked.
type plannedReader struct {
	data  []byte
	sizes []int
}

func (p *plannedReader) Read(buf []byte) (int, error) {
	if len(p.data) == 0 {
		return 0, io.EOF
	}
	n := len(buf)
	if len(p.sizes) > 0 {
		n = min(n, p.sizes[0])
		p.sizes = p.sizes[1:]
	}
	n = copy(buf, p.data[:min(n, len(p.data))])
	p.data = p.data[n:]
	return n, nil
}

func TestContentMD5_SharedVectors(t *testing.T) {
	for _, c := range loadMD5Vectors(t) {
		data := c.input()
		readers := map[string]io.Reader{
			"whole":        bytes.NewReader(data),
			"byte by byte": iotest.OneByteReader(bytes.NewReader(data)),
			"7, 64, rest":  &plannedReader{data: data, sizes: []int{7, 64}},
		}
		for how, r := range readers {
			got, err := contentMD5(r)
			if err != nil || got != c.ContentMD5 {
				t.Errorf("%s (%s): got %q, %v; want %q", c.Name, how, got, err, c.ContentMD5)
			}
		}
	}
}

func TestAttachmentsService_Upload_LargeFileHashedAsTheVectorSays(t *testing.T) {
	var big md5VectorCase
	for _, c := range loadMD5Vectors(t) {
		if c.Name == "1000003 x \"a\"" {
			big = c
		}
	}
	if big.Repeat == nil {
		t.Fatal("no 1000003-byte vector")
	}
	path := filepath.Join(t.TempDir(), "big.bin")
	if err := os.WriteFile(path, big.input(), 0o600); err != nil {
		t.Fatal(err)
	}
	server := newDirectUploadServer(t, http.StatusOK, http.StatusNoContent, "")
	if _, err := server.attachments().Upload(context.Background(), &RequestBody{Path: path}, nil); err != nil {
		t.Fatalf("Upload: %v", err)
	}
	if got := md5Headers(server.recorded()[1].Header); len(got) != 1 || got[0] != big.ContentMD5 {
		t.Errorf("PUT Content-MD5: got %q, want %q", got, big.ContentMD5)
	}
}

func TestAttachmentsService_Upload_EmptyFilenameRefused(t *testing.T) {
	server := newDirectUploadServer(t, http.StatusOK, http.StatusNoContent, "")
	_, err := server.attachments().Upload(context.Background(), BytesBody("", []byte("x")), &UploadOptions{Filename: ""})
	var apiErr *Error
	if !errors.As(err, &apiErr) || apiErr.Code != CodeUsage {
		t.Fatalf("expected a usage error, got %v", err)
	}
	if got := len(server.recorded()); got != 0 {
		t.Errorf("expected no request, got %d", got)
	}
}

// A 307 or 308 answering a streamed write is never followed, even for a
// source that cannot be opened twice: net/http reopens the body for the hop
// before CheckRedirect refuses it, so such a source surfaces its reopen error
// rather than the 3xx, and nothing more is sent (SPEC §13 "Redirect
// Handling"). A source that can be reopened gets the 3xx as an api_error.
func TestAttachmentsService_UploadDirectUpload_RedirectIsNeverFollowed(t *testing.T) {
	for _, status := range []int{http.StatusTemporaryRedirect, http.StatusPermanentRedirect} {
		for _, reopenable := range []bool{true, false} {
			t.Run(fmt.Sprint(status, "/reopenable=", reopenable), func(t *testing.T) {
				var mu sync.Mutex
				var seen []string
				server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
					_, _ = io.ReadAll(r.Body)
					mu.Lock()
					seen = append(seen, r.Method+" "+r.URL.String())
					mu.Unlock()
					w.Header().Set("Location", r.URL.Path+"?moved=1")
					w.Header().Set("X-Request-Id", "req-3xx")
					w.WriteHeader(status)
				}))
				defer server.Close()

				var opens atomic.Int32
				stream := StreamBody("image/png", 12, func() (io.ReadCloser, error) {
					if opens.Add(1) > 1 && !reopenable {
						return nil, errors.New("this stream cannot be reopened")
					}
					return io.NopCloser(strings.NewReader("hello upload")), nil
				})
				cfg := DefaultConfig()
				cfg.BaseURL = server.URL
				client := NewClient(cfg, &StaticTokenProvider{Token: "test-token"}, WithMaxRetries(3))
				err := client.ForAccount("999").Attachments().UploadDirectUploadFromBody(context.Background(), directUploadSGID, stream)

				if err == nil {
					t.Fatal("err = nil, want the redirect refused")
				}
				if reopenable {
					var apiErr *Error
					if !errors.As(err, &apiErr) || apiErr.Code != CodeAPI || apiErr.HTTPStatus != status {
						t.Fatalf("err = %v, want an api_error carrying %d", err, status)
					}
					if apiErr.RequestID != "req-3xx" {
						t.Errorf("RequestID = %q, want the 3xx's X-Request-Id", apiErr.RequestID)
					}
				}
				mu.Lock()
				defer mu.Unlock()
				if len(seen) != 1 {
					t.Errorf("requests = %v, want only the PUT", seen)
				}
			})
		}
	}
}

// A retried streamed upload whose source fails to reopen fails before the
// retry is sent: the server sees the first PUT alone, never a PUT whose body
// breaks off mid-send. The reopenable control proves the 503 is retried.
func TestAttachmentsService_UploadDirectUpload_RetryReopenFailureSendsNothing(t *testing.T) {
	for _, reopenable := range []bool{true, false} {
		t.Run(fmt.Sprint("reopenable=", reopenable), func(t *testing.T) {
			var puts atomic.Int32
			server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
				_, _ = io.ReadAll(r.Body)
				puts.Add(1)
				w.WriteHeader(http.StatusServiceUnavailable)
			}))
			defer server.Close()

			var opens atomic.Int32
			stream := StreamBody("image/png", 12, func() (io.ReadCloser, error) {
				if opens.Add(1) > 1 && !reopenable {
					return nil, errors.New("the file is gone")
				}
				return io.NopCloser(strings.NewReader("hello upload")), nil
			})
			cfg := DefaultConfig()
			cfg.BaseURL = server.URL
			client := NewClient(cfg, &StaticTokenProvider{Token: "test-token"}, WithMaxRetries(3), WithBaseDelay(time.Millisecond))
			err := client.ForAccount("999").Attachments().UploadDirectUploadFromBody(context.Background(), directUploadSGID, stream)
			if err == nil {
				t.Fatal("err = nil, want a failure")
			}
			want := int32(1)
			if reopenable {
				want = 3
			}
			if got := puts.Load(); got != want {
				t.Errorf("server saw %d PUTs, want %d", got, want)
			}
		})
	}
}
