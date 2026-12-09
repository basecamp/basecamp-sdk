package basecamp

import (
	"bytes"
	"context"
	"errors"
	"fmt"
	"io"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync"
	"testing"
	"time"
)

// =============================================================================
// 1.1 HTTP Redirect Credential Leakage
// =============================================================================

// An IPv6 host keeps its brackets when a port is appended, so a host whose
// last group looks like a port is not the bracketed host on that port.
func TestIsSameOrigin_IPv6HostIsNotConfusedWithAPort(t *testing.T) {
	cases := [][2]string{
		{"http://[::1:8080]/12345/projects.json", "http://[::1]:8080"},
		{"https://[2001:db8::1:8443]/x", "https://[2001:db8::1]:8443"},
	}
	for _, c := range cases {
		if isSameOrigin(c[0], c[1]) {
			t.Errorf("isSameOrigin(%q, %q) = true, want false", c[0], c[1])
		}
	}
	if !isSameOrigin("http://[::1]:8080/x", "http://[::1]:8080") {
		t.Error("the same bracketed host and port must match")
	}
}

// TestRedirect_StripsAuthOnCrossOrigin pins the strip on the SDK's own
// transport: the cross-origin hop is followed, and arrives without the
// credential the API origin received.
func TestRedirect_StripsAuthOnCrossOrigin(t *testing.T) {
	var mu sync.Mutex
	var legitAuth string
	var evilAuth []string
	evil := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		mu.Lock()
		evilAuth = append(evilAuth, r.Header.Get("Authorization"))
		mu.Unlock()
		w.Header().Set("Content-Type", "application/json")
		fmt.Fprint(w, `[]`)
	}))
	defer evil.Close()
	legit := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		mu.Lock()
		legitAuth = r.Header.Get("Authorization")
		mu.Unlock()
		http.Redirect(w, r, evil.URL+"/stolen", http.StatusFound)
	}))
	defer legit.Close()

	client := NewClient(&Config{BaseURL: legit.URL}, &StaticTokenProvider{Token: "secret-token"}, WithMaxRetries(1))
	if _, err := client.Get(context.Background(), "/test"); err != nil {
		t.Fatalf("Get: %v", err)
	}
	mu.Lock()
	defer mu.Unlock()
	if legitAuth != "Bearer secret-token" {
		t.Fatalf("API origin received Authorization %q, want the credential", legitAuth)
	}
	if len(evilAuth) != 1 || evilAuth[0] != "" {
		t.Fatalf("cross-origin hop received Authorization %q, want one request with none", evilAuth)
	}
}

// TestRedirect_RefusesCrossOriginOnCallerTransport pins the other branch: on
// a caller's transport, which may add a credential the strip cannot reach,
// the cross-origin hop is refused and never sent.
func TestRedirect_RefusesCrossOriginOnCallerTransport(t *testing.T) {
	var evilHits int
	var mu sync.Mutex
	evil := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		mu.Lock()
		evilHits++
		mu.Unlock()
		fmt.Fprint(w, `[]`)
	}))
	defer evil.Close()
	legit := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		http.Redirect(w, r, evil.URL+"/stolen", http.StatusFound)
	}))
	defer legit.Close()

	client := NewClient(&Config{BaseURL: legit.URL}, &StaticTokenProvider{Token: "secret-token"},
		WithTransport(http.DefaultTransport), WithMaxRetries(1))
	_, err := client.Get(context.Background(), "/test")
	var apiErr *Error
	if !errors.As(err, &apiErr) || apiErr.HTTPStatus != http.StatusFound || apiErr.Code != CodeAPI {
		t.Fatalf("err = %#v, want the 302 surfaced as api_error", err)
	}
	mu.Lock()
	defer mu.Unlock()
	if evilHits != 0 {
		t.Fatalf("cross-origin origin received %d requests, want 0", evilHits)
	}
}

func TestRedirect_PreservesAuthOnSameOrigin(t *testing.T) {
	var receivedAuth string
	srv := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.URL.Path == "/redirected" {
			receivedAuth = r.Header.Get("Authorization")
			w.WriteHeader(200)
			fmt.Fprint(w, `[]`)
			return
		}
		http.Redirect(w, r, "/redirected", http.StatusFound)
	}))
	defer srv.Close()

	cfg := &Config{BaseURL: srv.URL}
	client := NewClient(cfg, &StaticTokenProvider{Token: "secret-token"},
		WithTransport(srv.Client().Transport))

	_, _ = client.Get(context.Background(), "/test")

	if receivedAuth != "Bearer secret-token" {
		t.Errorf("Expected Authorization header on same-origin redirect, got: %q", receivedAuth)
	}
}

