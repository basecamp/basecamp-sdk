// Package devhosts holds the development HTTP hosts a client is configured
// with (basecamp.WithDevelopmentHTTPHosts, eventfeed.WithDevelopmentHosts):
// exact host names that may use plain http (and ws) the way localhost does.
// It is an HTTPS exemption only. Nothing here waives a same-origin check;
// callers keep those wherever they apply.
package devhosts

import (
	"fmt"
	"net"
	"sort"
	"strings"
)

// Set is an immutable set of lowercased bare hosts. A nil *Set is the empty
// set. It is a pointer so the structs that hold one stay comparable.
type Set struct {
	hosts map[string]struct{}
}

// Parse validates entries and returns their set, nil when there are none.
// An entry is a bare host: a DNS name of letters, digits, '-', '_' and
// non-empty dot-separated labels, or an IP literal (IPv6 unbracketed). No
// scheme, port, path, query, userinfo or wildcard, and not empty. Matching
// is exact and case-insensitive, so a listed host does not admit its
// subdomains.
func Parse(entries []string) (*Set, error) {
	if len(entries) == 0 {
		return nil, nil
	}
	s := &Set{hosts: make(map[string]struct{}, len(entries))}
	for _, entry := range entries {
		host, err := normalize(entry)
		if err != nil {
			return nil, err
		}
		s.hosts[host] = struct{}{}
	}
	return s, nil
}

func normalize(entry string) (string, error) {
	if entry == "" {
		return "", fmt.Errorf("development HTTP host entry is empty")
	}
	host := strings.ToLower(entry)
	if ip := net.ParseIP(host); ip != nil {
		return host, nil
	}
	if strings.HasPrefix(host, ".") || strings.HasSuffix(host, ".") || strings.Contains(host, "..") {
		return "", fmt.Errorf("development HTTP host %q has an empty label", entry)
	}
	for i := 0; i < len(host); i++ {
		b := host[i]
		if (b >= 'a' && b <= 'z') || (b >= '0' && b <= '9') || b == '-' || b == '_' || b == '.' {
			continue
		}
		return "", fmt.Errorf("development HTTP host %q must be a bare host: no scheme, port, path, userinfo or wildcard", entry)
	}
	return host, nil
}

// Union returns the set holding both s and o.
func (s *Set) Union(o *Set) *Set {
	switch {
	case s == nil:
		return o
	case o == nil:
		return s
	}
	u := &Set{hosts: make(map[string]struct{}, len(s.hosts)+len(o.hosts))}
	for h := range s.hosts {
		u.hosts[h] = struct{}{}
	}
	for h := range o.hosts {
		u.hosts[h] = struct{}{}
	}
	return u
}

// Contains reports whether host (a url.URL Hostname(): port and brackets
// already stripped) is listed, ignoring case.
func (s *Set) Contains(host string) bool {
	if s == nil || host == "" {
		return false
	}
	_, ok := s.hosts[strings.ToLower(host)]
	return ok
}

// Hosts returns the listed hosts, lowercased and sorted.
func (s *Set) Hosts() []string {
	if s == nil {
		return nil
	}
	out := make([]string, 0, len(s.hosts))
	for h := range s.hosts {
		out = append(out, h)
	}
	sort.Strings(out)
	return out
}
