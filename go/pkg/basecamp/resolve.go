package basecamp

import (
	"errors"
	"fmt"
	"net/url"
	"strconv"
	"strings"
	"time"

	"github.com/basecamp/basecamp-sdk/go/pkg/basecamp/internal/devhosts"
)

// URL resolution (SPEC §25).
//
// ResolveURL answers one question about a Basecamp URL from outside the
// program (a tapped deep link, a push notification's target, an app_url): which
// modeled read does it address? It is offline and never guesses. The paths it
// knows come from the generated route table (resource_routes_gen.go, emitted
// from the spec's @basecampResourceRoute traits); this file is only the
// matching algorithm. It sends nothing, reads nothing and calls no hook.

// ResourceKind names a resource the resolver can address, one per read
// operation. The constants are generated (ResourceKindTodo, ...).
type ResourceKind string

// ResolveOutcome says what a URL turned out to be.
type ResolveOutcome string

const (
	// ResolvedResource: the URL addresses a modeled read; Resource names it.
	ResolvedResource ResolveOutcome = "resource"
	// ResolvedOtherAccount: an address in another account; AccountID names it.
	ResolvedOtherAccount ResolveOutcome = "other_account"
	// ResolvedUnrecognized: this client's Basecamp, but no modeled read.
	// AccountID is set when the path named this client's account.
	ResolvedUnrecognized ResolveOutcome = "unrecognized"
	// ResolvedForeign: not one of this client's Basecamp origins.
	ResolvedForeign ResolveOutcome = "foreign"
	// ResolvedInvalid: not a URL the resolver will read.
	ResolvedInvalid ResolveOutcome = "invalid"
)

// ResolvedURL is the result of ResolveURL. Every outcome is a value; only a
// malformed WithOrigins argument is an error.
type ResolvedURL struct {
	Outcome ResolveOutcome `json:"outcome"`
	// AccountID is the account the path names, as bc3 writes it in a path:
	// its decimal id, zero-padded to seven digits. Set for ResolvedResource and ResolvedOtherAccount, and for
	// ResolvedUnrecognized when the path named this client's account.
	AccountID string `json:"account_id,omitempty"`
	// Resource is set for ResolvedResource only.
	Resource *ResourceRef `json:"resource,omitempty"`
}

// ResourceRef names a modeled read and the ids it takes. It is the address the
// URL spells, not a promise that the record exists: the read finds out.
type ResourceRef struct {
	Kind ResourceKind `json:"kind"`
	// Operation is the generated operation id, e.g. "GetTodo".
	Operation string `json:"operation"`
	// BucketID is the project the URL is scoped by ({bucketId}); nil when the
	// URL names none. A Project's own id is its projectId param.
	BucketID *int64 `json:"bucket_id,omitempty"`
	// Params are the operation's path labels other than accountId, in the
	// operation's order, named as the operation names them.
	Params []ResourceParam `json:"params"`
	// Anchor is the recording the page was opened scrolled to
	// ("#__recording_<id>"): an unverified focus id of unknown kind, which
	// GetRecording reads. Nil when the URL has none.
	Anchor *int64 `json:"anchor,omitempty"`
	// HasUnappliedQuery is true when the URL carried a non-empty query and
	// the read is one a query may filter or page (an account page or a
	// listing): the result names the read unfiltered, so a caller that
	// cannot apply the query itself should open the URL instead (SPEC §25
	// "Unapplied queries"). The query is never copied into the result.
	HasUnappliedQuery bool `json:"has_unapplied_query,omitempty"`
}

// ResourceParam is one label of a ResourceRef: an integer id, or for the date
// label of GetScheduleEntryOccurrence a calendar date written YYYY-MM-DD.
type ResourceParam struct {
	Name string `json:"name"`
	ID   int64  `json:"id,omitempty"`
	Date string `json:"date,omitempty"`
}