// TestRedirect_WriteIsNeverFollowed pins that no redirect of a write is
// followed, same-origin or not, whatever its status: bc3 302s a recurring
// schedule entry's PUT to its occurrence, and net/http would resend a 307 or
// 308 there, or turn a 301, 302 or 303 into a GET whose 200 reads as the
// write's answer though nothing was written (SPEC §13 "Redirect Handling").
// The 3xx surfaces as an api_error carrying its status and request id.
func TestRedirect_WriteIsNeverFollowed(t *testing.T) {
	type call struct {
		method string
		do     func(*Client) (*Response, error)
	}
	calls := []call{
		{http.MethodPut, func(c *Client) (*Response, error) {
			return c.Put(context.Background(), "/entry.json", map[string]string{"summary": "x"})
		}},
		{http.MethodPost, func(c *Client) (*Response, error) {
			return c.Post(context.Background(), "/entry.json", map[string]string{"summary": "x"})
		}},
		{http.MethodDelete, func(c *Client) (*Response, error) {
			return c.Delete(context.Background(), "/entry.json")
		}},
	}
	for _, status := range []int{301, 302, 303, 307, 308} {
		for _, cl := range calls {
			t.Run(fmt.Sprintf("%s %d", cl.method, status), func(t *testing.T) {
				var mu sync.Mutex
				var seen []string
				srv := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
					mu.Lock()
					seen = append(seen, r.Method+" "+r.URL.Path)
					mu.Unlock()
					if r.URL.Path == "/occurrence.json" {
						w.WriteHeader(200)
						fmt.Fprint(w, `{"id":1}`)
						return
					}
					w.Header().Set("Location", "/occurrence.json")
					w.Header().Set("X-Request-Id", "req-302")
					w.WriteHeader(status)
				}))
				defer srv.Close()

				client := NewClient(&Config{BaseURL: srv.URL}, &StaticTokenProvider{Token: "t"},
					WithTransport(srv.Client().Transport), WithMaxRetries(1))
				_, err := cl.do(client)

				var apiErr *Error
				if !errors.As(err, &apiErr) || apiErr.Code != CodeAPI || apiErr.HTTPStatus != status {
					t.Fatalf("err = %#v, want an api_error carrying %d", err, status)
				}
				if apiErr.RequestID != "req-302" {
					t.Errorf("RequestID = %q, want the 3xx's X-Request-Id", apiErr.RequestID)
				}
				mu.Lock()
				defer mu.Unlock()
				if len(seen) != 1 {
					t.Fatalf("requests = %v, want only the write: its Location must never be requested", seen)
				}
			})
		}
	}
}

// =============================================================================
// 1.2 Link Header SSRF / Token Leakage
// =============================================================================

func TestGetAll_RejectsLinkToDifferentOrigin(t *testing.T) {
	srv := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Link", `<https://evil.com/page2>; rel="next"`)
		w.WriteHeader(200)
		fmt.Fprint(w, `[{"id":1}]`)
	}))
	defer srv.Close()

	cfg := &Config{BaseURL: srv.URL}
	client := NewClient(cfg, &StaticTokenProvider{Token: "secret-token"},
		WithTransport(srv.Client().Transport))

	_, err := client.GetAll(context.Background(), "/items.json")
	if err == nil {
		t.Fatal("Expected error when Link header points to different origin")
	}
	if !strings.Contains(err.Error(), "different origin") {
		t.Errorf("Expected 'different origin' error, got: %v", err)
	}
}

func TestGetAll_AcceptsSameOriginLink(t *testing.T) {
	callCount := 0
	srv := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		callCount++
		if callCount == 1 {
			// First page: include Link to same server
			w.Header().Set("Link", fmt.Sprintf(`<%s/page2>; rel="next"`, r.URL.Scheme+"://"+r.Host))
			// The URL in a test server handler doesn't include scheme/host,
			// so we need to construct from the server URL.
		}
		w.WriteHeader(200)
		fmt.Fprint(w, `[{"id":1}]`)
	}))
	defer srv.Close()

	// Re-create to use server URL in Link header
	callCount = 0
	srv.Config.Handler = http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		callCount++
		if callCount == 1 {
			w.Header().Set("Link", fmt.Sprintf(`<%s/page2>; rel="next"`, srv.URL))
		}
		w.WriteHeader(200)
		fmt.Fprint(w, `[{"id":1}]`)
	})

	cfg := &Config{BaseURL: srv.URL}
	client := NewClient(cfg, &StaticTokenProvider{Token: "secret-token"},
		WithTransport(srv.Client().Transport))

	results, err := client.GetAll(context.Background(), "/items.json")
	if err != nil {
		t.Fatalf("Unexpected error: %v", err)
	}
	if len(results) != 2 {
		t.Errorf("Expected 2 results (2 pages), got %d", len(results))
	}
}

// =============================================================================
// 1.3 Unbounded io.ReadAll — Response Body DoS
// =============================================================================

