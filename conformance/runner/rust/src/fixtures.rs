//! The shared case definitions under `conformance/tests/`, as this runner reads them.
//! Keys it does not read are ignored; the schema (`conformance/schema.json`) is enforced by
//! `make conformance-fixtures-check`, not here.

use std::collections::BTreeMap;

use serde::Deserialize;
use serde_json::{Map, Value};

pub type Params = Map<String, Value>;

#[derive(Debug, Default, Deserialize)]
#[serde(default, rename_all = "camelCase")]
pub struct TestCase {
    /// `mock` (the default) or `live`. An `Option` so an absent key stays distinguishable
    /// from `"mode": ""`, which is an unrecognized mode every runner refuses.
    pub mode: Option<String>,
    pub name: String,
    pub description: String,
    pub operation: String,
    pub method: String,
    pub path: String,
    pub path_params: Params,
    pub query_params: Params,
    pub request_body: Params,
    pub mock_responses: Vec<MockResponse>,
    pub assertions: Vec<Assertion>,
    pub tags: Vec<String>,
    pub config_overrides: ConfigOverrides,
    /// SPEC §13 per-call request options, attached to the case's call; absent is the
    /// empty default.
    pub request_options: Option<RequestOptionsFixture>,
    /// A page read's first continuation, passed to its page sibling verbatim (SPEC §8,
    /// Single-Page Reads).
    pub continuation: Option<String>,
    /// How many more times a page read is called with the previous page's `next`, stopping
    /// early on the last page.
    pub follow_next: Option<u64>,
    /// SPEC §24 link siblings only: the link handed to the sibling, a leading `{origin}`
    /// standing for the client's API origin.
    pub link: Option<String>,
    /// Calls made in order on the same client before the case's own (SPEC §13: what one
    /// call leaves on the client for the next). Their requests come first in the run.
    pub prior_calls: Vec<PriorCall>,
}

/// One of a case's `priorCalls`: an operation dispatched as a case's own is, its result
/// unasserted, a failure a fixture error.
#[derive(Debug, Default, Deserialize)]
#[serde(default, rename_all = "camelCase")]
pub struct PriorCall {
    pub operation: String,
    pub method: String,
    pub path: String,
    pub path_params: Params,
    pub query_params: Params,
    pub request_body: Params,
    pub request_options: Option<RequestOptionsFixture>,
}

impl PriorCall {
    /// The call as a case the dispatcher reads: only what it names, nothing else.
    pub fn as_case(&self) -> TestCase {
        TestCase {
            name: format!("prior call {}", self.operation),
            operation: self.operation.clone(),
            method: self.method.clone(),
            path: self.path.clone(),
            path_params: self.path_params.clone(),
            query_params: self.query_params.clone(),
            request_body: self.request_body.clone(),
            ..TestCase::default()
        }
    }
}

#[derive(Debug, Default, Deserialize)]
#[serde(default, rename_all = "camelCase")]
pub struct RequestOptionsFixture {
    /// Caller headers, name to value.
    pub headers: BTreeMap<String, String>,
    /// The opaque value the runner's probe transport reflects into `X-Conformance-Probe`.
    pub probe: Option<String>,
    /// SPEC §13 "Freshness mode": `automatic`, `require` or `omit`.
    pub freshness: Option<String>,
}

#[derive(Debug, Default, Deserialize)]
#[serde(default, rename_all = "camelCase")]
pub struct ConfigOverrides {
    pub base_url: Option<String>,
    pub max_pages: Option<u64>,
    pub max_items: Option<u64>,
    /// Pins the list operation to a single page (SPEC §8). Signed: zero and negatives are
    /// schema-legal and pin nothing, and a walk dispatch forwards them to the SDK.
    pub page: Option<i64>,
    /// The client-wide retry cap as a TOTAL attempt count (SPEC §2). An `Option` because
    /// `0` is the value this override exists for — "no retries, exactly one attempt" —
    /// and a plain integer would make it indistinguishable from absent.
    pub max_retries: Option<u32>,
    /// Hosts the client lets use plain HTTP (SPEC §9 Development Hosts), passed through
    /// `ClientBuilder::development_http_hosts`. No socket is involved, so a host that does
    /// not resolve is answered by the scripted transport like any other.
    pub development_http_hosts: Vec<String>,
    /// Web origins the client takes links on (SPEC §24), passed through
    /// `ClientBuilder::web_origins`.
    pub web_origins: Vec<String>,
    /// Whether the SDK's `ETag` store is on. Read and ignored: this SDK has no store, so
    /// every read reaches the transport whatever the case asks.
    pub cache_enabled: Option<bool>,
}

#[derive(Debug, Default, Clone, Deserialize)]
#[serde(default, rename_all = "camelCase")]
pub struct MockResponse {
    pub status: u16,
    pub network_error: bool,
    pub headers: BTreeMap<String, String>,
    pub body: Option<Value>,
    pub delay: u64,
}

