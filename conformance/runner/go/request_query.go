package main

import (
	"encoding/json"
	"fmt"
	"net/http"
	"net/url"
)

// checkRequestQueryAbsent is the requestQueryAbsent assertion (SPEC §19): the
// request at index (negative counts from the end) carries no query parameter
// named name. A parameter present with an empty value (`page=`) is present.
// An index past the recorded requests fails rather than passing vacuously.
func checkRequestQueryAbsent(queries []url.Values, name string, index int) string {
	i, ok := resolveIndex(index, len(queries))
	if !ok {
		return fmt.Sprintf("Expected query parameter %q absent on request index %d, but only %d requests were recorded", name, index, len(queries))
	}
	if values, present := queries[i][name]; present {
		return fmt.Sprintf("Expected query parameter %q absent on request index %d, got %q", name, index, values)
	}
	return ""
}

// checkForeignRequestCount is the foreignRequestCount assertion (SPEC §19):
// the second mock origin received exactly expected requests or, with no
// expected, at most max.
func checkForeignRequestCount(count int, expected interface{}, max float64) string {
	if expected != nil {
		want, ok := foreignInt(expected)
		if !ok {
			return fmt.Sprintf("foreignRequestCount expected must be an integer, got %v", expected)
		}
		if count != want {
			return fmt.Sprintf("Expected %d requests to the foreign origin, got %d", want, count)
		}
		return ""
	}
	if float64(count) > max {
		return fmt.Sprintf("Expected at most %v requests to the foreign origin, got %d", max, count)
	}
	return ""
}

func foreignInt(v interface{}) (int, bool) {
	switch n := v.(type) {
	case json.Number:
		i, err := n.Int64()
		return int(i), err == nil
	case float64:
		return int(n), n == float64(int(n))
	case int:
		return n, true
	}
	return 0, false
}

// checkForeignRequestHeaderAbsent is the foreignRequestHeaderAbsent assertion
// (SPEC §19): no request the second mock origin received carried the header
// name (canonicalized, so compared case-insensitively), whatever its value,
// an empty one included. It holds with no foreign request at all: a case pairs
// it with foreignRequestCount to say how many hops it reads.
func checkForeignRequestHeaderAbsent(foreign []http.Header, name string) string {
	for i, h := range foreign {
		if _, ok := h[http.CanonicalHeaderKey(name)]; ok {
			return fmt.Sprintf("Expected no request to the foreign origin to carry %s, but foreign request %d did", name, i)
		}
	}
	return ""
}