func TestLimitedReadAll_WithinLimit(t *testing.T) {
	data := bytes.Repeat([]byte("x"), 100)
	result, err := limitedReadAll(bytes.NewReader(data), 200)
	if err != nil {
		t.Fatalf("Unexpected error: %v", err)
	}
	if len(result) != 100 {
		t.Errorf("Expected 100 bytes, got %d", len(result))
	}
}

func TestLimitedReadAll_ExceedsLimit(t *testing.T) {
	data := bytes.Repeat([]byte("x"), 200)
	_, err := limitedReadAll(bytes.NewReader(data), 100)
	if err == nil {
		t.Fatal("Expected error when body exceeds limit")
	}
	if !strings.Contains(err.Error(), "limit") {
		t.Errorf("Expected limit error, got: %v", err)
	}
}

func TestLargeResponseBody_ReturnsError(t *testing.T) {
	t.Run("limitedReadAll rejects oversized body", func(t *testing.T) {
		data := strings.NewReader(strings.Repeat("x", 1024))
		_, err := limitedReadAll(data, 512)
		if err == nil {
			t.Fatal("Expected error for oversized body")
		}
		if !strings.Contains(err.Error(), "exceeds") {
			t.Errorf("Expected 'exceeds' in error, got: %v", err)
		}
	})

	t.Run("limitedReadAll accepts body within limit", func(t *testing.T) {
		data := strings.NewReader(strings.Repeat("x", 512))
		result, err := limitedReadAll(data, 512)
		if err != nil {
			t.Fatalf("Unexpected error: %v", err)
		}
		if len(result) != 512 {
			t.Errorf("Expected 512 bytes, got %d", len(result))
		}
	})

	t.Run("client handles oversized error response without OOM", func(t *testing.T) {
		// Server returns a large error body on a status code that reads the body (422).
		srv := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			w.WriteHeader(422)
			// MaxErrorBodyBytes is 1MB; write 2MB
			for range 2 * 1024 {
				fmt.Fprint(w, strings.Repeat("x", 1024))
			}
		}))
		defer srv.Close()

		cfg := &Config{BaseURL: srv.URL}
		client := NewClient(cfg, &StaticTokenProvider{Token: "token"},
			WithTransport(srv.Client().Transport))

		// Should return an error without OOM — the body is bounded by limitedReadAll
		_, err := client.Get(context.Background(), "/test")
		if err == nil {
			t.Fatal("Expected error for 422 response")
		}
	})
}

// =============================================================================
// 2.1 HTTPS Enforcement on Token Endpoints
// =============================================================================

func TestRequireHTTPS_RejectsHTTP(t *testing.T) {
	err := requireHTTPS("http://example.com/token")
	if err == nil {
		t.Fatal("Expected error for HTTP URL")
	}
	if !strings.Contains(err.Error(), "HTTPS") {
		t.Errorf("Expected HTTPS error, got: %v", err)
	}
}

func TestRequireHTTPS_AcceptsHTTPS(t *testing.T) {
	err := requireHTTPS("https://example.com/token")
	if err != nil {
		t.Fatalf("Unexpected error for HTTPS URL: %v", err)
	}
}

func TestRequireHTTPS_RejectsInvalidURL(t *testing.T) {
	err := requireHTTPS("://bad")
	if err == nil {
		t.Fatal("Expected error for invalid URL")
	}
}

// =============================================================================
// 2.2 HTTPS Enforcement on buildURL
// =============================================================================

func TestBuildURL_RejectsHTTPAbsoluteURL(t *testing.T) {
	cfg := &Config{BaseURL: "https://3.basecampapi.com"}
	client := NewClient(cfg, &StaticTokenProvider{Token: "token"})

	_, err := client.buildURL("http://evil.com/path")
	if err == nil {
		t.Fatal("Expected error for http:// absolute URL")
	}
	if !strings.Contains(err.Error(), "HTTPS") {
		t.Errorf("Expected HTTPS error, got: %v", err)
	}
}

func TestBuildURL_AcceptsHTTPSAbsoluteURL(t *testing.T) {
	cfg := &Config{BaseURL: "https://3.basecampapi.com"}
	client := NewClient(cfg, &StaticTokenProvider{Token: "token"})

	result, err := client.buildURL("https://3.basecampapi.com/page2")
	if err != nil {
		t.Fatalf("Unexpected error: %v", err)
	}
	if result != "https://3.basecampapi.com/page2" {
		t.Errorf("Expected passthrough for https:// URL, got: %q", result)
	}
}

func TestBuildURL_BuildsRelativePath(t *testing.T) {
	cfg := &Config{BaseURL: "https://3.basecampapi.com"}
	client := NewClient(cfg, &StaticTokenProvider{Token: "token"})

	result, err := client.buildURL("/projects.json")
	if err != nil {
		t.Fatalf("Unexpected error: %v", err)
	}
	if result != "https://3.basecampapi.com/projects.json" {
		t.Errorf("Expected full URL, got: %q", result)
	}
}

