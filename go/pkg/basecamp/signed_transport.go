package basecamp

import (
	"context"
	"net"
	"net/http"
	"time"
)

// newSignedTransport builds download hop 2's transport when the caller gave
// none: the SDK's default transport, less any TLS client certificate. That
// default clones http.DefaultTransport, so a process that configured a client
// certificate there for its own peers would otherwise present it to the
// storage host, a third party, and a client certificate is a credential
// (SPEC §14 "Two-Hop Algorithm": hop 2 is never authenticated). The clone's
// TLS config is its own, so the process default is left as it was.
//
// Its dial and TLS handshake bounds are pinned rather than inherited from
// whatever http.DefaultTransport holds (signed_stall.go has the values); a
// dialer installed there still routes hop 2, under the connect bound, and a
// DialTLSContext installed there is the process's own and is left as it is. It
// sets no ResponseHeaderTimeout: the stall watchdog bounds the wait for the
// answer and names the phase, and a transport timer would race it.
func newSignedTransport() http.RoundTripper {
	rt := newDefaultTransport()
	if t, ok := rt.(*http.Transport); ok {
		// A dialer the process installed on http.DefaultTransport (private
		// DNS, a tunnel) keeps routing hop 2; it is given the connect bound.
		// A legacy Dial installed there (with no DialContext) is the
		// process's own too and is left as it is, under the stall watchdog:
		// a DialContext set here would take precedence over it.
		if dial := t.DialContext; dial != nil {
			t.DialContext = func(ctx context.Context, network, addr string) (net.Conn, error) {
				ctx, cancel := context.WithTimeout(ctx, signedConnectTimeout)
				defer cancel()
				return dial(ctx, network, addr)
			}
		} else if t.Dial == nil {
			t.DialContext = (&net.Dialer{Timeout: signedConnectTimeout, KeepAlive: 30 * time.Second}).DialContext
		}
		t.TLSHandshakeTimeout = signedTLSHandshakeTimeout
		t.ResponseHeaderTimeout = 0
		if t.TLSClientConfig != nil {
			t.TLSClientConfig.Certificates = nil
			t.TLSClientConfig.GetClientCertificate = nil
			// A session resumed from a shared cache restores a client identity
			// an earlier handshake with the same host presented.
			t.TLSClientConfig.ClientSessionCache = nil
		}
	}
	return rt
}

// signedStallLimit is hop 2's stall bound: signedStallTimeout, or a test's
// shorter one.
func (c *Client) signedStallLimit() time.Duration {
	if c.signedStall > 0 {
		return c.signedStall
	}
	return signedStallTimeout
}
