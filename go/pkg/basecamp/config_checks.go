package basecamp

import (
	"fmt"

	"github.com/basecamp/basecamp-sdk/go/pkg/basecamp/internal/devhosts"
)

// ConfigRefusal is a configuration entry NewClient refuses: the entry as
// given and the reason, readable by a person. CheckDevelopmentHTTPHost and
// CheckWebOrigin return one. It is comparable, and its Error method reads
// "\"<entry>\": <reason>".
type ConfigRefusal struct { //nolint:errname // one name across the seven SDKs; a refusal is a value the checks return, not a failure of theirs
	Entry  string `json:"entry"`
	Reason string `json:"reason"`
}

// Error returns the entry, quoted, and the reason.
func (r *ConfigRefusal) Error() string {
	return fmt.Sprintf("%q: %s", r.Entry, r.Reason)
}

// CheckDevelopmentHTTPHost checks one WithDevelopmentHTTPHosts entry (SPEC.md
// §9 "Development Hosts"): nil when it is accepted, or the refusal. It is
// exactly the check NewClient applies to each entry, which panics with a usage
// error on a refused one, so an app that builds the list at run time can drop
// refused entries first and cannot drift from the SDK's rule.
//
// An entry is a bare host, matched case-insensitively: a DNS name of letters,
// digits, '-', '_' and non-empty dot-separated labels, or an IP literal (IPv6
// unbracketed). No scheme, port, path, userinfo or wildcard, and not empty.
//
// It returns *ConfigRefusal rather than error so that an accepted entry gives
// a nil you can compare to nil without the typed-nil trap.
func CheckDevelopmentHTTPHost(entry string) *ConfigRefusal {
	if _, reason := devhosts.Check(entry); reason != "" {
		return &ConfigRefusal{Entry: entry, Reason: reason}
	}
	return nil
}

// CheckWebOrigin checks one WithWebOrigins entry (SPEC.md §24 "Web Origins"):
// nil when it is accepted, or the refusal. It is exactly the check NewClient
// applies to each entry, which panics with a usage error on a refused one.
//
// developmentHTTPHosts are the hosts the client would be given with
// WithDevelopmentHTTPHosts, on which an origin may be plain http. An entry
// counts only when CheckDevelopmentHTTPHost accepts it, and matches
// case-insensitively, so an app can pass its unfiltered candidate list and get
// the answer for the client it will build once it drops the refused ones.
//
// It returns *ConfigRefusal rather than error so that an accepted origin gives
// a nil you can compare to nil without the typed-nil trap.
func CheckWebOrigin(origin string, developmentHTTPHosts ...string) *ConfigRefusal {
	accepted := make([]string, 0, len(developmentHTTPHosts))
	for _, entry := range developmentHTTPHosts {
		if CheckDevelopmentHTTPHost(entry) == nil {
			accepted = append(accepted, entry)
		}
	}
	dev, _ := devhosts.Parse(accepted) // every entry passed the check
	_, refusal := checkWebOrigin(origin, dev)
	return refusal
}