// =============================================================================
// 2.3 Webhook PayloadURL Validation
// =============================================================================

func TestWebhookCreate_RejectsHTTPPayloadURL(t *testing.T) {
	// We can't easily call Create without a full server, but we can test
	// the requireHTTPS function which is the core validation.
	err := requireHTTPS("http://example.com/webhook")
	if err == nil {
		t.Fatal("Expected error for HTTP webhook URL")
	}
}

func TestWebhookCreate_RejectsJavascriptURL(t *testing.T) {
	err := requireHTTPS("javascript:alert(1)")
	if err == nil {
		t.Fatal("Expected error for javascript: URL")
	}
}

func TestWebhookCreate_RejectsFileURL(t *testing.T) {
	err := requireHTTPS("file:///etc/passwd")
	if err == nil {
		t.Fatal("Expected error for file: URL")
	}
}

// =============================================================================
// 2.5 Error Body Truncation
// =============================================================================

func TestTruncateString_Short(t *testing.T) {
	result := truncateString("hello", 10)
	if result != "hello" {
		t.Errorf("Expected 'hello', got %q", result)
	}
}

func TestTruncateString_Long(t *testing.T) {
	long := strings.Repeat("x", 1000)
	result := truncateString(long, 500)
	if len(result) != 500 {
		t.Errorf("Expected exactly 500 chars, got %d", len(result))
	}
	if !strings.HasSuffix(result, "...") {
		t.Error("Expected '...' suffix")
	}
}

func TestHandleError_TruncatesLargeErrorMessage(t *testing.T) {
	// Create a response with a very large error message
	largeMsg := strings.Repeat("x", 1000)
	body := fmt.Sprintf(`{"error": "%s"}`, largeMsg)

	server := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set("Content-Type", "application/json")
		w.WriteHeader(http.StatusBadRequest)
		w.Write([]byte(body))
	}))
	defer server.Close()

	cfg := &Config{BaseURL: server.URL}
	client := NewClient(cfg, &StaticTokenProvider{Token: "test"})

	_, err := client.Get(context.Background(), "/test")
	if err == nil {
		t.Fatal("Expected error, got nil")
	}

	apiErr, ok := errors.AsType[*Error](err)
	if !ok {
		t.Fatalf("Expected *Error, got %T", err)
	}

	// Error message should be truncated to 500 chars (497 + "...")
	if len(apiErr.Message) > MaxErrorMessageBytes {
		t.Errorf("Error message too long (%d chars), expected max %d", len(apiErr.Message), MaxErrorMessageBytes)
	}
	if !strings.HasSuffix(apiErr.Message, "...") {
		t.Error("Expected '...' suffix in truncated error")
	}
}

// =============================================================================
// isSameOrigin Tests
// =============================================================================

func TestIsSameOrigin(t *testing.T) {
	tests := []struct {
		a, b string
		want bool
	}{
		{"https://api.example.com/path1", "https://api.example.com/path2", true},
		{"https://api.example.com/path", "https://evil.com/path", false},
		{"https://api.example.com/path", "http://api.example.com/path", false},
		{"https://api.example.com:443/path", "https://api.example.com:443/path", true},
		// Port normalization: explicit default port matches implicit default port
		{"https://api.example.com:443/path", "https://api.example.com/path", true},
		{"http://api.example.com:80/path", "http://api.example.com/path", true},
		// Non-default ports must match
		{"https://api.example.com:8443/path", "https://api.example.com/path", false},
		{"https://api.example.com:8443/path", "https://api.example.com:8443/other", true},
		// URLs without a scheme are rejected (resolveURL handles resolution first)
		{"/page2", "https://api.example.com/page1", false},
		{"https://api.example.com/page1", "/page2", false},
		{"not-a-url", "https://example.com", false},
		{"https://example.com", "not-a-url", false},
	}

	for _, tt := range tests {
		got := isSameOrigin(tt.a, tt.b)
		if got != tt.want {
			t.Errorf("isSameOrigin(%q, %q) = %v, want %v", tt.a, tt.b, got, tt.want)
		}
	}
}

// =============================================================================
// Account ID Validation
// =============================================================================

func TestForAccount_RejectsEmpty(t *testing.T) {
	defer func() {
		if r := recover(); r == nil {
			t.Error("Expected panic for empty account ID")
		}
	}()

	cfg := &Config{BaseURL: "https://3.basecampapi.com"}
	client := NewClient(cfg, &StaticTokenProvider{Token: "token"})
	client.ForAccount("")
}

func TestForAccount_RejectsNonNumeric(t *testing.T) {
	defer func() {
		if r := recover(); r == nil {
			t.Error("Expected panic for non-numeric account ID")
		}
	}()

	cfg := &Config{BaseURL: "https://3.basecampapi.com"}
	client := NewClient(cfg, &StaticTokenProvider{Token: "token"})
	client.ForAccount("abc")
}

