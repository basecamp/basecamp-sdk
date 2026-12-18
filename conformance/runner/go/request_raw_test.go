package main

import (
	"net/http"
	"path/filepath"
	"testing"
)

func intp(i int) *int { return &i }

func TestRequestBodyRaw(t *testing.T) {
	bodies := [][]byte{[]byte(`{"blob":{}}`), []byte("hello upload"), {}}
	cases := []struct {
		name string
		a    Assertion
		pass bool
	}{
		{"utf8 match at index", Assertion{Expected: "hello upload", Index: intp(1)}, true},
		{"explicit utf8", Assertion{Expected: "hello upload", Index: intp(1), Encoding: "utf8"}, true},
		{"base64 match", Assertion{Expected: "aGVsbG8gdXBsb2Fk", Index: intp(1), Encoding: "base64"}, true},
		{"negative index from end", Assertion{Expected: "", Index: intp(-1)}, true},
		{"default index 0", Assertion{Expected: `{"blob":{}}`}, true},
		{"mismatch", Assertion{Expected: "hello", Index: intp(1)}, false},
		{"empty body is zero bytes, not a match for text", Assertion{Expected: "x", Index: intp(2)}, false},
		{"index past recorded", Assertion{Expected: "", Index: intp(3)}, false},
		{"bad base64", Assertion{Expected: "!!", Index: intp(1), Encoding: "base64"}, false},
		{"unknown encoding", Assertion{Expected: "hello upload", Index: intp(1), Encoding: "hex"}, false},
		{"non-string expected", Assertion{Expected: 12, Index: intp(1)}, false},
	}
	for _, c := range cases {
		msg := requestBodyRawFailure(c.a, bodies)
		if (msg == "") != c.pass {
			t.Errorf("%s: pass=%v, message %q", c.name, msg == "", msg)
		}
	}
	if msg := requestBodyRawFailure(Assertion{Expected: ""}, nil); msg == "" {
		t.Error("no recorded requests must fail")
	}
}

func TestRequestHeaderValue(t *testing.T) {
	headers := []http.Header{
		{"Content-Type": {"application/json"}},
		{"Content-Type": {"image/png", "text/plain"}},
	}
	cases := []struct {
		name string
		a    Assertion
		pass bool
	}{
		{"case-insensitive name", Assertion{Path: "content-type", Expected: "application/json"}, true},
		{"repeated header, first value", Assertion{Path: "Content-Type", Expected: "image/png", Index: intp(1)}, false},
		{"repeated header, second value", Assertion{Path: "Content-Type", Expected: "text/plain", Index: intp(1)}, false},
		{"default index 0", Assertion{Path: "Content-Type", Expected: "application/json"}, true},
		{"negative index", Assertion{Path: "Content-Type", Expected: "image/png", Index: intp(-1)}, false},
		{"negative index, single value", Assertion{Path: "Content-Type", Expected: "application/json", Index: intp(-2)}, true},
		{"value mismatch", Assertion{Path: "Content-Type", Expected: "image/jpeg"}, false},
		{"missing header", Assertion{Path: "X-Absent", Expected: "", Index: intp(1)}, false},
		{"index past recorded", Assertion{Path: "Content-Type", Expected: "image/png", Index: intp(2)}, false},
	}
	for _, c := range cases {
		msg := requestHeaderValueFailure(c.a, headers)
		if (msg == "") != c.pass {
			t.Errorf("%s: pass=%v, message %q", c.name, msg == "", msg)
		}
	}
}

// TestRawAssertionsThroughRunTest drives both assertions through the real run
// path (mock server capture included) on the upload composite's first case.
func TestRawAssertionsThroughRunTest(t *testing.T) {
	tests, err := loadTests(filepath.Join("..", "..", "tests", "attachments_upload.json"))
	if err != nil {
		t.Fatal(err)
	}
	base := tests[0]
	run := func(extra ...Assertion) TestResult {
		tc := base
		tc.Assertions = append(append([]Assertion(nil), base.Assertions...), extra...)
		return runTest(tc)
	}
	if r := run(
		Assertion{Type: "requestBodyRaw", Index: intp(1), Expected: "hello upload"},
		Assertion{Type: "requestHeaderValue", Index: intp(1), Path: "content-type", Expected: "image/png"},
		Assertion{Type: "requestBodyRaw", Index: intp(-1), Expected: "aGVsbG8gdXBsb2Fk", Encoding: "base64"},
	); !r.Passed {
		t.Fatalf("expected pass: %s", r.Message)
	}
	if r := run(Assertion{Type: "requestBodyRaw", Index: intp(1), Expected: "other bytes"}); r.Passed {
		t.Error("a wrong raw body must fail")
	}
	if r := run(Assertion{Type: "requestHeaderValue", Index: intp(1), Path: "Content-Type", Expected: "image/jpeg"}); r.Passed {
		t.Error("a wrong header value must fail")
	}
}

func TestRequestHeaderSame(t *testing.T) {
	key := func(v ...string) http.Header { return http.Header{"Idempotency-Key": v} }
	headers := []http.Header{key(`"k-1"`), key(`"a"`), key(`"a"`), {}, key(`"a"`, `"a"`)}
	cases := []struct {
		name string
		a    Assertion
		pass bool
	}{
		{"equal, expected equal", Assertion{Path: "Idempotency-Key", Index: intp(1), OtherIndex: intp(2), Expected: true}, true},
		{"equal, expected different", Assertion{Path: "Idempotency-Key", Index: intp(1), OtherIndex: intp(2), Expected: false}, false},
		{"different, expected different", Assertion{Path: "Idempotency-Key", Index: intp(0), OtherIndex: intp(1), Expected: false}, true},
		{"different, expected equal", Assertion{Path: "Idempotency-Key", Index: intp(0), OtherIndex: intp(1), Expected: true}, false},
		{"name matched case-insensitively", Assertion{Path: "idempotency-key", Index: intp(1), OtherIndex: intp(2), Expected: true}, true},
		{"negative index from the end", Assertion{Path: "Idempotency-Key", Index: intp(-4), OtherIndex: intp(2), Expected: true}, true},
		{"absent on one is a failure, even expecting different", Assertion{Path: "Idempotency-Key", Index: intp(1), OtherIndex: intp(3), Expected: false}, false},
		{"absent on both is a failure, even expecting equal", Assertion{Path: "X-Missing", Index: intp(1), OtherIndex: intp(2), Expected: true}, false},
		{"sent twice is a failure", Assertion{Path: "Idempotency-Key", Index: intp(1), OtherIndex: intp(4), Expected: true}, false},
		{"index past recorded", Assertion{Path: "Idempotency-Key", Index: intp(1), OtherIndex: intp(9), Expected: true}, false},
		{"no otherIndex", Assertion{Path: "Idempotency-Key", Index: intp(1), Expected: true}, false},
		{"non-boolean expected", Assertion{Path: "Idempotency-Key", Index: intp(1), OtherIndex: intp(2), Expected: "true"}, false},
	}
	for _, c := range cases {
		if got := requestHeaderSameFailure(c.a, headers) == ""; got != c.pass {
			t.Errorf("%s: pass=%v, want %v (%s)", c.name, got, c.pass, requestHeaderSameFailure(c.a, headers))
		}
	}
}
