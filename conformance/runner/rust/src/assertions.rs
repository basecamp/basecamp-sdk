//! The 27 assertion types of `conformance/schema.json`, with the Go runner's semantics:
//! per-request `index` (negative from the end; past-end fails, never vacuous), an
//! `errorRaised` that is code-agnostic, and a `requestCount` that the `link-header` tag
//! suppresses without shedding the rest of the case.

use std::time::Duration;

use basecamp_sdk::Error;
use basecamp_sdk::http::HeaderMap;
use basecamp_sdk::jiff::Timestamp;
use basecamp_sdk::services::filing_wait::FilingError;
use basecamp_sdk::services::recordings::RecordingSummaryError;
use serde_json::Value;

use crate::fixtures::{Assertion, TestCase};
use crate::operations::Outcome;
use crate::transport::Recorded;

pub struct Run<'a> {
    pub case: &'a TestCase,
    pub outcome: &'a Result<Outcome, Error>,
    pub recorded: &'a Recorded,
    /// Where the case's own requests start, after its `priorCalls`'.
    pub own_start: usize,
}

pub fn check_all(run: &Run) -> Result<(), String> {
    // Implicit method invariant: the transport answers any verb, so a wrong-verb request
    // would consume a queued response silently. When the fixture declares a method and
    // carries no explicit requestMethod assertion, the case's own first request (the one
    // after its priorCalls') must use it.
    let has_method_assertion = run
        .case
        .assertions
        .iter()
        .any(|a| a.kind == "requestMethod");
    if !run.case.method.is_empty()
        && !has_method_assertion
        && let Some(first) = run.recorded.methods.get(run.own_start)
        && !first.eq_ignore_ascii_case(&run.case.method)
    {
        return Err(format!(
            "Expected first request method {:?}, got {first:?}",
            run.case.method.to_uppercase()
        ));
    }
    for assertion in &run.case.assertions {
        check(run, assertion)?;
    }
    Ok(())
}

pub const LINK_HEADER_TAG: &str = "link-header";
pub const PAGE_READ_TAG: &str = "page-read";

/// Whether a `requestCount` applies: the SDK auto-paginates, so a fixture that counts
/// first-page requests only is inapplicable — but ONLY its count is (#573). A page read
/// (SPEC §8, Single-Page Reads) sends exactly the requests it is asked for, so its count
/// always applies.
pub fn request_count_applies(tags: &[String]) -> bool {
    tags.iter().any(|tag| tag == PAGE_READ_TAG) || !tags.iter().any(|tag| tag == LINK_HEADER_TAG)
}

pub fn check_request_count(actual: usize, expected: i64) -> Option<String> {
    (i64::try_from(actual).ok() != Some(expected))
        .then(|| format!("Expected {expected} requests, got {actual}"))
}

/// The inverse of `noError`, deliberately code-agnostic. Kept apart so its failing branch
/// is unit-testable: no committed fixture can reach it.
pub fn error_raised_failure(dispatch_failed: bool) -> Option<String> {
    (!dispatch_failed).then(|| "Expected the call to fail, but it succeeded".to_string())
}

/// The `delayBetweenRequests` contract. With an `index`, exactly that gap must exist and
/// hold; without one, at least one gap must exist and every gap must hold. Fewer requests
/// than the assertion needs is a failure, never a vacuous pass (#563).
pub fn check_delay_gaps(
    times: &[std::time::Instant],
    min: Duration,
    index: Option<i64>,
) -> Option<String> {
    let gaps = times.len().saturating_sub(1);
    if let Some(gap) = index {
        if gap < 0 {
            return Some(format!(
                "delayBetweenRequests gap index must be non-negative, got {gap}"
            ));
        }
        let gap = usize::try_from(gap).unwrap_or(usize::MAX);
        if gap >= gaps {
            return Some(format!(
                "Expected a delay at gap {gap}, but only {} request(s) were made",
                times.len()
            ));
        }
        let delay = times[gap + 1].duration_since(times[gap]);
        return (delay < min)
            .then(|| format!("Expected delay >= {min:?} at gap {gap}, got {delay:?}"));
    }
    if gaps < 1 {
        return Some(format!(
            "Expected a delay between requests, but only {} request(s) were made",
            times.len()
        ));
    }
    for i in 0..gaps {
        let delay = times[i + 1].duration_since(times[i]);
        if delay < min {
            return Some(format!(
                "Expected delay >= {min:?} at gap {i}, got {delay:?}"
            ));
        }
    }
    None
}

/// Normalizes a request index against `n` captured requests: negative counts from the end.
pub fn resolve_index(index: i64, n: usize) -> Option<usize> {
    let n = i64::try_from(n).ok()?;
    let resolved = if index < 0 { index + n } else { index };
    (0..n)
        .contains(&resolved)
        .then(|| usize::try_from(resolved).ok())
        .flatten()
}

/// A fixture `min` in milliseconds as a duration: fractional and negative values are
/// schema-legal, so the floor is taken and a negative floor is no floor.
fn min_millis(min: f64) -> u64 {
    if min.is_finite() && min > 0.0 {
        // f64 -> u64 is saturating in Rust; a value past u64::MAX is not a real bound.
        #[allow(clippy::cast_possible_truncation, clippy::cast_sign_loss)]
        {
            min.floor() as u64
        }
    } else {
        0
    }
}

fn index_of(assertion: &Assertion) -> i64 {
    assertion.index.unwrap_or(0)
}