// ID returns the integer label name, and whether the reference has it.
func (r *ResourceRef) ID(name string) (int64, bool) {
	for _, p := range r.Params {
		if p.Name == name && p.Date == "" {
			return p.ID, true
		}
	}
	return 0, false
}

// Date returns the date label name (YYYY-MM-DD), and whether the reference
// has it.
func (r *ResourceRef) Date(name string) (string, bool) {
	for _, p := range r.Params {
		if p.Name == name && p.Date != "" {
			return p.Date, true
		}
	}
	return "", false
}

// ResolveOption configures one ResolveURL call.
type ResolveOption func(*resolveOptions)

type resolveOptions struct {
	origins []string
}

// WithOrigins adds origins whose URLs count as this client's Basecamp for this
// call, beyond the base URL's origin family and the client's WithWebOrigins.
// Each must be a scheme and an authority with no path, and use https unless its
// host may use plain http under the client's configuration.
func WithOrigins(origins ...string) ResolveOption {
	return func(o *resolveOptions) { o.origins = append(o.origins, origins...) }
}

// maxResolvedID is 2^53 - 1, the largest id every SDK's generated reads take
// without rounding (SPEC §25 "Result").
const maxResolvedID = 1<<53 - 1

type resourceLabel struct {
	name string
	date bool
}

type resourceRoute struct {
	kind      ResourceKind
	operation string
	labels    []resourceLabel
	paths     []string
	// queryFilters: a query on the URL may change what the read returns.
	queryFilters bool
}

// ResolveURL resolves rawURL to the modeled read it addresses, by SPEC §25's
// algorithm. The error is non-nil only for a malformed WithOrigins origin.
func (ac *AccountClient) ResolveURL(rawURL string, opts ...ResolveOption) (ResolvedURL, error) {
	var o resolveOptions
	for _, opt := range opts {
		opt(&o)
	}
	accepted, err := ac.acceptedOrigins(o.origins)
	if err != nil {
		return ResolvedURL{}, err
	}
	return resolveRaw(rawURL, accepted, ac.accountID), nil
}

// acceptedOrigins is SPEC §25 acceptedOrigins: the base URL's origin, its
// origin family, the client's web origins, and the caller's origins, each
// validated.
func (ac *AccountClient) acceptedOrigins(extra []string) (map[string]bool, error) {
	accepted := map[string]bool{}
	if ac.parent.webOrigins != nil {
		for _, origin := range *ac.parent.webOrigins {
			accepted[origin] = true
		}
	}
	if origin, ok := baseOrigin(ac.parent.cfg.BaseURL); ok {
		accepted[origin] = true
		for _, family := range resourceOriginFamilies {
			if containsOrigin(family, origin) {
				for _, member := range family {
					u, _ := url.Parse(member)
					accepted[originKey(u.Scheme, u.Hostname(), u.Port())] = true
				}
			}
		}
	}
	for _, raw := range extra {
		origin, err := exactOrigin(raw, ac.parent.devHosts)
		if err != nil {
			return nil, ErrUsage("resolver origin refused: " + err.Error())
		}
		accepted[origin] = true
	}
	return accepted, nil
}

// exactOrigin reads one listed origin (SPEC §25 acceptedOrigins step 3): a
// scheme and an authority with no path but a lone "/", on https unless dev or
// localhost lets its host use plain http. The error names the rule broken,
// never the entry.
func exactOrigin(raw string, dev *devhosts.Set) (string, error) {
	origin, refusal := checkWebOrigin(raw, dev)
	if refusal != nil {
		return "", errors.New(refusal.Reason)
	}
	return origin, nil
}