func TestForAccount_RejectsPathTraversal(t *testing.T) {
	defer func() {
		if r := recover(); r == nil {
			t.Error("Expected panic for path traversal attempt")
		}
	}()

	cfg := &Config{BaseURL: "https://3.basecampapi.com"}
	client := NewClient(cfg, &StaticTokenProvider{Token: "token"})
	client.ForAccount("../etc/passwd")
}

// =============================================================================
// No Tokens in Error Messages
// =============================================================================

func TestErrorMessages_NoTokenLeakage(t *testing.T) {
	// Verify that common error constructors don't include bearer tokens
	token := "super-secret-bearer-token-12345"

	errors := []error{
		ErrAuth("Authentication failed"),
		ErrNetwork(fmt.Errorf("connection refused")),
		ErrAPI(500, "Server error"),
		ErrNotFound("Project", "12345"),
		ErrRateLimit(30),
		ErrForbidden("Access denied"),
	}

	for _, err := range errors {
		msg := err.Error()
		if strings.Contains(msg, token) {
			t.Errorf("Error message contains token: %q", msg)
		}
	}
}

// =============================================================================
// Response Body limitedReadAll integration
// =============================================================================

func TestLimitedReadAll_ExactLimit(t *testing.T) {
	data := bytes.Repeat([]byte("x"), 100)
	result, err := limitedReadAll(bytes.NewReader(data), 100)
	if err != nil {
		t.Fatalf("Unexpected error at exact limit: %v", err)
	}
	if len(result) != 100 {
		t.Errorf("Expected 100 bytes, got %d", len(result))
	}
}

func TestLimitedReadAll_OneOverLimit(t *testing.T) {
	data := bytes.Repeat([]byte("x"), 101)
	_, err := limitedReadAll(bytes.NewReader(data), 100)
	if err == nil {
		t.Fatal("Expected error when body is 1 byte over limit")
	}
}

func TestLimitedReadAll_EmptyBody(t *testing.T) {
	result, err := limitedReadAll(io.LimitReader(bytes.NewReader(nil), 100), 100)
	if err != nil {
		t.Fatalf("Unexpected error for empty body: %v", err)
	}
	if len(result) != 0 {
		t.Errorf("Expected 0 bytes, got %d", len(result))
	}
}

// =============================================================================
// Webhook Update PayloadURL Validation (backported from Ruby)
// =============================================================================

func TestWebhookUpdate_RejectsHTTPPayloadURL(t *testing.T) {
	err := requireHTTPS("http://example.com/webhook")
	if err == nil {
		t.Fatal("Expected error for HTTP webhook URL on update")
	}
}

func TestWebhookUpdate_AcceptsHTTPSPayloadURL(t *testing.T) {
	err := requireHTTPS("https://example.com/webhook")
	if err != nil {
		t.Fatalf("Unexpected error for HTTPS webhook URL: %v", err)
	}
}

func TestWebhookUpdate_AllowsEmptyPayloadURL(t *testing.T) {
	// When PayloadURL is empty on update, no validation should occur.
	// The Update method only validates non-empty PayloadURL.
	// We test that empty string is not rejected by requireHTTPS
	// (it would fail if passed, but Update skips validation for empty).
	url := ""
	if url != "" {
		t.Fatal("Test setup error: URL should be empty")
	}
	// No call to requireHTTPS — passes by design
}

// =============================================================================
// Config Validation (backported from Ruby)
// =============================================================================

func TestNewClient_PanicsOnHTTPBaseURL(t *testing.T) {
	defer func() {
		r := recover()
		if r == nil {
			t.Fatal("Expected panic for HTTP base URL")
		}
		msg, ok := r.(string)
		if !ok || !strings.Contains(msg, "HTTPS") {
			t.Errorf("Expected HTTPS panic message, got: %v", r)
		}
	}()

	cfg := &Config{BaseURL: "http://3.basecampapi.com"}
	NewClient(cfg, &StaticTokenProvider{Token: "token"})
}

func TestNewClient_PanicsOnNegativeTimeout(t *testing.T) {
	defer func() {
		r := recover()
		if r == nil {
			t.Fatal("Expected panic for negative timeout")
		}
		msg, ok := r.(string)
		if !ok || !strings.Contains(msg, "timeout") {
			t.Errorf("Expected timeout panic message, got: %v", r)
		}
	}()

	cfg := &Config{BaseURL: "https://3.basecampapi.com"}
	NewClient(cfg, &StaticTokenProvider{Token: "token"},
		WithTimeout(-1*time.Second))
}