fn check(run: &Run, assertion: &Assertion) -> Result<(), String> {
    let recorded = run.recorded;
    let sdk_error = run.outcome.as_ref().err();
    match assertion.kind.as_str() {
        "requestCount" => {
            if !request_count_applies(&run.case.tags) {
                return Ok(());
            }
            check_request_count(recorded.count(), expected_int(assertion)?).map_or(Ok(()), Err)
        }
        "delayBetweenRequests" => check_delay_gaps(
            &recorded.times,
            Duration::from_millis(min_millis(assertion.min)),
            assertion.index,
        )
        .map_or(Ok(()), Err),
        "noError" => match sdk_error {
            None => Ok(()),
            Some(error) => Err(format!("Expected no error, got: {error}")),
        },
        "errorRaised" => error_raised_failure(sdk_error.is_some()).map_or(Ok(()), Err),
        "errorType" | "errorCode" => {
            let expected = expected_string(assertion)?;
            let Some(error) = sdk_error else {
                return Err(format!(
                    "Expected error {} {expected:?}, but got no error",
                    assertion.kind
                ));
            };
            // `errorType` and `errorCode` are different questions and the Go runner keeps
            // them apart. `errorType` asks what KIND of failure it is, and a composite's
            // own reason is classified first there: `recording_unresolved` is neither an
            // API read failure nor incomplete discovery, and no taxonomy code can carry
            // that identity. `errorCode` asks for the SDK's canonical `ErrorCode` and
            // nothing else — answering a semantic name there would make the assertion
            // unable to check the code it exists to check.
            let actual = if assertion.kind == "errorType" {
                semantic_error_type(error).unwrap_or_else(|| error.code().as_str())
            } else {
                error.code().as_str()
            };
            if actual == expected {
                Ok(())
            } else {
                Err(format!(
                    "Expected error {} {expected:?}, got {actual:?} ({error})",
                    assertion.kind
                ))
            }
        }
        "statusCode" | "responseStatus" => {
            let expected = expected_int(assertion)?;
            match sdk_error {
                Some(error) => {
                    let actual = i64::from(error.http_status().unwrap_or(0));
                    if actual == expected {
                        Ok(())
                    } else {
                        Err(format!("Expected status code {expected}, got {actual}"))
                    }
                }
                None if expected >= 400 => Err(format!(
                    "Expected error with status {expected}, but operation succeeded"
                )),
                None => Ok(()),
            }
        }
        "responseBody" => {
            let path = &assertion.path;
            let body = match run.outcome {
                Err(error) => return Err(format!("Expected responseBody.{path}, got: {error}")),
                Ok(outcome) => outcome.body().ok_or_else(|| {
                    format!("Expected responseBody.{path}, but no result returned")
                })?,
            };
            let actual = lookup(body, path)
                .ok_or_else(|| format!("Expected responseBody.{path}, but field not present"))?;
            compare_values(&format!("responseBody.{path}"), &assertion.expected, actual)
        }
        "requestPath" => {
            let expected = expected_string(assertion)?;
            let (i, index) = pick(assertion, recorded.paths.len(), || {
                format!("Expected request path {expected:?}")
            })?;
            let actual = &recorded.paths[i];
            if actual == expected {
                Ok(())
            } else {
                Err(format!(
                    "Expected request path {expected:?} on request index {index}, got {actual:?}"
                ))
            }
        }
        "requestQueryParam" => {
            let name = &assertion.path;
            let (i, index) = pick(assertion, recorded.urls.len(), || {
                format!("Expected query parameter {name:?}")
            })?;
            check_query_param(query_of(&recorded.urls[i]), name, &assertion.expected)
                .map_err(|message| format!("{message} on request index {index}"))
        }
        "requestMethod" => {
            let expected = expected_string(assertion)?;
            let (i, index) = pick(assertion, recorded.methods.len(), || {
                format!("Expected request method {expected:?}")
            })?;
            let actual = &recorded.methods[i];
            if actual == expected {
                Ok(())
            } else {
                Err(format!(
                    "Expected request method {expected:?} on request index {index}, got {actual:?}"
                ))
            }
        }
        "requestBody" => {
            // Path names one key; empty, `expected` is the WHOLE body, compared
            // exactly, so a key the SDK added fails rather than slipping past.
            let path = &assertion.path;
            let what = if path.is_empty() {
                "request body".to_string()
            } else {
                format!("request body field {path:?}")
            };
            let (i, index) = pick(assertion, recorded.bodies.len(), || {
                format!("Expected {what}")
            })?;
            let Some(body) = &recorded.bodies[i] else {
                return Err(format!(
                    "Expected {what} on request index {index}, but request had no JSON body"
                ));
            };
            if path.is_empty() {
                return if assertion.expected == *body {
                    Ok(())
                } else {
                    Err(format!(
                        "Expected request body on request index {index} to equal {} exactly, got {body}",
                        assertion.expected
                    ))
                };
            }
            let actual = lookup(body, path).ok_or_else(|| {
                format!("Expected request body field {path:?} on request index {index}, but it was absent")
            })?;
            // Canonical JSON equality, as the Go runner's jsonEqual: a body that sent
            // "42" where the fixture says 42 is a wrong body, not a spelling.
            if assertion.expected == *actual {
                Ok(())
            } else {
                Err(format!(
                    "Expected request body {path} = {} on request index {index}, got {}",
                    assertion.expected, actual
                ))
            }
        }
        "requestBodyAbsent" => {
            let path = &assertion.path;
            let (i, index) = pick(assertion, recorded.bodies.len(), || {
                format!("Expected request body field {path:?} absent")
            })?;
            match recorded.bodies[i]
                .as_ref()
                .and_then(|body| lookup(body, path))
            {
                None => Ok(()),
                Some(actual) => Err(format!(
                    "Expected request body field {path:?} absent on request index {index}, got {actual}"
                )),
            }
        }
        "errorMessage" => {
            let expected = expected_string(assertion)?;
            let Some(error) = sdk_error else {
                return Err(format!(
                    "Expected error message containing {expected:?}, but got no error"
                ));
            };
            let message = error.to_string();
            if message.contains(expected) {
                Ok(())
            } else {
                Err(format!(
                    "Expected error message containing {expected:?}, got {message:?}"
                ))
            }
        }
        "errorField" => {
            let path = &assertion.path;
            let Some(error) = sdk_error else {
                return Err(format!("Expected error field {path}, but got no error"));
            };
            let actual = match path.as_str() {
                "httpStatus" => Value::from(error.http_status().unwrap_or(0)),
                "retryable" => Value::from(error.is_retryable()),
                "code" => Value::from(error.code().as_str()),
                "message" => Value::from(error.message()),
                "hint" => error.hint().map_or(Value::Null, Value::from),
                "requestId" => Value::from(error.request_id().unwrap_or_default()),
                // Absent is JSON null, as Go's *int and Python's None render it; the
                // fixture pins a value only where a Retry-After was served.
                "retryAfter" => error.retry_after().map_or(Value::Null, Value::from),
                // SPEC §13: the key a keyed create sent; absent (null) on any other request.
                "idempotencyKey" => error.idempotency_key().map_or(Value::Null, Value::from),
                "confirmationPeople.0.id" => {
                    let Some(first) = error.confirmation_people().and_then(<[_]>::first) else {
                        return Err("Expected error.confirmationPeople.0.id, but confirmation people were absent".to_string());
                    };
                    Value::from(first.id)
                }
                "contentVersion" => error
                    .conflicting_content_version()
                    .map_or(Value::Null, Value::from),
                other => return Err(format!("Unknown error field: {other}")),
            };
            compare_values(&format!("error.{path}"), &assertion.expected, &actual)
        }
        "headerInjected" => {
            let name = &assertion.path;
            let expected = expected_string(assertion)?;
            let (i, index) = pick(assertion, recorded.headers.len(), || {
                format!("Expected header {name}={expected:?}")
            })?;
            let actual = header_value(&recorded.headers[i], name);
            if actual == expected {
                Ok(())
            } else {
                Err(format!(
                    "Expected header {name}={expected:?} on request index {index}, got {actual:?}"
                ))
            }
        }
        "headerPresent" => {
            let name = &assertion.path;
            let (i, index) = pick(assertion, recorded.headers.len(), || {
                format!("Expected header {name}")
            })?;
            if header_value(&recorded.headers[i], name).is_empty() {
                Err(format!(
                    "Expected header {name} on request index {index}, but it was empty or missing"
                ))
            } else {
                Ok(())
            }
        }
        "headerAbsent" => {
            let name = &assertion.path;
            let (i, index) = pick(assertion, recorded.headers.len(), || {
                format!("Expected header {name} absent")
            })?;
            // Present-with-empty-value must fail an absence assertion too, so this counts
            // entries rather than reading a value.
            let values: Vec<_> = recorded.headers[i].get_all(name).iter().collect();
            if values.is_empty() {
                Ok(())
            } else {
                Err(format!(
                    "Expected header {name} absent on request index {index}, got {values:?}"
                ))
            }
        }
        "requestBodyRaw" => {
            let expected = expected_bytes(assertion)?;
            let (i, index) = pick(assertion, recorded.raw_bodies.len(), || {
                "Expected raw request body".to_string()
            })?;
            let actual = &recorded.raw_bodies[i];
            if actual.as_ref() == expected.as_slice() {
                Ok(())
            } else {
                Err(format!(
                    "Expected raw request body on request index {index} to be {:?} ({} bytes), got {:?} ({} bytes)",
                    String::from_utf8_lossy(&expected),
                    expected.len(),
                    String::from_utf8_lossy(actual),
                    actual.len()
                ))
            }
        }
        "requestHeaderSame" => check_header_same(assertion, recorded),
        "requestHeaderValue" => {
            let name = &assertion.path;
            let expected = expected_string(assertion)?;
            let (i, index) = pick(assertion, recorded.headers.len(), || {
                format!("Expected request header {name}={expected:?}")
            })?;
            // HeaderMap lookups are case-insensitive. The header must appear
            // exactly once (SPEC §19): a repeated one fails.
            let values: Vec<_> = recorded.headers[i].get_all(name.as_str()).iter().collect();
            match values.as_slice() {
                [] => Err(format!(
                    "Expected request header {name}={expected:?} on request index {index}, but it was absent"
                )),
                [_, _, ..] => Err(format!(
                    "Expected request header {name}={expected:?} once on request index {index}, but it was sent {} times",
                    values.len()
                )),
                [value] => {
                    let actual = String::from_utf8_lossy(value.as_bytes());
                    if actual == expected {
                        Ok(())
                    } else {
                        Err(format!(
                            "Expected request header {name}={expected:?} on request index {index}, got {actual:?}"
                        ))
                    }
                }
            }
        }
        "headerValue" => {
            // Checks the fixture's own first mock response, as the Go runner does; SDK-parsed
            // values are what responseMeta is for.
            let name = &assertion.path;
            let expected = expected_string(assertion)?;
            let Some(first) = run.case.mock_responses.first() else {
                return Err(format!(
                    "Expected response header {name}={expected:?}, but no mock responses defined"
                ));
            };
            let actual = first
                .headers
                .iter()
                .find(|(header, _)| header.eq_ignore_ascii_case(name))
                .map(|(_, value)| value.as_str())
                .unwrap_or_default();
            if actual == expected {
                Ok(())
            } else {
                Err(format!(
                    "Expected response header {name}={expected:?}, got {actual:?}"
                ))
            }
        }
        "responseMeta" => {
            let path = &assertion.path;
            let meta = match run.outcome {
                Ok(outcome) => outcome.meta(),
                Err(error) => return Err(format!("Expected response meta {path}, got: {error}")),
            };
            let Some(meta) = meta else {
                return Err(format!(
                    "Expected response meta {path}, but no metadata returned"
                ));
            };
            let actual = meta.get(path).ok_or_else(|| {
                format!("Expected response meta {path}, but field not present in metadata")
            })?;
            compare_values(&format!("meta.{path}"), &assertion.expected, actual)
        }
        "requestScheme" => {
            let expected = expected_string(assertion)?;
            if expected == "https" && sdk_error.is_none() {
                Err("Expected HTTPS enforcement error, but request succeeded over HTTP".to_string())
            } else {
                Ok(())
            }
        }
        "urlOrigin" => check_url_origin(
            expected_string(assertion)?,
            recorded.count(),
            sdk_error.is_some(),
        )
        .map_or(Ok(()), Err),
        "requestQueryAbsent" => {
            check_request_query_absent(&recorded.urls, &assertion.path, index_of(assertion))
                .map_or(Ok(()), Err)
        }
        "foreignRequestCount" => {
            check_foreign_request_count(recorded.foreign_count, &assertion.expected, assertion.max)
                .map_or(Ok(()), Err)
        }
        kind => Err(format!("Unknown assertion type: {kind}")),
    }
}

