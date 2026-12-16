package oauth

import (
	"context"
	"net/http"
	"testing"
	"time"
)

// selfUnwrappingError unwraps to itself.
type selfUnwrappingError struct{}

func (e *selfUnwrappingError) Error() string { return "self-unwrapping transport failure" }
func (e *selfUnwrappingError) Unwrap() error { return e }

// TestDiscoverReturnsOnASelfUnwrappingTransportError pins that a caller's
// client failing with an error that unwraps to itself ends Discover with an
// error: the issuer-policy check read it with errors.Is, which never ends on
// one, and no context deadline interrupts that.
func TestDiscoverReturnsOnASelfUnwrappingTransportError(t *testing.T) {
	client := &http.Client{Transport: roundTripFunc(func(*http.Request) (*http.Response, error) {
		return nil, &selfUnwrappingError{}
	})}
	d := NewDiscoverer(client)
	done := make(chan error, 1)
	go func() {
		_, err := d.Discover(context.Background(), "https://launchpad.example")
		done <- err
	}()
	select {
	case err := <-done:
		if err == nil {
			t.Fatal("Discover succeeded on a failing transport")
		}
	case <-time.After(20 * time.Second):
		t.Fatal("Discover did not return")
	}
}
