package main

import (
	"encoding/json"
	"net/http"
	"net/url"
	"testing"
)

func TestCheckRequestQueryAbsent(t *testing.T) {
	queries := []url.Values{{}, {"page": {"2"}}, {"page": {""}}}
	if msg := checkRequestQueryAbsent(queries, "page", 0); msg != "" {
		t.Errorf("absent on request 0: %s", msg)
	}
	if msg := checkRequestQueryAbsent(queries, "page", 1); msg == "" {
		t.Error("page=2 on request 1 passed")
	}
	if msg := checkRequestQueryAbsent(queries, "page", -1); msg == "" {
		t.Error("an empty page= on the last request passed; present with no value is present")
	}
	if msg := checkRequestQueryAbsent(queries, "page", 3); msg == "" {
		t.Error("an index past the recorded requests passed vacuously")
	}
	if msg := checkRequestQueryAbsent(nil, "page", 0); msg == "" {
		t.Error("no requests at all passed vacuously")
	}
}

func TestCheckForeignRequestCount(t *testing.T) {
	cases := []struct {
		count    int
		expected interface{}
		max      float64
		pass     bool
	}{
		{0, json.Number("0"), 0, true},
		{1, json.Number("0"), 0, false},
		{1, nil, 1, true},
		{2, nil, 1, false},
		{0, nil, 1, true},
		{0, json.Number("x"), 0, false},
	}
	for _, c := range cases {
		msg := checkForeignRequestCount(c.count, c.expected, c.max)
		if (msg == "") != c.pass {
			t.Errorf("count %d expected %v max %v: pass = %v, want %v (%s)", c.count, c.expected, c.max, msg == "", c.pass, msg)
		}
	}
}

func TestCheckForeignRequestHeaderAbsent(t *testing.T) {
	if msg := checkForeignRequestHeaderAbsent(nil, "Authorization"); msg != "" {
		t.Errorf("no foreign request: %s", msg)
	}
	foreign := []http.Header{{"Accept": {"*/*"}}, {"X-Api-Key": {""}}}
	if msg := checkForeignRequestHeaderAbsent(foreign, "Authorization"); msg != "" {
		t.Errorf("absent header: %s", msg)
	}
	if msg := checkForeignRequestHeaderAbsent(foreign, "x-api-key"); msg == "" {
		t.Error("an empty X-Api-Key on the second foreign request passed")
	}
}