/// One `requestQueryAbsent` assertion (SPEC §19): the request at `index` (negative counts
/// from the end) carries no query parameter named `name`. A parameter present with an empty
/// value (`page=`) is present. An index past the recorded requests fails rather than
/// passing vacuously. `urls` are the URLs the SDK sent.
pub fn check_request_query_absent(urls: &[String], name: &str, index: i64) -> Option<String> {
    let Some(i) = resolve_index(index, urls.len()) else {
        return Some(format!(
            "Expected query parameter {name:?} absent on request index {index}, but only {} requests were recorded",
            urls.len()
        ));
    };
    let query = urls[i].split_once('?').map_or("", |(_, query)| query);
    let query = query.split_once('#').map_or(query, |(query, _)| query);
    let values: Vec<String> = url::form_urlencoded::parse(query.as_bytes())
        .filter(|(key, _)| key == name)
        .map(|(_, value)| value.into_owned())
        .collect();
    if values.is_empty() {
        None
    } else {
        Some(format!(
            "Expected query parameter {name:?} absent on request index {index}, got {values:?}"
        ))
    }
}

/// One `foreignRequestCount` assertion (SPEC §19): the second mock origin received exactly
/// `expected` requests or, with no `expected`, at most `max`.
pub fn check_foreign_request_count(count: usize, expected: &Value, max: f64) -> Option<String> {
    let count_f = f64::from(u32::try_from(count).unwrap_or(u32::MAX));
    match expected {
        Value::Null => (count_f > max)
            .then(|| format!("Expected at most {max} requests to the foreign origin, got {count}")),
        Value::Number(n) => match n.as_i64().or_else(|| n.as_f64().and_then(integral)) {
            Some(want) if i64::try_from(count).is_ok_and(|count| count == want) => None,
            Some(want) => Some(format!(
                "Expected {want} requests to the foreign origin, got {count}"
            )),
            None => Some(format!(
                "foreignRequestCount expected must be an integer, got {expected}"
            )),
        },
        other => Some(format!(
            "foreignRequestCount expected must be an integer, got {other}"
        )),
    }
}

