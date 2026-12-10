package basecamp

import (
	"context"
	"fmt"
	"io"
	"net/http"
	"net/url"
	"time"
)

// DownloadLocation is the temporary storage address Basecamp authorized for a
// file. URL is a bearer credential: anyone holding it can download the file
// until it expires. Do not log it or retain it as a permanent file address.
// Basecamp determines its lifetime; no expiry is inferred from an opaque URL.
type DownloadLocation struct {
	URL      string `json:"url"`
	Filename string `json:"filename"`
}

// ResolveDownloadURL resolves an API-routable file download URL to the
// temporary, unauthenticated storage URL Basecamp returns in its redirect.
// It uses DownloadURL's authenticated-hop transport, retries and hooks, but
// never requests the storage URL or reads the file. A recipient can fetch the
// returned URL directly without Basecamp credentials or the API redirect.
// Fetch it promptly: the storage address expires, and is not a permalink.
//
// A server that serves the file directly (such as local Basecamp using disk
// storage) has no signed URL to hand off and returns a usage error instead.
// Use DownloadURL to read such a file. No file-size limit applies to resolving.
func (ac *AccountClient) ResolveDownloadURL(ctx context.Context, rawURL string) (result *DownloadLocation, err error) {
	u, parseErr := url.Parse(rawURL)
	if parseErr != nil || !u.IsAbs() || u.Host == "" || (u.Scheme != "http" && u.Scheme != "https") {
		return nil, ErrUsage("download URL must be an absolute http or https URL")
	}
	op := OperationInfo{Service: "Account", Operation: "ResolveDownloadURL", ResourceType: "download", IsMutation: false}
	if gater, ok := ac.parent.hooks.(GatingHooks); ok {
		if ctx, err = gater.OnOperationGate(ctx, op); err != nil {
			return nil, err
		}
	}
	start := time.Now()
	ctx = ac.parent.hooks.OnOperationStart(ctx, op)
	defer func() { ac.parent.hooks.OnOperationEnd(ctx, op, err, time.Since(start)) }()

	hop, err := ac.parent.requestAPIDownload(ctx, rawURL)
	if err != nil {
		return nil, err
	}
	response := hop.Response
	defer response.Body.Close()

	switch {
	case isRedirectStatus(response.StatusCode):
		base, _ := url.Parse(hop.requestURL) // already validated by requestAPIDownload
		location, parseErr := url.Parse(response.Header.Get("Location"))
		if parseErr != nil || response.Header.Get("Location") == "" {
			return nil, ErrAPI(response.StatusCode, "download redirect has no usable storage URL")
		}
		target := base.ResolveReference(location)
		if target.Host == "" || target.User != nil || (target.Scheme != "http" && target.Scheme != "https") ||
			(target.Scheme == "http" && (base.Scheme == "https" || !permitsCleartext(target.String(), ac.parent.devHosts))) {
			// Neither the parser's error nor the URL may reach an error: a
			// storage URL can carry a credential in its path as well as query.
			return nil, ErrAPI(response.StatusCode, "download redirect has no secure storage URL")
		}
		return &DownloadLocation{URL: target.String(), Filename: filenameFromURL(rawURL)}, nil
	case response.StatusCode >= 200 && response.StatusCode < 300:
		return nil, ErrUsageHint("this server serves the file directly; no temporary download URL is available",
			"Use DownloadURL to stream the file instead")
	default:
		body, _ := io.ReadAll(io.LimitReader(response.Body, maxErrorMessageLen*2))
		if response.StatusCode == http.StatusInternalServerError {
			return nil, ErrAPI(response.StatusCode, fmt.Sprintf("Server error (%d)", response.StatusCode))
		}
		return nil, checkResponse(response, body)
	}
}
