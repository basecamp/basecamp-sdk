// Package projectiontest is the table of errors the SDK's shipped observers
// must record without their text: SlogHooks and the WithLogger debug lines
// (package basecamp's tests) and the otel package's spans run the same cases.
// Tests alone import it.
package projectiontest

import (
	"context"
	"errors"
	"fmt"
	"net/http"
	"net/url"
	"testing"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/basecamp"
)

// asOnlyError exposes a *url.Error through As alone, and names its URL.
type asOnlyError struct{ target *url.Error }

func (e *asOnlyError) Error() string { return "request to " + e.target.URL + " failed" }

func (e *asOnlyError) As(target any) bool {
	if p, ok := target.(**url.Error); ok {
		*p = e.target
		return true
	}
	return false
}

// selfUnwrapError unwraps to itself: errors.Is and errors.As never return on it.
type selfUnwrapError struct{ text string }

func (e *selfUnwrapError) Error() string { return e.text }

func (e *selfUnwrapError) Unwrap() error { return e }

// CaseTransport fails every request with err, sending nothing.
type CaseTransport struct{ Err error }

func (t CaseTransport) RoundTrip(*http.Request) (*http.Response, error) { return nil, t.Err }

// FailingTokenProvider fails every token read with err, as an AuthManager
// whose refresh POST failed does (ErrNetwork over the transport's error).
type FailingTokenProvider struct{ Err error }

func (p FailingTokenProvider) AccessToken(context.Context) (string, error) { return "", p.Err }

// FinishesWithin runs f and fails the test if it has not returned within a
// few seconds: logging an error of any shape ends.
func FinishesWithin(t *testing.T, what string, f func()) {
	t.Helper()
	done := make(chan struct{})
	go func() {
		defer close(done)
		f()
	}()
	select {
	case <-done:
	case <-time.After(5 * time.Second):
		t.Fatalf("%s did not return", what)
	}
}

// Origin is the API origin every case's request goes to.
const Origin = "https://3.basecampapi.com"

// The request every case is about: a signed global id in the path and a
// value in the query, both secret.
const (
	ProbePath  = "/my/unreads/BAh7SECRET-sgid--abc"
	ProbeQuery = "?cursor=SECRET_Q&page=2"
	ProbeURL   = Origin + "/999" + ProbePath + ProbeQuery
)

// Cases are errors of every shape the shipped observers must record
// without their text. Each one's text carries "SECRET"; none may be recorded.
func Cases() map[string]error {
	urlErr := func(rawURL string) *url.Error {
		return &url.Error{Op: "Get", URL: rawURL, Err: errors.New("connection reset")}
	}
	nested := func() error {
		err := errors.New("connection reset")
		for i := range 30 {
			err = &url.Error{Op: "Get", URL: fmt.Sprintf("%s/999/my/unreads/BAh7SECRET_%d", Origin, i), Err: err}
		}
		return err
	}
	selfReferential := func() error {
		target := &url.Error{Op: "Get", URL: ProbeURL}
		loop := &asOnlyError{target: target}
		target.Err = loop
		return loop
	}
	return map[string]error{
		"*url.Error":                  urlErr(ProbeURL),
		"nested *url.Errors":          nested(),
		"joined":                      errors.Join(urlErr(ProbeURL), urlErr(Origin+"/999/my/bookmarks/BAh7SECRET-other")),
		"joined by %w twice":          fmt.Errorf("read: %w; %w", urlErr(ProbeURL), urlErr(Origin+"/999/my/bookmarks/BAh7SECRET-other")),
		"As-only *url.Error":          &asOnlyError{target: urlErr(ProbeURL)},
		"As-only, joined":             errors.Join(errors.New("first"), &asOnlyError{target: urlErr(ProbeURL)}),
		"self-referential through As": selfReferential(),
		"self-referential Unwrap":     &selfUnwrapError{text: "read BAh7SECRET-sgid failed"},
		"double-quoted query":         urlErr(Origin + `/999/my/readings.json?cursor="SECRET_Q"`),
		"apostrophe query":            urlErr(Origin + `/999/my/readings.json?cursor='SECRET_Q'`),
		"value in another spelling":   errors.New("cursor SECRET%20token rejected"),
		"value named outside a URL":   errors.New("token SECRET-mail expired"),
		"sgid in a direct upload":     urlErr(Origin + "/999/attachments/direct_uploads/BAh7SECRET-upload"),
		"network error":               basecamp.ErrNetwork(urlErr(ProbeURL)),
	}
}