/// One `urlOrigin` assertion: `None` when it holds, else the failure message.
///
/// "rejected" means the foreign link was not followed (one request) AND the operation
/// raised. That second half is what SPEC §8 "Single-Page Reads" step 5 requires of a
/// page read: a sibling that hands the cross-origin next link back as its continuation
/// makes exactly one request, so the count alone passes it. Unlike the other runners,
/// which ask it of `page-read` cases only, this runner has always required the error of
/// walks too, since the Rust walk raises on a cross-origin Link; that stays.
fn check_url_origin(expected: &str, request_count: usize, raised: bool) -> Option<String> {
    if expected != "rejected" {
        None
    } else if request_count > 1 {
        Some(format!(
            "Expected cross-origin URL rejection (1 request), but {request_count} requests were made"
        ))
    } else if !raised {
        Some("Expected cross-origin URL rejection, but the operation succeeded".to_string())
    } else {
        None
    }
}

/// `requestHeaderSame`: the header on both requests, once each, and `expected` saying
/// whether the two values are equal — a minted value no fixture can spell.
pub fn check_header_same(assertion: &Assertion, recorded: &Recorded) -> Result<(), String> {
    let name = &assertion.path;
    let Some(same) = assertion.expected.as_bool() else {
        return Err(format!(
            "requestHeaderSame expects a boolean, got {}",
            assertion.expected
        ));
    };
    let Some(other) = assertion.other_index else {
        return Err("requestHeaderSame names no otherIndex".to_string());
    };
    let n = recorded.headers.len();
    let value = |index: i64| -> Result<&[u8], String> {
        let i = resolve_index(index, n).ok_or_else(|| {
            format!(
                "Expected request header {name} on request index {index}, but only {n} requests were recorded"
            )
        })?;
        let values: Vec<_> = recorded.headers[i].get_all(name.as_str()).iter().collect();
        match values.as_slice() {
            [value] => Ok(value.as_bytes()),
            [] => Err(format!(
                "Expected request header {name} on request index {index}, but it was absent"
            )),
            _ => Err(format!(
                "Expected request header {name} once on request index {index}, but it was sent {} times",
                values.len()
            )),
        }
    };
    let index = index_of(assertion);
    let (first, second) = (value(index)?, value(other)?);
    if (first == second) == same {
        Ok(())
    } else {
        Err(format!(
            "Expected request header {name} on requests {index} and {other} to be {}, got {:?} and {:?}",
            if same { "the same" } else { "different" },
            String::from_utf8_lossy(first),
            String::from_utf8_lossy(second)
        ))
    }
}

fn pick(
    assertion: &Assertion,
    n: usize,
    what: impl Fn() -> String,
) -> Result<(usize, i64), String> {
    let index = index_of(assertion);
    resolve_index(index, n).map(|i| (i, index)).ok_or_else(|| {
        format!(
            "{} on request index {index}, but only {n} requests were recorded",
            what()
        )
    })
}

/// `requestBodyRaw`'s expected bytes: `expected` is a string, read as UTF-8 or, with
/// `"encoding": "base64"`, decoded as standard base64.
fn expected_bytes(assertion: &Assertion) -> Result<Vec<u8>, String> {
    let Value::String(text) = &assertion.expected else {
        return Err(format!(
            "requestBodyRaw expects a string, got {}",
            assertion.expected
        ));
    };
    match assertion.encoding.as_str() {
        "" | "utf8" => Ok(text.as_bytes().to_vec()),
        "base64" => decode_base64(text)
            .ok_or_else(|| format!("requestBodyRaw expected {text:?} is not standard base64")),
        other => Err(format!(
            "requestBodyRaw encoding {other:?} is neither utf8 nor base64"
        )),
    }
}