// checkWebOrigin is the one origin rule behind exactOrigin, NewClient's
// WithWebOrigins check and CheckWebOrigin: the origin's key, or the refusal.
func checkWebOrigin(raw string, dev *devhosts.Set) (string, *ConfigRefusal) {
	scheme, host, port, rest, ok := splitAuthority(raw)
	if !ok || (rest != "" && rest != "/") || hasForbiddenByte(raw) {
		return "", &ConfigRefusal{Entry: raw, Reason: "it is not a scheme and authority with no path"}
	}
	if !strings.EqualFold(scheme, "https") && !permitsCleartext(raw, dev) {
		return "", &ConfigRefusal{Entry: raw, Reason: "plain http is allowed only for localhost and development hosts"}
	}
	return originKey(scheme, host, port), nil
}

// baseOrigin reads the configured base URL's origin by SPEC §25 "Which
// configuration it reads": its authority (up to the first /, ? or #) with
// any userinfo dropped through the last @, the host by step 1b's grammar as
// written, and the port as a decimal number of any width. An authority with a
// forbidden byte, a host outside the grammar or a port out of range gives no
// origin, so the base URL then contributes nothing. The path is not read.
func baseOrigin(raw string) (string, bool) {
	lower := strings.ToLower(raw)
	var scheme, rest string
	switch {
	case strings.HasPrefix(lower, "https://"):
		scheme, rest = "https", raw[len("https://"):]
	case strings.HasPrefix(lower, "http://"):
		scheme, rest = "http", raw[len("http://"):]
	default:
		return "", false
	}
	authority := rest
	if i := strings.IndexAny(rest, "/?#"); i >= 0 {
		authority = rest[:i]
	}
	if hasForbiddenByte(authority) {
		return "", false
	}
	if i := strings.LastIndexByte(authority, '@'); i >= 0 {
		authority = authority[i+1:]
	}
	host, port := authority, ""
	if i := strings.IndexByte(authority, ':'); i >= 0 {
		host, port = authority[:i], strings.TrimLeft(authority[i+1:], "0")
		if !allDigits(authority[i+1:]) || len(port) > 5 {
			return "", false
		}
		if n, _ := strconv.Atoi(port); n < 1 || n > 65535 {
			return "", false
		}
	}
	if !validHost(host) {
		return "", false
	}
	return originKey(scheme, host, port), true
}

func containsOrigin(family []string, origin string) bool {
	for _, member := range family {
		u, err := url.Parse(member)
		if err == nil && originKey(u.Scheme, u.Hostname(), u.Port()) == origin {
			return true
		}
	}
	return false
}

// originKey is an origin with its scheme and host lowercased and its port
// always written.
func originKey(scheme, host, port string) string {
	scheme = strings.ToLower(scheme)
	if port == "" {
		port = map[string]string{"https": "443", "http": "80"}[scheme]
	}
	if n, err := strconv.Atoi(port); err == nil {
		port = strconv.Itoa(n)
	}
	return scheme + "://" + strings.ToLower(host) + ":" + port
}

func hasForbiddenByte(s string) bool {
	for i := 0; i < len(s); i++ {
		if b := s[i]; b <= 0x20 || b >= 0x7f || b == '\\' {
			return true
		}
	}
	return false
}

// splitAuthority is step 1b: the scheme, the host and optional port of a
// string as written, and what follows the authority.
func splitAuthority(s string) (scheme, host, port, rest string, ok bool) {
	lower := strings.ToLower(s)
	switch {
	case strings.HasPrefix(lower, "https://"):
		scheme, rest = "https", s[len("https://"):]
	case strings.HasPrefix(lower, "http://"):
		scheme, rest = "http", s[len("http://"):]
	default:
		return "", "", "", "", false
	}
	authority := rest
	if i := strings.IndexAny(rest, "/?#"); i >= 0 {
		authority, rest = rest[:i], rest[i:]
	} else {
		rest = ""
	}
	host = authority
	if i := strings.IndexByte(authority, ':'); i >= 0 {
		host, port = authority[:i], authority[i+1:]
		if !validPort(port) {
			return "", "", "", "", false
		}
	}
	if !validHost(host) {
		return "", "", "", "", false
	}
	return scheme, host, port, rest, true
}

