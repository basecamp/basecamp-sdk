package basecamp

import "net/http"

// newSignedTransport builds download hop 2's transport when the caller gave
// none: the SDK's default transport, less any TLS client certificate. That
// default clones http.DefaultTransport, so a process that configured a client
// certificate there for its own peers would otherwise present it to the
// storage host, a third party, and a client certificate is a credential
// (SPEC §14 "Two-Hop Algorithm": hop 2 is never authenticated). The clone's
// TLS config is its own, so the process default is left as it was.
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