/// Standard (RFC 4648 §4) base64 with `=` padding; `None` for anything else.
fn decode_base64(text: &str) -> Option<Vec<u8>> {
    fn sextet(byte: u8) -> Option<u32> {
        match byte {
            b'A'..=b'Z' => Some(u32::from(byte - b'A')),
            b'a'..=b'z' => Some(u32::from(byte - b'a') + 26),
            b'0'..=b'9' => Some(u32::from(byte - b'0') + 52),
            b'+' => Some(62),
            b'/' => Some(63),
            _ => None,
        }
    }
    let bytes = text.as_bytes();
    if !bytes.len().is_multiple_of(4) {
        return None;
    }
    let mut out = Vec::with_capacity(bytes.len() / 4 * 3);
    let quads = bytes.chunks(4).count();
    for (n, quad) in bytes.chunks(4).enumerate() {
        let padding = quad.iter().rev().take_while(|byte| **byte == b'=').count();
        if padding > 2 || (padding > 0 && n + 1 != quads) {
            return None;
        }
        let mut word = 0u32;
        for byte in &quad[..4 - padding] {
            word = (word << 6) | sextet(*byte)?;
        }
        word <<= 6 * padding;
        let decoded = word.to_be_bytes();
        out.extend_from_slice(&decoded[1..4 - padding]);
    }
    Some(out)
}

fn header_value<'a>(headers: &'a HeaderMap, name: &str) -> &'a str {
    headers
        .get(name)
        .and_then(|value| value.to_str().ok())
        .unwrap_or_default()
}

fn expected_int(assertion: &Assertion) -> Result<i64, String> {
    match &assertion.expected {
        Value::Number(n) => n
            .as_i64()
            .or_else(|| n.as_f64().and_then(integral))
            .ok_or_else(|| {
                format!(
                    "{}: expected an integer, got {}",
                    assertion.kind, assertion.expected
                )
            }),
        other => Err(format!(
            "{}: expected an integer, got {other}",
            assertion.kind
        )),
    }
}

/// An integral float as the integer it spells; anything fractional or out of range is not
/// an integer the fixture meant.
fn integral(f: f64) -> Option<i64> {
    if f.is_finite() && f.fract() == 0.0 && f.abs() < 9_007_199_254_740_992.0 {
        #[allow(clippy::cast_possible_truncation)]
        Some(f as i64)
    } else {
        None
    }
}

/// The query string of a recorded request URL (without its fragment), or "".
fn query_of(url: &str) -> &str {
    let url = url.split_once('#').map_or(url, |(before, _)| before);
    url.split_once('?').map_or("", |(_, query)| query)
}

/// Validates one `requestQueryParam` assertion against a raw query string. A string
/// `expected` compares the parameter's first value, an array compares every value in
/// order, and a parameter the request did not carry fails.
fn check_query_param(query: &str, name: &str, expected: &Value) -> Result<(), String> {
    let actual: Vec<String> = url::form_urlencoded::parse(query.as_bytes())
        .filter(|(key, _)| key == name)
        .map(|(_, value)| value.into_owned())
        .collect();
    let text = |value: &Value| match value {
        Value::String(text) => text.clone(),
        other => other.to_string(),
    };
    match (actual.first(), expected) {
        (None, _) => Err(format!(
            "Expected query parameter {name:?}, but the request did not carry it"
        )),
        (Some(_), Value::Array(items)) => {
            let want: Vec<String> = items.iter().map(text).collect();
            if actual == want {
                Ok(())
            } else {
                Err(format!(
                    "Expected query parameter {name:?} = {want:?}, got {actual:?}"
                ))
            }
        }
        (Some(first), other) => {
            let want = text(other);
            if *first == want {
                Ok(())
            } else {
                Err(format!(
                    "Expected query parameter {name:?} = {want:?}, got {first:?}"
                ))
            }
        }
    }
}

fn expected_string(assertion: &Assertion) -> Result<&str, String> {
    match &assertion.expected {
        Value::String(text) => Ok(text),
        other => Err(format!(
            "{}: expected a string, got {other}",
            assertion.kind
        )),
    }
}

/// Walks a JSON value by a dot-separated path. A literal key is tried first, so a
/// top-level key containing a dot still resolves; then each segment descends, reading
/// integer segments as array indexes.
pub fn lookup<'a>(value: &'a Value, path: &str) -> Option<&'a Value> {
    if let Value::Object(fields) = value
        && let Some(direct) = fields.get(path)
    {
        return Some(direct);
    }
    let mut current = value;
    for segment in path.split('.') {
        current = match current {
            Value::Object(fields) => fields.get(segment)?,
            Value::Array(items) => items.get(segment.parse::<usize>().ok()?)?,
            _ => return None,
        };
    }
    Some(current)
}

/// Compares an expected fixture value with a value read off a decoded model or an error
/// field — integers exactly (large ids included), floats numerically, and a number or
/// bool against its string rendering, as the Go runner's compareValues does for values
/// that arrive through `%v`. Request bodies are NOT compared this way; see requestBody.
pub fn compare_values(label: &str, expected: &Value, actual: &Value) -> Result<(), String> {
    if json_equal(expected, actual) {
        Ok(())
    } else {
        Err(format!("Expected {label} = {expected}, got {actual}"))
    }
}

/// Names the recording-summary composite's own reasons for the `errorType` assertion, so a
/// fixture can pin that "unresolved" is neither an API read failure nor incomplete
/// discovery — an identity the message text cannot carry. The names are the fixture's
/// vocabulary; this maps the Rust SDK's error kinds onto them (SPEC §18, Appendix F).
pub fn semantic_error_type(error: &Error) -> Option<&'static str> {
    if let Some(filing) = FilingError::of(error) {
        return match filing {
            FilingError::Refused(_) => Some("filing_refused"),
            FilingError::MayHaveStarted(_) => Some("filing_may_have_started"),
            FilingError::Failed(_) => Some("filing_failed"),
            FilingError::Unsettled { .. } => Some("filing_unsettled"),
            _ => None,
        };
    }
    match RecordingSummaryError::of(error)? {
        RecordingSummaryError::Unresolved(_) => Some("recording_unresolved"),
        RecordingSummaryError::CampfireDiscoveryIncomplete { .. } => {
            Some("campfire_discovery_incomplete")
        }
        RecordingSummaryError::NoRecordingType { .. } => Some("no_recording_type"),
        RecordingSummaryError::UnknownRecordingType { .. } => Some("unknown_recording_type"),
        RecordingSummaryError::BucketMismatch { .. } => Some("bucket_mismatch"),
        // The enum is non-exhaustive: a reason added upstream has no fixture vocabulary
        // yet, and answering its canonical code is the honest fallback.
        _ => None,
    }
}

