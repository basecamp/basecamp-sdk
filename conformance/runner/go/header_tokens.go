package main

import (
	"fmt"
	"net/http"
	"regexp"
	"strconv"
	"strings"
	"time"
)

const foreignOriginToken = "{{foreignOrigin}}"

var (
	headerToken   = regexp.MustCompile(`^\{\{(.*)\}\}$`)
	anyToken      = regexp.MustCompile(`\{\{\S*`)
	httpdateToken = regexp.MustCompile(`^httpdate\+([0-9]{1,9})s$`)
)

// resolveHeaderValue substitutes the one token a fixture header value may
// carry, `{{httpdate+Ns}}`, at the moment the response is served (SPEC §19,
// conformance/schema.json). Every other value passes through untouched.
//
// The token resolves to the IMF-fixdate of floor(now) + N + 1 seconds: the
// first whole second strictly more than N seconds after the second the
// response is served in. A compliant SPEC §6 parser sees a remainder in
// (N - latency, N + 1] and, rounding up, computes at least N whole seconds, so
// the fixture pairs it with a `delayBetweenRequests` floor of N × 1000 ms. It
// exists because a static fixture has no clock: a literal past date pins only
// the fall-through, and a far-future one is differently behaved per host.
//
// N is one to nine digits, so the arithmetic is exact everywhere and every
// runner's date formatter stays in range; a longer N is an unrecognised token.
//
// An unrecognised `{{…}}` is an error rather than a literal: a typo'd token
// served verbatim would be an unparseable header, which the SDK answers with
// its ordinary backoff — the exact outcome the case exists to distinguish from.
//
// `{{foreignOrigin}}` may sit anywhere in a value (a Link or a Location) and
// is replaced by the runner's second mock origin before anything else. Any
// other `{{`, closed or not, left anywhere in the value is an error too, not only a whole
// one: a typo'd `<{{foreignOrign}}/projects.json?page=3>` served literally
// resolves as a same-origin path, and a case counting foreign requests then
// passes having never named the foreign origin.
func resolveHeaderValue(value string, now time.Time, foreignOrigin string) (string, error) {
	value = strings.ReplaceAll(value, foreignOriginToken, foreignOrigin)
	token := headerToken.FindStringSubmatch(value)
	if token == nil {
		if stray := anyToken.FindString(value); stray != "" {
			return "", fmt.Errorf("unrecognised header token %q in %q: only a whole-value {{httpdate+Ns}} and {{foreignOrigin}} anywhere are defined (conformance/schema.json)", stray, value)
		}
		return value, nil
	}
	inner := httpdateToken.FindStringSubmatch(token[1])
	if inner == nil {
		return "", fmt.Errorf("unrecognised header token %q: only {{httpdate+Ns}} and {{foreignOrigin}} are defined (conformance/schema.json)", value)
	}
	n, err := strconv.ParseInt(inner[1], 10, 64)
	if err != nil {
		return "", fmt.Errorf("header token %q: %w", value, err)
	}
	at := time.Unix(now.Unix()+n+1, 0).UTC()
	return at.Format(http.TimeFormat), nil
}