#[derive(Debug, Default, Deserialize)]
#[serde(default)]
pub struct Assertion {
    #[serde(rename = "type")]
    pub kind: String,
    pub expected: Value,
    pub min: f64,
    pub max: f64,
    pub path: String,
    /// Which captured request the assertion reads. Defaults to the first; negative
    /// values count from the end.
    pub index: Option<i64>,
    /// `requestHeaderSame` only: the second request compared, indexed as `index` is.
    #[serde(rename = "otherIndex")]
    pub other_index: Option<i64>,
    /// How `requestBodyRaw`'s `expected` spells the bytes: `utf8` (the default, also
    /// when empty) or `base64`.
    pub encoding: String,
}

impl TestCase {
    pub fn is_mock_mode(&self) -> bool {
        self.mode.as_deref().is_none_or(|mode| mode == "mock")
    }

    /// Whether any queued response carries a `rel="next"` Link, so the SDK will follow it
    /// and the transport should answer the overrun with an empty page rather than a 500.
    pub fn auto_paginates(&self) -> bool {
        self.mock_responses.iter().any(|response| {
            response.headers.iter().any(|(name, value)| {
                name.eq_ignore_ascii_case("link") && value.contains("rel=\"next\"")
            })
        })
    }
}

pub fn int64_param(params: &Params, key: &str) -> i64 {
    params.get(key).and_then(Value::as_i64).unwrap_or_default()
}

pub fn string_param(params: &Params, key: &str) -> String {
    params
        .get(key)
        .and_then(Value::as_str)
        .unwrap_or_default()
        .to_string()
}

/// The value when the key is present — an explicit empty string included, so a validation
/// case that sends `""` sends `""` — and `fallback` only when it is absent.
pub fn string_param_or(params: &Params, key: &str, fallback: &str) -> String {
    optional_string_param(params, key).unwrap_or_else(|| fallback.to_string())
}

/// The value only when the key is PRESENT, so "explicitly set to empty" stays distinct
/// from "not set" — the distinction every update and edit composite case turns on.
pub fn optional_string_param(params: &Params, key: &str) -> Option<String> {
    params.get(key).map(|value| match value {
        Value::String(text) => text.clone(),
        Value::Null => String::new(),
        other => other.to_string(),
    })
}

pub fn optional_bool_param(params: &Params, key: &str) -> Option<bool> {
    params.get(key).and_then(Value::as_bool)
}

/// Present-but-empty answers `Some(vec![])` (a clear); absent answers `None` (untouched).
pub fn optional_int64_list_param(params: &Params, key: &str) -> Option<Vec<i64>> {
    let values = params.get(key)?.as_array()?;
    Some(values.iter().filter_map(Value::as_i64).collect())
}

pub fn optional_string_list_param(params: &Params, key: &str) -> Option<Vec<String>> {
    let values = params.get(key)?.as_array()?;
    Some(
        values
            .iter()
            .filter_map(Value::as_str)
            .map(str::to_string)
            .collect(),
    )
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;

    fn params(value: &Value) -> Params {
        value.as_object().cloned().unwrap_or_default()
    }

    #[test]
    fn mode_absent_and_mock_are_mock_but_empty_is_not() {
        let absent: TestCase = serde_json::from_value(json!({"name": "a"})).unwrap();
        let mock: TestCase = serde_json::from_value(json!({"name": "a", "mode": "mock"})).unwrap();
        let empty: TestCase = serde_json::from_value(json!({"name": "a", "mode": ""})).unwrap();
        let live: TestCase = serde_json::from_value(json!({"name": "a", "mode": "live"})).unwrap();
        assert!(absent.is_mock_mode());
        assert!(mock.is_mock_mode());
        assert!(!empty.is_mock_mode());
        assert!(!live.is_mock_mode());
    }

    #[test]
    fn presence_bearing_params_distinguish_empty_from_absent() {
        let body = params(&json!({"title": "", "assignee_ids": [], "due_on": null}));
        assert_eq!(optional_string_param(&body, "title"), Some(String::new()));
        assert_eq!(optional_string_param(&body, "content"), None);
        assert_eq!(optional_string_param(&body, "due_on"), Some(String::new()));
        assert_eq!(
            optional_int64_list_param(&body, "assignee_ids"),
            Some(vec![])
        );
        assert_eq!(optional_int64_list_param(&body, "participant_ids"), None);
    }

    #[test]
    fn max_retries_zero_survives_as_zero() {
        let case: TestCase =
            serde_json::from_value(json!({"name": "a", "configOverrides": {"maxRetries": 0}}))
                .unwrap();
        assert_eq!(case.config_overrides.max_retries, Some(0));
        let absent: TestCase = serde_json::from_value(json!({"name": "a"})).unwrap();
        assert_eq!(absent.config_overrides.max_retries, None);
    }

    #[test]
    fn auto_paginates_reads_a_next_link_case_insensitively() {
        let case: TestCase = serde_json::from_value(json!({
            "name": "a",
            "mockResponses": [{"status": 200, "headers": {"LINK": "<http://x/p?page=2>; rel=\"next\""}}]
        }))
        .unwrap();
        assert!(case.auto_paginates());
        let plain: TestCase = serde_json::from_value(json!({
            "name": "a", "mockResponses": [{"status": 200, "headers": {"Link": "<http://x>; rel=\"prev\""}}]
        }))
        .unwrap();
        assert!(!plain.auto_paginates());
    }
}
