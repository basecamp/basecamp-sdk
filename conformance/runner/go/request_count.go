package main

import "fmt"

// checkRequestCount validates one `requestCount` assertion, returning "" when
// it holds and a failure message otherwise.
//
// EXACT, always — including the auto-paginating fixtures. The runners used to
// relax this to a lower bound whenever any mock response carried a
// `Link: rel="next"` header, on the theory that an auto-paginating SDK would
// legitimately make more requests than the fixture named. That is backwards for
// the fixtures the relaxation covered: in conformance/tests/pagination.json,
// "Pagination stops at maxPages safety cap" and "maxItems caps results across
// pages" each queue THREE pages and expect TWO requests, because stopping early
// is the behavior under test. `>=` passes an SDK that ignored the cap and
// walked every page. "Auto-pagination follows Link headers across multiple
// pages" is the exposed case: its only assertions are requestCount and noError,
// so an over-fetch has nothing else to catch it — the other two happen to carry
// a `responseMeta` truncated assertion that fires instead, coverage by luck.
//
// The one fixture where the count genuinely does not apply to an
// auto-paginating SDK — "List operation returns first page with Link header",
// which asserts a single request — carries the `link-header` tag, and
// requestCountApplies reports false for it. Nothing that still reaches this
// function needs the relaxation.
//
// Swift took this in #558; #573 is the same fix for the other five runners.
func checkRequestCount(actual, expected int) string {
	if actual != expected {
		return fmt.Sprintf("Expected %d requests, got %d", expected, actual)
	}
	return ""
}

// linkHeaderTag marks a fixture whose requestCount counts first-page requests
// only, which an auto-paginating SDK cannot satisfy.
const linkHeaderTag = "link-header"

// pageReadTag marks a fixture that drives a page sibling (SPEC §8
// "Single-Page Reads"). A page read sends exactly the requests the case
// counts, so its requestCount always applies, even beside link-header.
const pageReadTag = "page-read"

// requestCountApplies reports whether a fixture's `requestCount` assertion is
// meaningful for this SDK.
//
// SCOPE: this suppresses ONE ASSERTION, not the whole test case. An earlier
// revision skipped the entire `link-header` case in every runner, which took
// its `statusCode: 200` and `noError` assertions down with the inapplicable
// `requestCount` — Kotlin and Swift had always skipped the case wholesale, so
// once Go, Python, Ruby and TypeScript joined them the fixture was executed by
// nothing at all while still sitting in conformance/tests/pagination.json,
// passing conformance-fixtures-check and check-fixture-coverage. That is the
// #572 shape ("present, run by nothing") one layer down. Only the count is
// inapplicable; the status code and the absence of an error are not, and they
// are the assertions that catch an auto-paginating SDK that walked the Link
// header into an error.
func requestCountApplies(tags []string) bool {
	applies := true
	for _, tag := range tags {
		switch tag {
		case pageReadTag:
			return true
		case linkHeaderTag:
			applies = false
		}
	}
	return applies
}

// checkURLOrigin validates one `urlOrigin` assertion, returning "" when it
// holds and a failure message otherwise.
//
// "rejected" always means the foreign link was not followed: one request.
// For a walk that is the whole contract — the walk stops at the page it has.
// A page read (SPEC §8 "Single-Page Reads", step 5) owes more: it must RAISE
// when the next link is off the request's origin, because the continuation it
// would otherwise return is the foreign URL itself, and a caller persisting it
// carries the SSRF target into the next call. One request alone cannot tell
// that sibling from a correct one, so a page-read case also requires that the
// operation raised (any error; the fixture does not pin which).
func checkURLOrigin(tags []string, expected string, requestCount int, raised bool) string {
	if expected != "rejected" {
		return ""
	}
	if requestCount > 1 {
		return fmt.Sprintf("Expected cross-origin URL rejection (1 request), but %d requests were made", requestCount)
	}
	if hasTag(tags, pageReadTag) && !raised {
		return "Expected the page read to raise on a cross-origin next link (SPEC §8 Single-Page Reads), but it returned without an error"
	}
	return ""
}

func hasTag(tags []string, want string) bool {
	for _, tag := range tags {
		if tag == want {
			return true
		}
	}
	return false
}
