package basecamp

import (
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
// Everything else is inherited as the process set it: its dialer (private DNS,
// a tunnel, a legacy Dial), its DialTLSContext, its TLS handshake and response
// header timeouts, its HTTP/2 settings. Hop 2's bounds are not transport
// fields: the stall watchdog (signed_stall.go) runs from before the dial, so
// it bounds connecting (dial, TLS, a proxy's CONNECT) through the request's
// context whatever the transport's own fields say, and then the answer and the
// body. A transport bound the process set that lapses first is reported as a
// timeout in the phase it cut.
func newSignedTransport() http.RoundTripper {
	rt := newDefaultTransport()
	if t, ok := rt.(*http.Transport); ok && t.TLSClientConfig != nil {
		t.TLSClientConfig.Certificates = nil
		t.TLSClientConfig.GetClientCertificate = nil
		// A session resumed from a shared cache restores a client identity
		// an earlier handshake with the same host presented.
		t.TLSClientConfig.ClientSessionCache = nil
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
