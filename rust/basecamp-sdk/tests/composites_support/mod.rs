//! A runner for the SPEC §18 composite fixtures under `conformance/tests/`: each case's
//! mock responses are served in order, the typed SDK call runs against them, and every
//! assertion the fixture states is checked as written. The fixture is the contract; the
//! test file supplies only the call.

#![allow(dead_code, unreachable_pub)]

use std::future::Future;
use std::path::Path;

use basecamp_sdk::{AccountClient, Client, Config, Error};
use serde_json::Value;
use wiremock::matchers::any;
use wiremock::{Mock, MockServer, Request, ResponseTemplate};

/// Runs one named case of a fixture file and hands back what the call answered, after
/// the fixture's assertions have all held.
pub async fn run<F, Fut, T>(fixture: &str, name: &str, call: F) -> Result<T, Error>
where
    F: FnOnce(AccountClient) -> Fut,
    Fut: Future<Output = Result<T, Error>>,
{
    run_recording(fixture, name, call).await.0
}

/// [`run`], also handing back every request the call made, for assertions the fixture
/// does not state.
pub async fn run_recording<F, Fut, T>(
    fixture: &str,
    name: &str,
    call: F,
) -> (Result<T, Error>, Vec<Request>)
where
    F: FnOnce(AccountClient) -> Fut,
    Fut: Future<Output = Result<T, Error>>,
{
    let case = load(fixture, name);
    let (outcome, requests) = serve(&case, call).await;
    let assertions = case["assertions"].as_array().expect("assertions is a list");
    for assertion in assertions {
        check(assertion, &requests, outcome.as_ref().err());
    }
    (outcome, requests)
}

/// Serves a named case's mock responses to the call WITHOUT checking its assertions, and
/// hands back the JSON body of every request it made: for a body the fixture does not
/// state, sent by a call the case's responses still answer.
pub async fn sent_bodies<F, Fut, T>(
    fixture: &str,
    name: &str,
    call: F,
) -> (Result<T, Error>, Vec<Value>)
where
    F: FnOnce(AccountClient) -> Fut,
    Fut: Future<Output = Result<T, Error>>,
{
    let (outcome, requests) = serve(&load(fixture, name), call).await;
    let bodies = requests
        .iter()
        .map(|request| serde_json::from_slice(&request.body).unwrap_or(Value::Null))
        .collect();
    (outcome, bodies)
}

async fn serve<F, Fut, T>(case: &Value, call: F) -> (Result<T, Error>, Vec<Request>)
where
    F: FnOnce(AccountClient) -> Fut,
    Fut: Future<Output = Result<T, Error>>,
{
    let server = MockServer::start().await;
    let mocks = case["mockResponses"]
        .as_array()
        .expect("mockResponses is a list");
    for (index, mock) in mocks.iter().enumerate() {
        Mock::given(any())
            .respond_with(template(mock))
            .up_to_n_times(1)
            .with_priority(u8::try_from(index + 1).expect("fewer than 255 mocks"))
            .mount(&server)
            .await;
    }
    let outcome = call(account(&server)).await;
    let requests = server.received_requests().await.unwrap_or_default();
    (outcome, requests)
}

fn load(fixture: &str, name: &str) -> Value {
    let path = Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../../conformance/tests")
        .join(format!("{fixture}.json"));
    let text = std::fs::read_to_string(&path)
        .unwrap_or_else(|error| panic!("{}: {error}", path.display()));
    let cases: Vec<Value> = serde_json::from_str(&text).expect("fixture is a JSON list");
    cases
        .into_iter()
        .find(|case| case["name"] == name)
        .unwrap_or_else(|| panic!("no case named {name:?} in {fixture}.json"))
}

fn account(server: &MockServer) -> AccountClient {
    Client::builder(Config::default().with_base_url(server.uri()))
        .access_token("test-token")
        .build()
        .expect("client")
        .for_account("999")
}

fn template(mock: &Value) -> ResponseTemplate {
    let status = u16::try_from(mock["status"].as_u64().expect("status")).expect("status fits");
    let headers = mock["headers"].as_object();
    let declared_type = headers
        .into_iter()
        .flatten()
        .find(|(name, _)| name.eq_ignore_ascii_case("content-type"))
        .and_then(|(_, value)| value.as_str());
    let mut template = match &mock["body"] {
        Value::Null => ResponseTemplate::new(status),
        Value::String(text) => ResponseTemplate::new(status).set_body_raw(
            text.as_bytes().to_vec(),
            declared_type.unwrap_or("text/plain"),
        ),
        body => ResponseTemplate::new(status).set_body_raw(
            serde_json::to_vec(body).expect("body serializes"),
            declared_type.unwrap_or("application/json"),
        ),
    };
    for (name, value) in headers.into_iter().flatten() {
        if !name.eq_ignore_ascii_case("content-type") {
            template = template.insert_header(name.as_str(), value.as_str().expect("header text"));
        }
    }
    template
}