func validPort(p string) bool {
	if len(p) == 0 || len(p) > 5 || !allDigits(p) {
		return false
	}
	n, _ := strconv.Atoi(p)
	return n >= 1 && n <= 65535
}

func validHost(h string) bool {
	if h == "" {
		return false
	}
	for _, label := range strings.Split(h, ".") {
		if label == "" || label[0] == '-' || label[len(label)-1] == '-' {
			return false
		}
		for i := 0; i < len(label); i++ {
			if !isLDH(label[i]) {
				return false
			}
		}
	}
	return true
}

// isLDH reports an ASCII letter, digit or hyphen.
func isLDH(c byte) bool {
	return c >= 'a' && c <= 'z' || c >= 'A' && c <= 'Z' || c >= '0' && c <= '9' || c == '-'
}

// resolveRaw is SPEC §25 steps 1 to 8.
func resolveRaw(raw string, accepted map[string]bool, accountID string) ResolvedURL {
	invalid := ResolvedURL{Outcome: ResolvedInvalid}

	// Step 1.
	if hasForbiddenByte(raw) {
		return invalid
	}
	scheme, host, port, rest, ok := splitAuthority(raw)
	if !ok {
		return invalid
	}
	path, fragment, query := rest, "", ""
	if i := strings.IndexByte(path, '#'); i >= 0 {
		path, fragment = path[:i], path[i+1:]
	}
	if i := strings.IndexByte(path, '?'); i >= 0 {
		path, query = path[:i], path[i+1:]
	}
	for i := 0; i < len(path); i++ {
		if path[i] == '%' && (i+2 >= len(path) || !isHex(path[i+1]) || !isHex(path[i+2])) {
			return invalid
		}
	}

	// Step 2.
	if !accepted[originKey(scheme, host, port)] {
		return ResolvedURL{Outcome: ResolvedForeign}
	}

	// Step 3.
	if path == "" || path == "/" {
		return ResolvedURL{Outcome: ResolvedUnrecognized}
	}
	path = strings.TrimSuffix(path, "/")
	segments := strings.Split(path[1:], "/")
	for _, seg := range segments {
		lower := strings.ToLower(seg)
		dots := strings.ReplaceAll(lower, "%2e", ".")
		if seg == "" || dots == "." || dots == ".." || strings.Contains(lower, "%2f") || strings.Contains(lower, "%5c") {
			return invalid
		}
	}

	// Step 4.
	slug := segments[0]
	if len(slug) < 7 || !allDigits(slug) {
		return ResolvedURL{Outcome: ResolvedUnrecognized}
	}
	account := strings.TrimLeft(slug, "0")
	if account == "" {
		return ResolvedURL{Outcome: ResolvedUnrecognized}
	}
	same := account == strings.TrimLeft(accountID, "0")
	// The id as bc3 writes it in a path, padded to seven digits (AccountSlug's
	// "%07d"), so a client built from it addresses the same account.
	if len(account) < 7 {
		account = strings.Repeat("0", 7-len(account)) + account
	}
	if !same {
		return ResolvedURL{Outcome: ResolvedOtherAccount, AccountID: account}
	}

	// Step 5.
	rest2 := segments[1:]
	hasJSON := false
	if n := len(rest2); n > 0 && strings.HasSuffix(rest2[n-1], ".json") {
		rest2 = append(append([]string(nil), rest2[:n-1]...), strings.TrimSuffix(rest2[n-1], ".json"))
		hasJSON = true
	}

	// Step 6.
	for i := range resourceRoutes {
		route := &resourceRoutes[i]
		for _, pattern := range route.paths {
			values, ok := matchResourcePath(pattern, rest2, hasJSON, route.labels)
			if !ok {
				continue
			}
			// Params is never nil: a singleton (GetMyNote) has none, and
			// serializes as [] like every other SDK's, not null.
			ref := &ResourceRef{Kind: route.kind, Operation: route.operation, Params: []ResourceParam{}}
			for _, l := range route.labels {
				ref.Params = append(ref.Params, *values[l.name])
			}
			if b, ok := values["bucketId"]; ok {
				ref.BucketID = &b.ID
			}
			// Step 7. A fragment directive (":~:text=…") is not part of the
			// anchor; browsers append it and strip it again.
			anchor, _, _ := strings.Cut(fragment, ":~:")
			if digits, ok := strings.CutPrefix(anchor, "__recording_"); ok {
				if id, ok := parseResolvedID(digits); ok {
					ref.Anchor = &id
				}
			}
			// Step 8. The query is never applied; say so where it may
			// have filtered the read.
			ref.HasUnappliedQuery = route.queryFilters && query != ""
			return ResolvedURL{Outcome: ResolvedResource, AccountID: account, Resource: ref}
		}
	}
	return ResolvedURL{Outcome: ResolvedUnrecognized, AccountID: account}
}