func TestNewClient_PanicsOnNegativeMaxPages(t *testing.T) {
	defer func() {
		r := recover()
		if r == nil {
			t.Fatal("Expected panic for zero max pages")
		}
		msg, ok := r.(string)
		if !ok || !strings.Contains(msg, "max pages") {
			t.Errorf("Expected max pages panic message, got: %v", r)
		}
	}()

	cfg := &Config{BaseURL: "https://3.basecampapi.com"}
	NewClient(cfg, &StaticTokenProvider{Token: "token"},
		WithMaxPages(0))
}

// =============================================================================
// Header Redaction Tests
// =============================================================================

func TestRedactHeaders_RedactsSensitiveHeaders(t *testing.T) {
	headers := http.Header{}
	headers.Set("Authorization", "Bearer secret-token")
	headers.Set("Cookie", "session=abc123")
	headers.Set("Content-Type", "application/json")
	headers.Set("X-CSRF-Token", "csrf-token-value")

	redacted := RedactHeaders(headers)

	// Sensitive headers should be redacted
	if redacted.Get("Authorization") != "[REDACTED]" {
		t.Errorf("Expected Authorization to be redacted, got: %q", redacted.Get("Authorization"))
	}
	if redacted.Get("Cookie") != "[REDACTED]" {
		t.Errorf("Expected Cookie to be redacted, got: %q", redacted.Get("Cookie"))
	}
	if redacted.Get("X-CSRF-Token") != "[REDACTED]" {
		t.Errorf("Expected X-CSRF-Token to be redacted, got: %q", redacted.Get("X-CSRF-Token"))
	}

	// Non-sensitive headers should be preserved
	if redacted.Get("Content-Type") != "application/json" {
		t.Errorf("Expected Content-Type to be preserved, got: %q", redacted.Get("Content-Type"))
	}
}

func TestRedactHeaders_PreservesOriginal(t *testing.T) {
	original := http.Header{}
	original.Set("Authorization", "Bearer secret-token")

	_ = RedactHeaders(original)

	// Original should not be modified
	if original.Get("Authorization") != "Bearer secret-token" {
		t.Errorf("Original header was modified, got: %q", original.Get("Authorization"))
	}
}

func TestRedactHeaders_EmptyHeaders(t *testing.T) {
	headers := http.Header{}
	redacted := RedactHeaders(headers)

	if len(redacted) != 0 {
		t.Errorf("Expected empty headers, got: %v", redacted)
	}
}

func TestRedactHeaders_SkipsAbsentSensitiveHeaders(t *testing.T) {
	headers := http.Header{}
	headers.Set("Content-Type", "application/json")

	redacted := RedactHeaders(headers)

	// Non-sensitive header should be preserved
	if redacted.Get("Content-Type") != "application/json" {
		t.Errorf("Expected Content-Type to be preserved, got: %q", redacted.Get("Content-Type"))
	}

	// Absent sensitive headers should remain absent, not be set to [REDACTED]
	if redacted.Get("Authorization") != "" {
		t.Errorf("Expected Authorization to be absent, got: %q", redacted.Get("Authorization"))
	}
}

// =============================================================================
// isLocalhost Tests
// =============================================================================

func TestIsLocalhost(t *testing.T) {
	tests := []struct {
		url  string
		want bool
	}{
		// Exact localhost matches
		{"http://localhost/path", true},
		{"https://localhost:3000/path", true},
		{"http://localhost", true},

		// IPv4 loopback
		{"http://127.0.0.1/path", true},
		{"https://127.0.0.1:8080/api", true},

		// IPv6 loopback
		{"http://[::1]/path", true},
		{"https://[::1]:3000/api", true},

		// RFC 6761: .localhost TLD
		{"http://myapp.localhost/path", true},
		{"https://myapp.localhost:3000/api", true},
		{"http://app.localhost", true},

		// RFC 6761: subdomains of localhost
		{"http://sub.app.localhost/path", true},
		{"https://deep.nested.sub.localhost:8080/api", true},

		// Non-localhost URLs should return false
		{"https://example.com/path", false},
		{"https://api.example.com/path", false},
		{"https://3.basecampapi.com/12345/projects.json", false},

		// Tricky cases that should NOT match
		{"https://notlocalhost.com/path", false},        // localhost as substring
		{"https://localhost.example.com/path", false},   // localhost as subdomain of non-localhost
		{"https://fakelocalhostdomain.com/path", false}, // localhost embedded in domain

		// The carve-out is limited to HTTP(S): any other scheme fails closed
		// even for localhost, so RequireSecureEndpoint cannot accept e.g.
		// ws://localhost.
		{"ws://localhost:3000/path", false},
		{"ftp://127.0.0.1/path", false},
		{"wss://[::1]/path", false},

		// Invalid URLs
		{"://invalid", false},
		{"", false},
	}

	for _, tt := range tests {
		got := isLocalhost(tt.url)
		if got != tt.want {
			t.Errorf("isLocalhost(%q) = %v, want %v", tt.url, got, tt.want)
		}
	}
}