/// `errorRaised`, and `statusCode`, which only a failed call surfaces here: a call's
/// success value is not the response.
fn check_error_raised(assertion: &Value, error: Option<&Error>) {
    assert!(error.is_some(), "expected an error");
    if assertion["type"] == "statusCode" {
        assert_eq!(
            error.and_then(Error::http_status).map(u64::from),
            assertion["expected"].as_u64(),
            "status code"
        );
    }
}

fn check(assertion: &Value, requests: &[Request], error: Option<&Error>) {
    let kind = assertion["type"].as_str().expect("assertion type");
    match kind {
        "requestCount" => assert_eq!(
            requests.len() as u64,
            assertion["expected"].as_u64().expect("count"),
            "request count"
        ),
        "requestMethod" => assert_eq!(
            request_at(requests, assertion).method.as_str(),
            assertion["expected"].as_str().expect("method"),
            "request method"
        ),
        "requestPath" => assert_eq!(
            request_at(requests, assertion).url.path(),
            assertion["expected"].as_str().expect("path"),
            "request path"
        ),
        "requestBody" => {
            // `path` names one member; absent, `expected` is the WHOLE body,
            // compared exactly, so a key the SDK added fails rather than
            // slipping past (conformance/schema.json).
            let body = body_of(request_at(requests, assertion));
            match assertion["path"].as_str() {
                Some(path) => assert_eq!(
                    member(&body, path),
                    Some(&assertion["expected"]),
                    "request body member {path}"
                ),
                None => assert_eq!(body, assertion["expected"], "request body"),
            }
        }
        "requestBodyAbsent" => {
            let path = assertion["path"].as_str().expect("body path");
            assert_eq!(
                member(&body_of(request_at(requests, assertion)), path),
                None,
                "request body member {path} should be absent"
            );
        }
        "headerPresent" | "headerAbsent" => {
            let name = assertion["path"].as_str().expect("header name");
            let present = request_at(requests, assertion).headers.get(name).is_some();
            assert_eq!(present, kind == "headerPresent", "header {name}");
        }
        "noError" => {
            if let Some(error) = error {
                panic!("expected no error, got {error}");
            }
        }
        "errorRaised" | "statusCode" => check_error_raised(assertion, error),
        "errorCode" => assert_eq!(
            error.expect("expected an error").code().as_str(),
            assertion["expected"].as_str().expect("code"),
            "error code"
        ),
        "errorField" => {
            let error = error.expect("expected an error");
            let path = assertion["path"].as_str().expect("error field");
            let actual = match path {
                "hint" => error.hint().map_or(Value::Null, Value::from),
                "code" => Value::from(error.code().as_str()),
                "message" => Value::from(error.message()),
                "httpStatus" => error.http_status().map_or(Value::Null, Value::from),
                "retryable" => Value::from(error.is_retryable()),
                other => panic!("unsupported error field {other:?}"),
            };
            assert_eq!(actual, assertion["expected"], "error field {path}");
        }
        "errorMessage" => {
            let expected = assertion["expected"].as_str().expect("message");
            let message = error.map(ToString::to_string).expect("expected an error");
            assert!(
                message.contains(expected),
                "error {message:?} should mention {expected:?}"
            );
        }
        "requestBodyRaw" => {
            let encoding = assertion["encoding"].as_str().unwrap_or("utf8");
            assert_eq!(encoding, "utf8", "unsupported requestBodyRaw encoding");
            let actual = &request_at(requests, assertion).body;
            let expected = assertion["expected"].as_str().expect("raw body");
            assert!(
                raw_body_matches(actual, expected),
                "raw request body {:?} ({} bytes) is not {expected:?} ({} bytes)",
                String::from_utf8_lossy(actual),
                actual.len(),
                expected.len()
            );
        }
        "requestHeaderValue" => {
            let name = assertion["path"].as_str().expect("header name");
            let actual = request_at(requests, assertion)
                .headers
                .get(name)
                .unwrap_or_else(|| panic!("header {name} absent"));
            assert_eq!(
                actual.to_str().expect("header text"),
                assertion["expected"].as_str().expect("header value"),
                "header {name}"
            );
        }
        other => panic!("unsupported assertion type {other:?}"),
    }
}

/// Whether a captured body is exactly `expected`'s UTF-8 bytes: compared as bytes, so a
/// body that is not UTF-8 can't match through a lossy decode.
pub fn raw_body_matches(actual: &[u8], expected: &str) -> bool {
    actual == expected.as_bytes()
}

fn request_at<'a>(requests: &'a [Request], assertion: &Value) -> &'a Request {
    let index = assertion["index"].as_i64().unwrap_or(0);
    let position = if index < 0 {
        requests
            .len()
            .checked_sub(usize::try_from(-index).expect("index fits"))
            .expect("negative index within range")
    } else {
        usize::try_from(index).expect("index fits")
    };
    requests
        .get(position)
        .unwrap_or_else(|| panic!("no request at index {index} of {}", requests.len()))
}

fn body_of(request: &Request) -> Value {
    serde_json::from_slice(&request.body).expect("request body is JSON")
}

fn member<'a>(body: &'a Value, path: &str) -> Option<&'a Value> {
    path.split('.').try_fold(body, |value, key| value.get(key))
}
