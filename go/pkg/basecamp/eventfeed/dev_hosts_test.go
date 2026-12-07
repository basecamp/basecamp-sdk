package eventfeed

import (
	"errors"
	"strings"
	"testing"

	"github.com/basecamp/basecamp-sdk/go/pkg/basecamp"
	"github.com/basecamp/basecamp-sdk/go/pkg/basecamp/internal/devhosts"
)

func mustDevHosts(t *testing.T, hosts ...string) *devhosts.Set {
	t.Helper()
	s, err := devhosts.Parse(hosts)
	if err != nil {
		t.Fatal(err)
	}
	return s
}

func TestCheckCableURL_DevelopmentHosts(t *testing.T) {
	dev := mustDevHosts(t, "cable.dev.test")
	for _, u := range []string{"ws://cable.dev.test:3001/cable?ticket=t", "ws://CABLE.Dev.Test/cable", "ws://localhost/cable"} {
		if err := checkCableURL(u, dev); err != nil {
			t.Errorf("checkCableURL(%q) = %v, want nil", u, err)
		}
	}
	for _, u := range []string{"ws://x.cable.dev.test/cable", "ws://other.test/cable", "ws://cable.dev.test@evil.test/cable"} {
		if err := checkCableURL(u, dev); err == nil || err.Kind != DialPolicy {
			t.Errorf("checkCableURL(%q) = %v, want a policy refusal", u, err)
		}
	}
	if err := checkCableURL("ws://cable.dev.test/cable", nil); err == nil {
		t.Error("ws:// to an unlisted host accepted with no development hosts")
	}
}

func TestCheckOriginScheme_DevelopmentHosts(t *testing.T) {
	dev := mustDevHosts(t, "3.basecamp.10.0.1.1.nip.io")
	if err := checkOriginScheme("http://3.basecamp.10.0.1.1.nip.io:3001", dev); err != nil {
		t.Errorf("listed http origin refused: %v", err)
	}
	for _, o := range []string{"http://storage.3.basecamp.10.0.1.1.nip.io:3001", "http://other.test"} {
		if err := checkOriginScheme(o, dev); err == nil {
			t.Errorf("checkOriginScheme(%q) = nil, want usage", o)
		}
	}
}

func TestNew_DevelopmentHosts(t *testing.T) {
	live, err := NewLive(&basecamp.Config{BaseURL: "https://3.basecampapi.com"}, &basecamp.StaticTokenProvider{Token: "t"}, "1", AccountLane)
	if err != nil {
		t.Fatal(err)
	}
	minter, polls := live.Minter(), live.Polls()
	c, err := New("http://dev.test:3001", "1", minter, polls, WithDevelopmentHosts("Dev.Test"))
	if err != nil {
		t.Fatalf("New with a listed http origin: %v", err)
	}
	wst, ok := c.cfg.transport.(*WebSocketTransport)
	if !ok || !wst.devHosts.Contains("dev.test") {
		t.Error("the default transport does not carry the development hosts")
	}
	if _, err := New("http://dev.test:3001", "1", minter, polls); !isUsage(err) {
		t.Errorf("New with an unlisted http origin: err = %v, want usage", err)
	}
	if _, err := New("https://dev.test", "1", minter, polls, WithDevelopmentHosts("dev.test:3001")); !isUsage(err) {
		t.Errorf("New with a malformed development host: err = %v, want usage", err)
	}
}

func TestNewLive_DevelopmentHosts(t *testing.T) {
	tokens := &basecamp.StaticTokenProvider{Token: "t"}
	live, err := NewLive(&basecamp.Config{BaseURL: "http://3.basecamp.10.0.1.1.nip.io:3001"}, tokens, "1", AccountLane,
		basecamp.WithDevelopmentHTTPHosts("3.basecamp.10.0.1.1.nip.io", "cable.dev.test"))
	if err != nil {
		t.Fatalf("NewLive with a listed http base: %v", err)
	}
	c, err := live.Connect()
	if err != nil {
		t.Fatalf("Connect: %v", err)
	}
	if !c.cfg.devHosts.Contains("cable.dev.test") || !c.cfg.devHosts.Contains("3.basecamp.10.0.1.1.nip.io") {
		t.Errorf("Connect did not pass the client's development hosts: %v", c.cfg.devHosts.Hosts())
	}

	// Unlisted: still a usage error, not NewClient's panic.
	_, err = NewLive(&basecamp.Config{BaseURL: "http://other.test:3001"}, tokens, "1", AccountLane,
		basecamp.WithDevelopmentHTTPHosts("3.basecamp.10.0.1.1.nip.io"))
	if !isUsage(err) || !strings.Contains(err.Error(), "must use https") {
		t.Errorf("NewLive with an unlisted http base: err = %v, want the https usage error", err)
	}
	_, err = NewLive(&basecamp.Config{BaseURL: "http://other.test:3001"}, tokens, "1", AccountLane)
	if !isUsage(err) {
		t.Errorf("NewLive with an http base and no hosts: err = %v, want usage", err)
	}
}

func isUsage(err error) bool {
	var te *TerminalError
	return err != nil && errors.As(err, &te) && te.Reason == ReasonUsage
}
