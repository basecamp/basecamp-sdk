package basecamp

import (
	"context"
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/rand"
	"crypto/tls"
	"crypto/x509"
	"crypto/x509/pkix"
	"io"
	"math/big"
	"net/http"
	"net/http/httptest"
	"sync/atomic"
	"testing"
	"time"
)

// testClientCertificate is a throwaway self-signed client certificate.
func testClientCertificate(t *testing.T) tls.Certificate {
	t.Helper()
	key, err := ecdsa.GenerateKey(elliptic.P256(), rand.Reader)
	if err != nil {
		t.Fatal(err)
	}
	tmpl := &x509.Certificate{
		SerialNumber: big.NewInt(1),
		Subject:      pkix.Name{CommonName: "process-wide client identity"},
		NotBefore:    time.Now().Add(-time.Hour),
		NotAfter:     time.Now().Add(time.Hour),
		ExtKeyUsage:  []x509.ExtKeyUsage{x509.ExtKeyUsageClientAuth},
	}
	der, err := x509.CreateCertificate(rand.Reader, tmpl, tmpl, &key.PublicKey, key)
	if err != nil {
		t.Fatal(err)
	}
	return tls.Certificate{Certificate: [][]byte{der}, PrivateKey: key}
}

// Download hop 2 presents no TLS client certificate, whatever the process
// configured on http.DefaultTransport, which the SDK's own transport clones:
// the storage host is a third party, and a client certificate is a
// credential (SPEC §14 "Two-Hop Algorithm": hop 2 is never authenticated).
// Serial: it mutates the process-wide default transport, and restores it.
func TestDownload_SecondLegPresentsNoClientCertificate(t *testing.T) {
	cert := testClientCertificate(t)
	var presented, storageHits atomic.Int64
	storage := httptest.NewUnstartedServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		storageHits.Add(1)
		presented.Store(int64(len(r.TLS.PeerCertificates)))
		_, _ = io.WriteString(w, "file")
	}))
	storage.TLS = &tls.Config{ClientAuth: tls.RequestClientCert}
	storage.StartTLS()
	defer storage.Close()
	api := httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		http.Redirect(w, r, storage.URL+"/bucket/a.txt?sig=x", http.StatusFound)
	}))
	defer api.Close()

	dt, ok := http.DefaultTransport.(*http.Transport)
	if !ok {
		t.Skip("http.DefaultTransport is not an *http.Transport")
	}
	saved := dt.TLSClientConfig
	t.Cleanup(func() {
		dt.TLSClientConfig = saved
		dt.CloseIdleConnections()
	})
	roots := storage.Client().Transport.(*http.Transport).TLSClientConfig.RootCAs

	configs := map[string]*tls.Config{
		"Certificates": {RootCAs: roots, Certificates: []tls.Certificate{cert}},
		"GetClientCertificate": {RootCAs: roots, GetClientCertificate: func(*tls.CertificateRequestInfo) (*tls.Certificate, error) {
			return &cert, nil
		}},
	}
	for name, cfg := range configs {
		t.Run(name, func(t *testing.T) {
			dt.TLSClientConfig = cfg
			dt.CloseIdleConnections()

			// Control: a plain clone of the process default does present it,
			// so the assertion below can fail.
			control := &http.Client{Transport: dt.Clone()}
			req, err := http.NewRequestWithContext(context.Background(), http.MethodGet, storage.URL+"/control", nil)
			if err != nil {
				t.Fatal(err)
			}
			resp, err := control.Do(req)
			if err != nil {
				t.Fatal(err)
			}
			_ = resp.Body.Close()
			if presented.Load() != 1 {
				t.Fatalf("control: the storage host saw %d client certificates, want 1", presented.Load())
			}

			storageHits.Store(0)
			presented.Store(-1)
			client := NewClient(&Config{BaseURL: api.URL}, &StaticTokenProvider{Token: "t"})
			res, err := client.ForAccount("1").DownloadURL(context.Background(), api.URL+"/1/blobs/x/download/a.txt")
			if err != nil {
				t.Fatal(err)
			}
			body, _ := io.ReadAll(res.Body)
			_ = res.Body.Close()
			if string(body) != "file" || storageHits.Load() != 1 {
				t.Fatalf("hop 2 did not reach the storage host: body %q, %d requests", body, storageHits.Load())
			}
			if n := presented.Load(); n != 0 {
				t.Fatalf("hop 2 presented %d client certificates to the storage host", n)
			}
			if cfg.Certificates == nil && cfg.GetClientCertificate == nil {
				t.Fatal("building hop 2's transport mutated the process default")
			}
		})
	}
}

// A session resumed from a cache the process shares restores the client
// identity an earlier handshake presented, so hop 2 resumes none.
func TestNewSignedTransport_DropsTheSharedSessionCache(t *testing.T) {
	dt, ok := http.DefaultTransport.(*http.Transport)
	if !ok {
		t.Skip("http.DefaultTransport is not an *http.Transport")
	}
	saved := dt.TLSClientConfig
	t.Cleanup(func() { dt.TLSClientConfig = saved })
	cache := tls.NewLRUClientSessionCache(4)
	dt.TLSClientConfig = &tls.Config{ClientSessionCache: cache}

	signed, ok := newSignedTransport().(*http.Transport)
	if !ok {
		t.Fatalf("newSignedTransport returned %T", newSignedTransport())
	}
	if signed.TLSClientConfig.ClientSessionCache != nil {
		t.Fatal("hop 2 shares the process default's TLS session cache")
	}
	if dt.TLSClientConfig.ClientSessionCache != cache {
		t.Fatal("building hop 2's transport mutated the process default")
	}
}
