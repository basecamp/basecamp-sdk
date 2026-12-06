package oauth

import (
	"context"
	"errors"
	"fmt"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync/atomic"
	"testing"

	"github.com/basecamp/basecamp-sdk/go/pkg/basecamp"
)

const malformedLocationSecret = "SIGNEDSECRET"

// malformedRedirectServer answers every request with a 302 whose Location
// net/http cannot parse (a bad escape), echoed in the body.
func malformedRedirectServer(t *testing.T, tlsServer bool) (*httptest.Server, *atomic.Int64) {
	t.Helper()
	var hits atomic.Int64
	h := http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		hits.Add(1)
		loc := "https://elsewhere.example.com/%zz?sig=" + malformedLocationSecret
		w.Header().Set("Location", loc)
		w.WriteHeader(http.StatusFound)
		_, _ = w.Write([]byte(loc))
	})
	srv := httptest.NewServer(h)
	if tlsServer {
		srv.Close()
		srv = httptest.NewTLSServer(h)
	}
	t.Cleanup(srv.Close)
	return srv, &hits
}

// requireMalformedRedirectRefused: the 302 as api_error, sent once, with
// nothing of the Location anywhere in the error chain.
func requireMalformedRedirectRefused(t *testing.T, err error, hits *atomic.Int64) {
	t.Helper()
	var be *basecamp.Error
	if !errors.As(err, &be) || be.Code != basecamp.CodeAPI || be.HTTPStatus != http.StatusFound {
		t.Fatalf("want api_error 302, got %T %v", err, err)
	}
	for e := err; e != nil; e = errors.Unwrap(e) {
		text := e.Error() + fmt.Sprintf(" %+v", e)
		var sdk *basecamp.Error
		if errors.As(e, &sdk) {
			text += " " + sdk.Hint
		}
		if strings.Contains(text, malformedLocationSecret) {
			t.Fatalf("the error renders the Location: %q", text)
		}
	}
	if n := hits.Swap(0); n != 1 {
		t.Fatalf("%d requests, want 1", n)
	}
}

// net/http parses a redirect's Location before CheckRedirect runs, so a no-
// follow client still fails on one it cannot parse, quoting it and losing the
// status. The token endpoint's refusal is the typed 302 "not followed" (SPEC
// §16 "Token-Endpoint Transport Policy").
func TestExchanger_MalformedLocationIsRefusedByStatus(t *testing.T) {
	srv, hits := malformedRedirectServer(t, false)
	for name, e := range map[string]*Exchanger{
		"policy client":   NewExchanger(nil, WithExchangerPolicy(DefaultIssuerPolicy().AllowLoopback())),
		"injected client": NewExchanger(&http.Client{}),
	} {
		t.Run(name, func(t *testing.T) {
			_, err := e.Exchange(context.Background(), ExchangeRequest{
				TokenEndpoint: srv.URL, Code: "code", RedirectURI: "http://localhost/cb", ClientID: "id",
			})
			requireMalformedRedirectRefused(t, err, hits)
			if !strings.Contains(err.Error(), "not followed") {
				t.Fatalf("error %q does not say the redirect is not followed", err)
			}
			_, err = e.Refresh(context.Background(), RefreshRequest{TokenEndpoint: srv.URL, RefreshToken: "refresh"})
			requireMalformedRedirectRefused(t, err, hits)
		})
	}
}

func TestDiscover_MalformedLocationIsRefusedByStatus(t *testing.T) {
	srv, hits := malformedRedirectServer(t, false)
	_, err := NewDiscoverer(srv.Client()).Discover(context.Background(), srv.URL)
	requireMalformedRedirectRefused(t, err, hits)
}

func TestRequestDeviceAuthorization_MalformedLocationIsRefusedByStatus(t *testing.T) {
	srv, hits := malformedRedirectServer(t, true)
	_, err := RequestDeviceAuthorization(context.Background(), srv.URL, "basecamp-cli",
		WithDeviceHTTPClient(srv.Client()))
	requireMalformedRedirectRefused(t, err, hits)
}
