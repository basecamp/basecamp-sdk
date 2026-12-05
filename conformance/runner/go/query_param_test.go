package main

import (
	"net/url"
	"testing"
)

// checkQueryParam's failing branches are unreachable from a committed fixture,
// every one of which passes, so they are pinned here instead.
func TestCheckQueryParam(t *testing.T) {
	values := url.Values{"q": {"hello"}, "ids[]": {"1", "2"}, "blank": {""}}
	cases := []struct {
		name     string
		param    string
		expected interface{}
		pass     bool
	}{
		{"first value matches", "q", "hello", true},
		{"first value differs", "q", "bye", false},
		{"all values in order", "ids[]", []interface{}{"1", "2"}, true},
		{"values out of order", "ids[]", []interface{}{"2", "1"}, false},
		{"a value short", "ids[]", []interface{}{"1"}, false},
		{"string compares the first value only", "ids[]", "1", true},
		{"present but empty", "blank", "", true},
		{"missing fails even against an empty expectation", "absent", "", false},
		{"missing fails against an array", "absent", []interface{}{}, false},
	}
	for _, tc := range cases {
		msg := checkQueryParam(values, tc.param, tc.expected)
		if (msg == "") != tc.pass {
			t.Errorf("%s: pass=%v, message %q", tc.name, tc.pass, msg)
		}
	}
}
