package main

import (
	"bytes"
	"encoding/base64"
	"fmt"
	"net/http"
)

// requestBodyRawFailure checks a requestBodyRaw assertion: the raw bytes of
// the request at index equal expected, decoded per encoding ("utf8", the
// default, or "base64"). A request with no body is zero bytes. Returns the
// failure message, or "" when it passes.
func requestBodyRawFailure(a Assertion, rawBodies [][]byte) string {
	idx := assertionIndex(a)
	i, ok := resolveIndex(idx, len(rawBodies))
	if !ok {
		return fmt.Sprintf("Expected raw request body on request index %d, but only %d requests were recorded", idx, len(rawBodies))
	}
	expectedText, isString := a.Expected.(string)
	if !isString {
		return fmt.Sprintf("requestBodyRaw expected must be a string, got %T", a.Expected)
	}
	var expected []byte
	switch a.Encoding {
	case "", "utf8":
		expected = []byte(expectedText)
	case "base64":
		decoded, err := base64.StdEncoding.DecodeString(expectedText)
		if err != nil {
			return fmt.Sprintf("requestBodyRaw expected is not valid base64: %v", err)
		}
		expected = decoded
	default:
		return fmt.Sprintf("requestBodyRaw has unknown encoding %q", a.Encoding)
	}
	if !bytes.Equal(rawBodies[i], expected) {
		return fmt.Sprintf("Expected raw request body on request index %d to be %q, got %q", idx, expected, rawBodies[i])
	}
	return ""
}

// requestHeaderValueFailure checks a requestHeaderValue assertion: the request
// at index carries header path (case-insensitive) exactly once, with exactly
// expected as its value (SPEC §19). Returns the failure message, or "" when it passes.
// requestHeaderSameFailure checks a requestHeaderSame assertion: the header
// a.Path is on the request at Index and the one at OtherIndex exactly once
// each, and a.Expected (a boolean) says whether the two values are equal. It
// pins a value the SDK minted, which no fixture can spell (SPEC §19).
func requestHeaderSameFailure(a Assertion, headers []http.Header) string {
	expected, isBool := a.Expected.(bool)
	if !isBool {
		return fmt.Sprintf("requestHeaderSame expected must be a boolean, got %T", a.Expected)
	}
	if a.OtherIndex == nil {
		return "requestHeaderSame needs otherIndex"
	}
	var values [2]string
	for i, idx := range [2]int{assertionIndex(a), *a.OtherIndex} {
		h, ok := requestHeadersAt(headers, idx)
		if !ok {
			return fmt.Sprintf("Expected header %s on request index %d, but only %d requests were recorded", a.Path, idx, len(headers))
		}
		v := h.Values(a.Path)
		if len(v) != 1 {
			return fmt.Sprintf("Expected header %s once on request index %d, but it was sent %d times: %q", a.Path, idx, len(v), v)
		}
		values[i] = v[0]
	}
	if same := values[0] == values[1]; same != expected {
		relation := "differ"
		if expected {
			relation = "be equal"
		}
		return fmt.Sprintf("Expected header %s on request indexes %d and %d to %s, got %q and %q", a.Path, assertionIndex(a), *a.OtherIndex, relation, values[0], values[1])
	}
	return ""
}

func requestHeaderValueFailure(a Assertion, headers []http.Header) string {
	idx := assertionIndex(a)
	h, ok := requestHeadersAt(headers, idx)
	if !ok {
		return fmt.Sprintf("Expected header %s on request index %d, but only %d requests were recorded", a.Path, idx, len(headers))
	}
	expected, isString := a.Expected.(string)
	if !isString {
		return fmt.Sprintf("requestHeaderValue expected must be a string, got %T", a.Expected)
	}
	values := h.Values(a.Path)
	if len(values) == 0 {
		return fmt.Sprintf("Expected header %s=%q on request index %d, but it was absent", a.Path, expected, idx)
	}
	if len(values) > 1 {
		return fmt.Sprintf("Expected header %s=%q once on request index %d, but it was sent %d times: %q", a.Path, expected, idx, len(values), values)
	}
	if values[0] != expected {
		return fmt.Sprintf("Expected header %s=%q on request index %d, got %q", a.Path, expected, idx, values[0])
	}
	return ""
}
