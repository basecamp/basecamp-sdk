// Package projection is what the SDK's shipped observers (SlogHooks, the
// WithLogger debug lines, and the otel package's spans) record of a request
// URL and an error in place of the values themselves: a URL's route, and an
// error's type, kind, code and status, never its text.
//
// The basecamp package registers its route table and its own error types
// (Register) when it initializes; any package that imports basecamp, as the
// otel package does, sees them registered. Unregistered, a URL projects to its
// origin alone and an error carries no code or status.
package projection

import (
	"context"
	"encoding/json"
	"fmt"
	"net/url"
	"strings"
	"sync"
)

// Inspector reports what one error of a chain says in the SDK's own terms:
// its SDK error code (only one of the SDK's codes, never a caller's string),
// the HTTP status it carries, and whether it is one of the SDK's timeout
// sentinels. It is asked of each node of a bounded walk and must not walk
// the chain itself.
type Inspector func(err error) (code string, status int, timeout bool)

var (
	routeTable []byte
	inspect    Inspector
)

// Register sets the route table (url-routes.json) whose literal segments URL
// may print, and the Inspector Describe asks of each error. The basecamp
// package calls it once, from init.
func Register(table []byte, inspector Inspector) {
	routeTable = table
	inspect = inspector
}

// URL is a request URL as the shipped observers record it: its origin, then
// its path as a route. A path segment that, less a trailing ".json", is a
// literal segment of some route in the route table is kept; any other is "*",
// keeping a ".json" suffix: /999/buckets/1/todos/2.json is
// /*/buckets/*/todos/*.json, and /999/my/unreads/<sgid> is /*/my/unreads/*.
// A segment the caller or the server supplied (an account, an id, a signed
// global id) never appears, nor do the user info, query and fragment. With
// no route table to read, only the origin.
func URL(rawURL string) string {
	u, err := url.Parse(rawURL)
	if err != nil {
		return "unparsable"
	}
	origin := (&url.URL{Scheme: u.Scheme, Host: u.Host}).String()
	lits := literals()
	if len(lits) == 0 {
		return origin
	}
	// The path as sent (RawPath, when it differs from Path's default form),
	// so a "/" inside a segment stays inside it. A segment is printed only
	// when it equals a literal, and every literal is plain text.
	path := u.RawPath
	if path == "" {
		path = u.Path
	}
	segments := strings.Split(path, "/")
	for i, segment := range segments {
		if segment == "" {
			continue
		}
		name, suffix := segment, ""
		if strings.HasSuffix(name, ".json") {
			name, suffix = strings.TrimSuffix(name, ".json"), ".json"
		}
		if _, ok := lits[name]; !ok {
			segments[i] = "*" + suffix
		}
	}
	return origin + strings.Join(segments, "/")
}

// literals is the set of literal path segments across the registered route
// table: what URL may print of a path. It is read once, on first use, after
// Register has run.
var literals = sync.OnceValue(func() map[string]struct{} {
	lits := map[string]struct{}{}
	var table struct {
		Routes []struct {
			Pattern string `json:"pattern"`
		} `json:"routes"`
	}
	if err := json.Unmarshal(routeTable, &table); err != nil {
		return lits
	}
	for _, route := range table.Routes {
		for _, segment := range strings.Split(route.Pattern, "/") {
			segment = strings.TrimSuffix(segment, ".json")
			if segment != "" && !strings.ContainsAny(segment, "{}") {
				lits[segment] = struct{}{}
			}
		}
	}
	return lits
})

// Kinds of failure Describe names.
const (
	KindCanceled   = "canceled"
	KindTimeout    = "timeout"
	KindHTTPStatus = "http status"
)

// WalkLimit bounds how many errors Describe looks at: an error's chain is the
// caller's to build, and may be cyclic.
const WalkLimit = 16

// Error is what the shipped observers record of an error in place of its
// text: an error's text can carry a credential (a signed global id in a path,
// a query value, a token a transport names) in spellings the SDK cannot
// reliably find, so none of it is recorded.
type Error struct {
	// Type is the error's Go type; for a *url.Error, its cause's type too,
	// as "url.Error / *net.OpError". Its Op is never part of it: a transport
	// of the caller's can build a *url.Error with any Op.
	Type string
	// Kind is the SDK's name for the failure (KindCanceled, KindTimeout,
	// KindHTTPStatus), where it knows one.
	Kind string
	// Code is an SDK error's code, when it is one of the SDK's codes.
	Code string
	// Status is the HTTP status the failure carries, when it carries one.
	Status int
}

// Describe is err as the shipped observers record it. A non-zero status
// (the response's) wins over one found in err.
func Describe(err error, status int) Error {
	if err == nil {
		return Error{}
	}
	kind, code, errStatus := walk(err)
	if status == 0 {
		status = errStatus
	}
	return Error{Type: Type(err), Kind: kind, Code: code, Status: status}
}

// Type is err's Go type, and for a *url.Error its cause's type.
func Type(err error) string {
	if e, ok := err.(*url.Error); ok && e != nil { //nolint:errorlint // the top-level type is what is named
		return fmt.Sprintf("url.Error / %T", e.Err)
	}
	return fmt.Sprintf("%T", err)
}

// walk finds err's kind, and an SDK error's code and status, from a walk of
// at most WalkLimit errors through Unwrap. It compares against context's
// sentinels and asks the registered Inspector alone, and calls no
// caller-defined Is or As method (errors.Is and errors.As do, and follow an
// Unwrap chain without limit), so a cyclic or self-exposing error ends it.
// Timeout is asked only of a leaf, an error that unwraps to nothing (no
// Unwrap, or one that returns nil, as a *net.DNSError's usually does): a
// wrapper's Timeout may ask its cause in turn (*url.Error's does), without
// limit. A panic in a caller's method ends the walk with what it found. The
// first kind found in this order wins: canceled, timeout, http status.
func walk(err error) (kind, code string, status int) {
	var canceled, timeout bool
	func() {
		defer func() { _ = recover() }()
		queue := []error{err}
		for seen := 0; len(queue) > 0 && seen < WalkLimit; seen++ {
			e := queue[0]
			queue = queue[1:]
			if e == nil {
				continue
			}
			switch e {
			case context.Canceled:
				canceled = true
			case context.DeadlineExceeded:
				timeout = true
			}
			if inspect != nil {
				c, s, t := inspect(e)
				if status == 0 && s != 0 {
					status = s
				}
				if code == "" && c != "" {
					code = c
				}
				timeout = timeout || t
			}
			leaf := true
			switch u := e.(type) { //nolint:errorlint // one node of a bounded walk
			case interface{ Unwrap() error }:
				if cause := u.Unwrap(); cause != nil {
					queue = append(queue, cause)
					leaf = false
				}
			case interface{ Unwrap() []error }:
				if members := u.Unwrap(); len(members) > 0 {
					queue = append(queue, members[:min(len(members), WalkLimit)]...)
					leaf = false
				}
			}
			if t, ok := e.(interface{ Timeout() bool }); ok && leaf && t.Timeout() {
				timeout = true
			}
		}
	}()
	switch {
	case canceled:
		kind = KindCanceled
	case timeout:
		kind = KindTimeout
	case status != 0:
		kind = KindHTTPStatus
	}
	return kind, code, status
}