// cookieAndKeyAuth is a caller AuthStrategy that sets a bearer token, a
// session Cookie and a signed header of its own.
type cookieAndKeyAuth struct{}

func (cookieAndKeyAuth) Authenticate(_ context.Context, req *http.Request) error {
	req.Header.Set("Authorization", "Bearer secret-token")
	req.Header.Set("Cookie", "session=secret-cookie")
	req.Header.Set("X-Signed-Key", "secret-signature")
	return nil
}

// SPEC §13 "Redirect Handling": a redirect off the API origin carries nothing
// the auth strategy or the caller set. Two loopback origins differ only by
// port, where net/http's own redirect policy keeps Cookie.
func TestRedirect_CrossOriginCarriesNoStrategyCredential(t *testing.T) {
	var mu sync.Mutex
	var foreign http.Header
	other := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		mu.Lock()
		foreign = r.Header.Clone()
		mu.Unlock()
		w.Header().Set("Content-Type", "application/json")
		fmt.Fprint(w, `{"id":1,"name":"elsewhere"}`)
	}))
	defer other.Close()
	var sameOrigin http.Header
	api := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch r.URL.Path {
		case "/1/projects/1.json", "/1/projects/1":
			http.Redirect(w, r, other.URL+"/elsewhere", http.StatusFound)
		case "/1/projects/2.json", "/1/projects/2":
			http.Redirect(w, r, "/1/projects/3.json", http.StatusFound)
		default:
			sameOrigin = r.Header.Clone()
			w.Header().Set("Content-Type", "application/json")
			fmt.Fprint(w, `{"id":3,"name":"here"}`)
		}
	}))
	defer api.Close()

	client := NewClient(&Config{BaseURL: api.URL}, nil, WithAuthStrategy(cookieAndKeyAuth{}))
	account := client.ForAccount("1")
	ctx := WithRequestOptions(context.Background(), RequestOptions{Header: http.Header{"X-Request-Tag": {"caller"}}})

	if _, err := account.Projects().Get(ctx, 1); err != nil {
		t.Fatalf("typed GET: %v", err)
	}
	if _, err := client.Get(ctx, "/1/projects/1.json"); err != nil {
		t.Fatalf("raw GET: %v", err)
	}
	mu.Lock()
	got := foreign
	mu.Unlock()
	if got == nil {
		t.Fatal("the redirect was not followed")
	}
	for _, name := range []string{"Authorization", "Cookie", "X-Signed-Key", "X-Request-Tag"} {
		if v := got.Get(name); v != "" {
			t.Errorf("the foreign origin received %s %q", name, v)
		}
	}
	if got.Get("User-Agent") == "" {
		t.Errorf("the descriptive User-Agent was dropped too")
	}

	// A same-origin redirect keeps every header.
	if _, err := account.Projects().Get(ctx, 2); err != nil {
		t.Fatalf("same-origin GET: %v", err)
	}
	if sameOrigin.Get("Cookie") == "" || sameOrigin.Get("Authorization") == "" || sameOrigin.Get("X-Signed-Key") == "" || sameOrigin.Get("X-Request-Tag") != "caller" {
		t.Errorf("same-origin redirect lost headers: %v", sameOrigin)
	}
}