// matchResourcePath matches segments against one table path (step 6),
// returning each label's value by name.
func matchResourcePath(pattern string, segments []string, hasJSON bool, labels []resourceLabel) (map[string]*ResourceParam, bool) {
	parts := strings.Split(pattern, "/")
	if len(parts) != len(segments) || (hasJSON && strings.Contains(pattern, "@")) {
		return nil, false
	}
	isDate := map[string]bool{}
	for _, l := range labels {
		isDate[l.name] = l.date
	}
	values := map[string]*ResourceParam{}
	bind := func(name, seg string) bool {
		if isDate[name] {
			d, ok := parseResolvedDate(seg)
			values[name] = &ResourceParam{Name: name, Date: d}
			return ok
		}
		id, ok := parseResolvedID(seg)
		values[name] = &ResourceParam{Name: name, ID: id}
		return ok
	}
	for i, part := range parts {
		seg := segments[i]
		switch {
		case !strings.HasPrefix(part, "{"):
			if part != seg {
				return nil, false
			}
		case strings.Contains(part, "@"):
			left, right, _ := strings.Cut(part, "@")
			a, b, found := strings.Cut(seg, "@")
			if !found || strings.Contains(b, "@") || !bind(left[1:len(left)-1], a) || !bind(right[1:len(right)-1], b) {
				return nil, false
			}
		default:
			if !bind(part[1:len(part)-1], seg) {
				return nil, false
			}
		}
	}
	return values, true
}

// parseResolvedID reads an integer label: ASCII digits, no leading zero, 1 to
// 2^53 - 1.
func parseResolvedID(s string) (int64, bool) {
	if s == "" || len(s) > 16 || s[0] == '0' || !allDigits(s) {
		return 0, false
	}
	n, err := strconv.ParseInt(s, 10, 64)
	if err != nil || n > maxResolvedID {
		return 0, false
	}
	return n, true
}

// parseResolvedDate reads the date label: YYYYMMDD or YYYY-MM-DD naming a real
// proleptic Gregorian date in years 0001 to 9999, returned as YYYY-MM-DD.
func parseResolvedDate(s string) (string, bool) {
	var y, m, d string
	switch {
	case len(s) == 8 && allDigits(s):
		y, m, d = s[0:4], s[4:6], s[6:8]
	case len(s) == 10 && s[4] == '-' && s[7] == '-' && allDigits(s[0:4]+s[5:7]+s[8:10]):
		y, m, d = s[0:4], s[5:7], s[8:10]
	default:
		return "", false
	}
	yy, _ := strconv.Atoi(y)
	mm, _ := strconv.Atoi(m)
	dd, _ := strconv.Atoi(d)
	if yy < 1 {
		return "", false
	}
	t := time.Date(yy, time.Month(mm), dd, 0, 0, 0, 0, time.UTC)
	if t.Year() != yy || int(t.Month()) != mm || t.Day() != dd {
		return "", false
	}
	return fmt.Sprintf("%04d-%02d-%02d", yy, mm, dd), true
}