pub fn json_equal(expected: &Value, actual: &Value) -> bool {
    // Two RFC 3339 timestamps compare as instants, so a fixture can pin a time without
    // making any one language's rendering the contract: "2024-01-20T15:30:00.000-06:00" and
    // "2024-01-20T21:30:00Z" agree.
    if let (Value::String(expected), Value::String(actual)) = (expected, actual)
        && let (Ok(expected), Ok(actual)) =
            (expected.parse::<Timestamp>(), actual.parse::<Timestamp>())
    {
        return expected == actual;
    }
    match (expected, actual) {
        (Value::Number(a), Value::Number(b)) => {
            if let (Some(a), Some(b)) = (a.as_i64(), b.as_i64()) {
                a == b
            } else if let (Some(a), Some(b)) = (a.as_u64(), b.as_u64()) {
                a == b
            } else {
                a.as_f64() == b.as_f64()
            }
        }
        (Value::Number(a), Value::String(b)) | (Value::String(b), Value::Number(a)) => {
            a.to_string() == *b
        }
        (Value::String(a), Value::Bool(b)) | (Value::Bool(b), Value::String(a)) => {
            a == &b.to_string()
        }
        _ => expected == actual,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;
    use std::time::Instant;

    #[test]
    fn query_param_compares_first_or_all_values_and_fails_when_missing() {
        let query = query_of(
            "http://localhost/999/search.json?q=hello&ids%5B%5D=1&ids%5B%5D=2&blank=#frag",
        );
        assert!(check_query_param(query, "q", &json!("hello")).is_ok());
        assert!(check_query_param(query, "q", &json!("bye")).is_err());
        assert!(check_query_param(query, "ids[]", &json!(["1", "2"])).is_ok());
        assert!(check_query_param(query, "ids[]", &json!(["2", "1"])).is_err());
        assert!(check_query_param(query, "ids[]", &json!(["1"])).is_err());
        assert!(check_query_param(query, "ids[]", &json!("1")).is_ok());
        assert!(check_query_param(query, "blank", &json!("")).is_ok());
        assert!(check_query_param(query, "absent", &json!("")).is_err());
        assert!(check_query_param(query, "absent", &json!([])).is_err());
        assert!(check_query_param(query_of("/999/search.json"), "q", &json!("hello")).is_err());
    }

    #[test]
    fn index_resolves_negative_from_the_end_and_refuses_past_end() {
        assert_eq!(resolve_index(0, 3), Some(0));
        assert_eq!(resolve_index(-1, 3), Some(2));
        assert_eq!(resolve_index(3, 3), None);
        assert_eq!(resolve_index(-4, 3), None);
        assert_eq!(resolve_index(0, 0), None);
    }

    fn times(gaps_ms: &[u64]) -> Vec<Instant> {
        let start = Instant::now();
        let mut out = vec![start];
        let mut at = start;
        for gap in gaps_ms {
            at += Duration::from_millis(*gap);
            out.push(at);
        }
        out
    }

    #[test]
    fn request_query_absent_reads_presence_and_never_passes_vacuously() {
        let urls = [
            "https://3.basecampapi.com/999/projects.json".to_string(),
            "https://3.basecampapi.com/999/projects.json?page=2".to_string(),
            "https://3.basecampapi.com/999/projects.json?status=active&page=".to_string(),
        ];
        assert_eq!(check_request_query_absent(&urls, "page", 0), None);
        assert!(check_request_query_absent(&urls, "page", 1).is_some());
        // Present with an empty value is present.
        assert!(check_request_query_absent(&urls, "page", -1).is_some());
        assert!(check_request_query_absent(&urls, "page", 2).is_some());
        assert_eq!(check_request_query_absent(&urls, "status", 1), None);
        // Past the recorded requests fails, either end.
        assert!(check_request_query_absent(&urls, "page", 3).is_some());
        assert!(check_request_query_absent(&urls, "page", -4).is_some());
        assert!(check_request_query_absent(&[], "page", 0).is_some());
    }

    #[test]
    fn foreign_request_count_is_exact_with_expected_and_bounded_with_max() {
        use serde_json::json;
        assert_eq!(check_foreign_request_count(0, &json!(0), 0.0), None);
        assert!(check_foreign_request_count(1, &json!(0), 0.0).is_some());
        assert!(check_foreign_request_count(0, &json!(1), 0.0).is_some());
        // expected wins over max.
        assert!(check_foreign_request_count(1, &json!(0), 5.0).is_some());
        assert_eq!(check_foreign_request_count(0, &Value::Null, 1.0), None);
        assert_eq!(check_foreign_request_count(1, &Value::Null, 1.0), None);
        assert!(check_foreign_request_count(2, &Value::Null, 1.0).is_some());
        // A non-integer expected fails.
        assert!(check_foreign_request_count(0, &json!("0"), 0.0).is_some());
        assert!(check_foreign_request_count(0, &json!(0.5), 0.0).is_some());
    }

    #[test]
    fn delay_gaps_never_pass_vacuously() {
        let one_request = times(&[]);
        assert!(
            check_delay_gaps(&one_request, Duration::from_millis(10), None)
                .unwrap()
                .contains("only 1 request(s)")
        );
        assert!(
            check_delay_gaps(&one_request, Duration::from_millis(10), Some(0))
                .unwrap()
                .contains("only 1 request(s)")
        );
        assert!(check_delay_gaps(&times(&[50]), Duration::from_millis(10), Some(1)).is_some());
        assert!(check_delay_gaps(&times(&[50]), Duration::from_millis(10), Some(-1)).is_some());
    }

    #[test]
    fn delay_gaps_hold_every_gap_without_an_index_and_one_with() {
        let t = times(&[50, 5]);
        assert!(
            check_delay_gaps(&t, Duration::from_millis(10), None)
                .unwrap()
                .contains("gap 1")
        );
        assert_eq!(
            check_delay_gaps(&t, Duration::from_millis(10), Some(0)),
            None
        );
        assert!(check_delay_gaps(&t, Duration::from_millis(10), Some(1)).is_some());
    }

    #[test]
    fn error_raised_fails_only_on_success() {
        assert_eq!(error_raised_failure(true), None);
        assert!(error_raised_failure(false).is_some());
    }

    #[test]
    fn request_count_is_exact_and_suppressed_only_by_the_link_header_tag() {
        assert_eq!(check_request_count(2, 2), None);
        assert!(check_request_count(3, 2).is_some());
        assert!(request_count_applies(&["pagination".to_string()]));
        assert!(!request_count_applies(&["link-header".to_string()]));
        assert!(request_count_applies(&[
            "link-header".to_string(),
            "page-read".to_string()
        ]));
    }

    // A page read must raise on a cross-origin next link (SPEC §8 "Single-Page Reads",
    // step 5): one request alone passes a sibling that returned the foreign link as its
    // continuation.
    #[test]
    fn url_origin_rejected_requires_an_error_and_one_request() {
        assert!(check_url_origin("rejected", 1, false).is_some());
        assert_eq!(check_url_origin("rejected", 1, true), None);
        assert!(check_url_origin("rejected", 2, true).is_some());
        assert_eq!(check_url_origin("allowed", 2, false), None);
    }

    #[test]
    fn request_bodies_compare_by_canonical_json() {
        let case: TestCase = serde_json::from_value(json!({
            "name": "a", "method": "PUT",
            "assertions": [{"type": "requestBody", "path": "position", "expected": 42}]
        }))
        .unwrap();
        let mut recorded = Recorded::default();
        recorded.methods.push("PUT".into());
        recorded.bodies.push(Some(json!({"position": "42"})));
        let run = Run {
            case: &case,
            outcome: &Ok(Outcome::Unit),
            recorded: &recorded,
            own_start: 0,
        };
        assert!(
            check_all(&run)
                .unwrap_err()
                .contains("Expected request body position = 42")
        );
        recorded.bodies[0] = Some(json!({"position": 42}));
        let run = Run {
            case: &case,
            outcome: &Ok(Outcome::Unit),
            recorded: &recorded,
            own_start: 0,
        };
        assert_eq!(check_all(&run), Ok(()));
    }

    #[test]
    fn a_path_less_request_body_assertion_pins_the_whole_body() {
        let case: TestCase = serde_json::from_value(json!({
            "name": "a", "method": "PUT",
            "assertions": [{"type": "requestBody", "expected": {"summary": "Team Meeting"}}]
        }))
        .unwrap();
        let mut recorded = Recorded::default();
        recorded.methods.push("PUT".into());
        recorded
            .bodies
            .push(Some(json!({"summary": "Team Meeting", "all_day": false})));
        let run = Run {
            case: &case,
            outcome: &Ok(Outcome::Unit),
            recorded: &recorded,
            own_start: 0,
        };
        assert!(
            check_all(&run)
                .unwrap_err()
                .contains("Expected request body on request index 0 to equal")
        );
        recorded.bodies[0] = Some(json!({"summary": "Team Meeting"}));
        let run = Run {
            case: &case,
            outcome: &Ok(Outcome::Unit),
            recorded: &recorded,
            own_start: 0,
        };
        assert_eq!(check_all(&run), Ok(()));
    }

    fn put_case(assertion: &Value) -> TestCase {
        serde_json::from_value(json!({
            "name": "a", "method": "PUT", "assertions": [assertion]
        }))
        .unwrap()
    }

    fn check_one(case: &TestCase, recorded: &Recorded) -> Result<(), String> {
        check_all(&Run {
            case,
            outcome: &Ok(Outcome::Unit),
            recorded,
            own_start: 0,
        })
    }

    #[test]
    fn request_body_raw_compares_bytes_by_index_and_encoding() {
        let mut recorded = Recorded::default();
        for body in [&b"{}"[..], b"hello upload"] {
            recorded.methods.push("PUT".into());
            recorded.bodies.push(None);
            recorded
                .raw_bodies
                .push(bytes::Bytes::copy_from_slice(body));
            recorded.headers.push(HeaderMap::new());
        }
        let utf8 =
            put_case(&json!({"type": "requestBodyRaw", "index": -1, "expected": "hello upload"}));
        assert_eq!(check_one(&utf8, &recorded), Ok(()));
        let base64 = put_case(&json!({
            "type": "requestBodyRaw", "index": 1, "expected": "aGVsbG8gdXBsb2Fk", "encoding": "base64"
        }));
        assert_eq!(check_one(&base64, &recorded), Ok(()));
        let first = put_case(&json!({"type": "requestBodyRaw", "expected": "hello upload"}));
        assert!(
            check_one(&first, &recorded)
                .unwrap_err()
                .contains("request index 0")
        );
        let past = put_case(&json!({"type": "requestBodyRaw", "index": 2, "expected": ""}));
        assert!(
            check_one(&past, &recorded)
                .unwrap_err()
                .contains("only 2 requests")
        );
        recorded.raw_bodies[0] = bytes::Bytes::new();
        let empty = put_case(&json!({"type": "requestBodyRaw", "expected": ""}));
        assert_eq!(check_one(&empty, &recorded), Ok(()));
        // Bytes, not a lossy decode: 0xff is not U+FFFD (ef bf bd).
        recorded.raw_bodies[0] = bytes::Bytes::from_static(&[0xff]);
        let replacement =
            put_case(&json!({"type": "requestBodyRaw", "index": 0, "expected": "\u{FFFD}"}));
        assert!(check_one(&replacement, &recorded).is_err());
    }

    #[test]
    fn base64_decodes_standard_padding_and_refuses_the_rest() {
        assert_eq!(decode_base64(""), Some(vec![]));
        assert_eq!(decode_base64("Zg=="), Some(b"f".to_vec()));
        assert_eq!(decode_base64("Zm8="), Some(b"fo".to_vec()));
        assert_eq!(decode_base64("Zm9v"), Some(b"foo".to_vec()));
        assert_eq!(decode_base64("Zm9vYmE="), Some(b"fooba".to_vec()));
        assert_eq!(decode_base64("Zg="), None);
        assert_eq!(decode_base64("Zg==Zm9v"), None);
        assert_eq!(decode_base64("Zm9-"), None);
    }

    #[test]
    fn request_header_value_matches_case_insensitively_and_fails_when_absent() {
        let mut recorded = Recorded::default();
        let mut headers = HeaderMap::new();
        headers.insert("content-type", "image/png".parse().unwrap());
        for headers in [HeaderMap::new(), headers] {
            recorded.methods.push("PUT".into());
            recorded.bodies.push(None);
            recorded.raw_bodies.push(bytes::Bytes::new());
            recorded.headers.push(headers);
        }
        let last = put_case(&json!({
            "type": "requestHeaderValue", "index": -1, "path": "Content-Type", "expected": "image/png"
        }));
        assert_eq!(check_one(&last, &recorded), Ok(()));
        let wrong = put_case(&json!({
            "type": "requestHeaderValue", "index": 1, "path": "content-type", "expected": "image/jpeg"
        }));
        assert!(
            check_one(&wrong, &recorded)
                .unwrap_err()
                .contains("got \"image/png\"")
        );
        let absent = put_case(&json!({
            "type": "requestHeaderValue", "path": "Content-Type", "expected": "image/png"
        }));
        assert!(
            check_one(&absent, &recorded)
                .unwrap_err()
                .contains("absent")
        );
        let mut repeated = recorded.clone();
        let last_headers = repeated.headers.last_mut().unwrap();
        last_headers.append("content-type", "image/jpeg".parse().unwrap());
        assert!(
            check_one(&last, &repeated)
                .unwrap_err()
                .contains("sent 2 times")
        );
        let past = put_case(&json!({
            "type": "requestHeaderValue", "index": 5, "path": "Content-Type", "expected": "image/png"
        }));
        assert!(
            check_one(&past, &recorded)
                .unwrap_err()
                .contains("only 2 requests")
        );
    }

    #[test]
    fn large_integers_compare_exactly() {
        let big: Value = serde_json::from_str("9007199254740993").unwrap();
        let off: Value = serde_json::from_str("9007199254740992").unwrap();
        assert!(json_equal(&big, &big));
        assert!(!json_equal(&big, &off));
        assert!(json_equal(&json!(1), &json!(1.0)));
        assert!(json_equal(&json!("open"), &json!("open")));
    }

    #[test]
    fn lookup_prefers_a_literal_key_then_descends() {
        let value = json!({"a.b": 1, "a": {"b": 2}, "list": [{"id": 7}]});
        assert_eq!(lookup(&value, "a.b"), Some(&json!(1)));
        assert_eq!(lookup(&value, "list.0.id"), Some(&json!(7)));
        assert_eq!(lookup(&value, "missing"), None);
    }

    fn keyed(keys: &[Option<&[&'static str]>]) -> Recorded {
        let mut recorded = Recorded::default();
        for values in keys {
            recorded.methods.push("POST".into());
            let mut headers = HeaderMap::new();
            for value in values.unwrap_or_default() {
                headers.append(
                    "idempotency-key",
                    basecamp_sdk::http::HeaderValue::from_static(value),
                );
            }
            recorded.headers.push(headers);
        }
        recorded
    }

    fn post_case(assertion: &Value) -> TestCase {
        serde_json::from_value(json!({
            "name": "a", "method": "POST", "assertions": [assertion]
        }))
        .unwrap()
    }

    fn same(index: i64, other: i64, expected: bool) -> TestCase {
        post_case(&json!({
            "type": "requestHeaderSame", "path": "Idempotency-Key",
            "index": index, "otherIndex": other, "expected": expected
        }))
    }

    #[test]
    fn request_header_same_compares_two_requests_values() {
        let recorded = keyed(&[Some(&["\"a\""]), Some(&["\"b\""]), Some(&["\"b\""])]);
        assert_eq!(check_one(&same(1, 2, true), &recorded), Ok(()));
        assert_eq!(check_one(&same(0, -1, false), &recorded), Ok(()));
        assert!(
            check_one(&same(0, 1, true), &recorded)
                .unwrap_err()
                .contains("to be the same, got \"\\\"a\\\"\" and \"\\\"b\\\"\"")
        );
        assert!(
            check_one(&same(1, 2, false), &recorded)
                .unwrap_err()
                .contains("to be different")
        );
        assert!(
            check_one(&same(0, 3, true), &recorded)
                .unwrap_err()
                .contains("only 3 requests were recorded")
        );
    }

    #[test]
    fn request_header_same_needs_the_header_once_on_both() {
        let recorded = keyed(&[Some(&["\"a\""]), None, Some(&["\"a\"", "\"a\""])]);
        assert!(
            check_one(&same(0, 1, false), &recorded)
                .unwrap_err()
                .contains("on request index 1, but it was absent")
        );
        assert!(
            check_one(&same(0, 2, true), &recorded)
                .unwrap_err()
                .contains("sent 2 times")
        );
        let no_other = post_case(&json!({
            "type": "requestHeaderSame", "path": "Idempotency-Key", "expected": true
        }));
        assert!(
            check_one(&no_other, &recorded)
                .unwrap_err()
                .contains("names no otherIndex")
        );
        let not_bool = post_case(&json!({
            "type": "requestHeaderSame", "path": "Idempotency-Key", "otherIndex": 0, "expected": "yes"
        }));
        assert!(
            check_one(&not_bool, &recorded)
                .unwrap_err()
                .contains("expects a boolean")
        );
    }

    #[test]
    fn the_implicit_method_check_reads_the_cases_own_first_request() {
        let mut recorded = Recorded::default();
        for method in ["POST", "PUT"] {
            recorded.methods.push(method.into());
            recorded.headers.push(HeaderMap::new());
        }
        let case: TestCase =
            serde_json::from_value(json!({"name": "a", "method": "PUT", "assertions": []}))
                .unwrap();
        let run = |own_start| {
            check_all(&Run {
                case: &case,
                outcome: &Ok(Outcome::Unit),
                recorded: &recorded,
                own_start,
            })
        };
        assert_eq!(run(1), Ok(()));
        assert!(run(0).unwrap_err().contains("got \"POST\""));
        // A case whose own call sent nothing (a refused key) has no method to check.
        assert_eq!(run(2), Ok(()));
    }
}