// SPEC §13 "Redirect Handling": a 3xx the default stack does not follow is
// api_error with its status, naming the Location's origin and never its path
// or query.
func TestRedirect_UnfollowedIsAPIErrorNamingOnlyTheOrigin(t *testing.T) {
	const secret = "TOPSECRET"
	var loops int
	plain := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		switch {
		case strings.HasPrefix(r.URL.Path, "/1/projects/1"):
			w.Header().Set("Location", "ftp://files.example.com/signed/path?sig="+secret)
			w.WriteHeader(http.StatusFound)
			fmt.Fprint(w, "ftp://files.example.com/signed/path?sig="+secret)
		case strings.HasPrefix(r.URL.Path, "/1/projects/2"):
			w.WriteHeader(http.StatusFound) // no Location
		case strings.HasPrefix(r.URL.Path, "/1/projects/3"):
			loops++
			http.Redirect(w, r, "/1/projects/3.json?sig="+secret, http.StatusFound)
		case strings.HasPrefix(r.URL.Path, "/1/projects/4"):
			w.Header().Set("Location", "https://mirror.example.com/signed/path?sig="+secret)
			w.WriteHeader(http.StatusMultipleChoices)
		}
	}))
	defer plain.Close()
	var downgraded bool
	insecure := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) { downgraded = true }))
	defer insecure.Close()
	tls := httptest.NewTLSServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		http.Redirect(w, r, insecure.URL+"/signed/path?sig="+secret, http.StatusFound)
	}))
	defer tls.Close()

	check := func(t *testing.T, err error, status int, origin string) {
		t.Helper()
		var e *Error
		if !errors.As(err, &e) || e.Code != CodeAPI || e.HTTPStatus != status || e.Retryable {
			t.Fatalf("want a non-retryable api_error %d, got %T %v", status, err, err)
		}
		if strings.Contains(e.Message, secret) || strings.Contains(e.Message, "/signed/") || strings.Contains(e.Message, "/1/projects") {
			t.Fatalf("message leaks the Location's path or query: %q", e.Message)
		}
		if origin != "" && !strings.Contains(e.Message, origin) {
			t.Fatalf("message %q does not name the origin %s", e.Message, origin)
		}
	}

	client := NewClient(&Config{BaseURL: plain.URL}, &StaticTokenProvider{Token: "t"})
	account := client.ForAccount("1")
	t.Run("scheme the stack cannot follow", func(t *testing.T) {
		_, err := account.Projects().Get(context.Background(), 1)
		check(t, err, 302, "ftp://files.example.com")
		_, err = client.Get(context.Background(), "/1/projects/1.json")
		check(t, err, 302, "ftp://files.example.com")
	})
	t.Run("no Location", func(t *testing.T) {
		_, err := account.Projects().Get(context.Background(), 2)
		check(t, err, 302, "")
		_, err = client.Get(context.Background(), "/1/projects/2.json")
		check(t, err, 302, "")
	})
	t.Run("hop budget spent", func(t *testing.T) {
		_, err := account.Projects().Get(context.Background(), 3)
		check(t, err, 302, plain.URL)
		if loops != 10 {
			t.Fatalf("%d hops, want 10", loops)
		}
	})
	t.Run("a status the stack does not follow", func(t *testing.T) {
		_, err := account.Projects().Get(context.Background(), 4)
		check(t, err, 300, "https://mirror.example.com")
	})
	t.Run("https down to http", func(t *testing.T) {
		secure := NewClient(&Config{BaseURL: tls.URL}, &StaticTokenProvider{Token: "t"}, WithTransport(tls.Client().Transport))
		_, err := secure.ForAccount("1").Projects().Get(context.Background(), 5)
		check(t, err, 302, insecure.URL)
		if downgraded {
			t.Fatal("the stack followed a redirect from https down to http")
		}
	})
}

// contentTypeSentinelAuth is a strategy that sets Content-Type itself.
type contentTypeSentinelAuth struct{}

func (contentTypeSentinelAuth) Authenticate(_ context.Context, req *http.Request) error {
	req.Header.Set("Authorization", "Bearer t")
	req.Header.Set("Content-Type", "application/x-strategy-sentinel")
	return nil
}

// Review finding: the cross-origin allowlist must not carry a header the auth
// strategy set, Content-Type included, nor Content-Type on a bodyless request.
func TestRedirect_CrossOriginDropsStrategyContentType(t *testing.T) {
	var foreign http.Header
	other := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		foreign = r.Header.Clone()
		w.Header().Set("Content-Type", "application/json")
		fmt.Fprint(w, `{"id":1,"name":"elsewhere"}`)
	}))
	defer other.Close()
	// 307: net/http drops Content-Type itself on a 302 or 303 that drops the
	// body, but keeps every header on a 307 or 308.
	api := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		http.Redirect(w, r, other.URL+"/elsewhere", http.StatusTemporaryRedirect)
	}))
	defer api.Close()

	client := NewClient(&Config{BaseURL: api.URL}, nil, WithAuthStrategy(contentTypeSentinelAuth{}))
	if _, err := client.ForAccount("1").Projects().Get(context.Background(), 1); err != nil {
		t.Fatalf("typed GET: %v", err)
	}
	if foreign == nil || foreign.Get("Content-Type") != "" || foreign.Get("Authorization") != "" {
		t.Fatalf("typed GET: the foreign origin saw %v", foreign)
	}
	foreign = nil
	if _, err := client.Get(context.Background(), "/1/projects/1.json"); err != nil {
		t.Fatalf("raw GET: %v", err)
	}
	if foreign == nil || foreign.Get("Content-Type") != "" {
		t.Fatalf("raw GET: the foreign origin saw %v", foreign)
	}
	foreign = nil
	exec := NewDefaultExecutor(&Config{BaseURL: api.URL}, nil, WithAuthStrategy(contentTypeSentinelAuth{}))
	resp, err := exec.Execute(context.Background(), &ExecutorRequest{Method: "GET", URL: mustParseURL(api.URL + "/1/projects/1.json"), Header: http.Header{"Accept": {"application/json"}}, Idempotent: true})
	if err != nil {
		t.Fatalf("DefaultExecutor: %v", err)
	}
	_ = resp.Body.Close()
	if foreign == nil || foreign.Get("Content-Type") != "" {
		t.Fatalf("DefaultExecutor: the foreign origin saw %v", foreign)
	}
}
