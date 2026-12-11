//! SPEC §25 URL resolution: every case of `conformance/vectors/url-resolution.json`, run
//! against a client configured as the vectors say.

#![allow(clippy::unwrap_used, clippy::expect_used)]

use basecamp_sdk::{Client, Config, ErrorCode, ResolvedUrl, ResourceKind, ResourceParamValue};
use serde_json::Value;

fn vectors() -> Value {
    let path = std::path::Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../../conformance/vectors/url-resolution.json");
    serde_json::from_str(&std::fs::read_to_string(path).unwrap()).unwrap()
}

fn outcome(resolved: &ResolvedUrl) -> (&'static str, Option<&str>) {
    let (name, account) = match resolved {
        ResolvedUrl::Resource(r) => ("resource", Some(r.account_id())),
        ResolvedUrl::OtherAccount { account_id } => ("other_account", Some(account_id.as_str())),
        ResolvedUrl::Unrecognized { account_id } => ("unrecognized", account_id.as_deref()),
        ResolvedUrl::Foreign => ("foreign", None),
        ResolvedUrl::Invalid => ("invalid", None),
    };
    assert_eq!(
        resolved.account_id(),
        account,
        "account_id() disagrees with the variant"
    );
    (name, account)
}

#[test]
fn every_conformance_vector_resolves_as_written() {
    let v = vectors();
    let config = &v["config"];
    let account =
        Client::builder(Config::default().with_base_url(config["base_url"].as_str().unwrap()))
            .access_token("test")
            .build()
            .unwrap()
            .for_account(config["account_id"].as_str().unwrap());

    let cases = v["cases"].as_array().unwrap();
    assert_eq!(
        cases.len(),
        460,
        "the vector count moved: update this assertion with it"
    );
    let mut failures = Vec::new();
    for case in cases {
        let name = case["name"].as_str().unwrap();
        let url = case["url"].as_str().unwrap();
        let origins: Vec<&str> = case["origins"]
            .as_array()
            .map(|a| a.iter().map(|o| o.as_str().unwrap()).collect())
            .unwrap_or_default();
        let expect = &case["expect"];
        let got = account.resolve_url(url, &origins);
        if let Some(code) = expect["error"].as_str() {
            match got {
                Err(error) if error.code() == ErrorCode::Usage && code == "usage" => {}
                other => failures.push(format!("{name}: want a {code} error, got {other:?}")),
            }
            continue;
        }
        let got = match got {
            Ok(got) => got,
            Err(error) => {
                failures.push(format!("{name}: unexpected error {error}"));
                continue;
            }
        };
        let (got_outcome, got_account) = outcome(&got);
        if got_outcome != expect["outcome"].as_str().unwrap()
            || got_account != expect["account_id"].as_str()
        {
            failures.push(format!("{name}: got {got:?}, want {expect}"));
            continue;
        }
        if let ResolvedUrl::Resource(r) = &got {
            let params: Vec<Value> = r
                .params()
                .iter()
                .map(|p| {
                    let value = match p.value() {
                        ResourceParamValue::Id(id) => Value::from(*id),
                        ResourceParamValue::Date(date) => Value::from(date.as_str()),
                    };
                    serde_json::json!({ "name": p.name(), "value": value })
                })
                .collect();
            let want_params = expect["params"].as_array().cloned().unwrap_or_default();
            if r.kind().as_str() != expect["kind"].as_str().unwrap()
                || r.operation() != expect["operation"].as_str().unwrap()
                || r.bucket_id() != expect["bucket_id"].as_i64()
                || r.anchor() != expect["anchor"].as_i64()
                || r.has_unapplied_query()
                    != expect["has_unapplied_query"].as_bool().unwrap_or(false)
                || params != want_params
            {
                failures.push(format!("{name}: got {r:?}, want {expect}"));
            }
        }
    }
    assert!(
        failures.is_empty(),
        "{} of {} cases failed:\n{}",
        failures.len(),
        cases.len(),
        failures.join("\n")
    );
}

/// SPEC §25 "Which configuration it reads", one base URL per case. A client that refuses the
/// base URL passes a case expecting `foreign` or marked `client_may_refuse`.
#[test]
fn every_base_url_vector() {
    let path = std::path::Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../../conformance/vectors/url-resolution-base-urls.json");
    let v: Value = serde_json::from_str(&std::fs::read_to_string(path).unwrap()).unwrap();
    let cases = v["cases"].as_array().unwrap();
    assert!(!cases.is_empty(), "no cases");
    let mut failures = Vec::new();
    for case in cases {
        let want = case["expect"]["outcome"].as_str().unwrap();
        let got = match Client::builder(
            Config::default().with_base_url(case["base_url"].as_str().unwrap()),
        )
        .access_token("test")
        .build()
        {
            Ok(client) => {
                outcome(
                    &client
                        .for_account("1234567")
                        .resolve_url(case["url"].as_str().unwrap(), &[])
                        .unwrap(),
                )
                .0
            }
            Err(_) if case["client_may_refuse"].as_bool() == Some(true) => want,
            Err(_) => "foreign",
        };
        if got != want {
            failures.push(format!("{}: {got}, want {want}", case["name"]));
        }
    }
    assert!(failures.is_empty(), "{}", failures.join("\n"));
}

#[test]
fn a_development_host_may_be_a_plain_http_origin() {
    let account = Client::builder(Config::default().with_base_url("http://bc3.example.test:3001"))
        .access_token("test")
        .development_http_hosts(["bc3.example.test"])
        .build()
        .unwrap()
        .for_account("1234567");
    let got = account
        .resolve_url(
            "http://bc3.example.test:3000/1234567/buckets/2000001/todos/2000002",
            &["http://bc3.example.test:3000"],
        )
        .unwrap();
    let ResolvedUrl::Resource(r) = got else {
        panic!("{got:?}")
    };
    assert_eq!(r.kind(), ResourceKind::Todo);
    assert_eq!(r.operation(), "GetTodo");
    assert_eq!(r.bucket_id(), Some(2_000_001));
    assert_eq!(r.id("todoId"), Some(2_000_002));
    assert_eq!(r.date("todoId"), None);

    // The base URL's own origin needs no listing.
    let own = account
        .resolve_url("http://bc3.example.test:3001/1234567/todos/2000002", &[])
        .unwrap();
    assert!(
        matches!(own, ResolvedUrl::Resource(ref r) if r.kind() == ResourceKind::Todo),
        "{own:?}"
    );

    let error = account
        .resolve_url("x", &["http://other.example.test"])
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::Usage, "{error}");
}

#[test]
fn origins_are_read_as_written() {
    let account = Client::builder(Config::default().with_base_url("https://127.1"))
        .access_token("test")
        .build()
        .unwrap()
        .for_account("1234567");
    // The base URL as written, not as a parser folds it (`127.0.0.1`).
    let got = account
        .resolve_url("https://127.1/1234567/todos/1", &[])
        .unwrap();
    assert!(matches!(got, ResolvedUrl::Resource(_)), "{got:?}");
    // ...and only as written: the folded spelling is another origin.
    let folded = account
        .resolve_url("https://127.0.0.1/1234567/todos/1", &[])
        .unwrap();
    assert_eq!(folded, ResolvedUrl::Foreign);
    // `127.1` is not localhost-class as written, so plain http is refused for it.
    let error = account.resolve_url("x", &["http://127.1"]).unwrap_err();
    assert_eq!(error.code(), ErrorCode::Usage, "{error}");
    // A malformed origin is a usage error, never a panic, before the URL is read.
    for origin in [
        "http://\u{e9}",
        "h\u{e9}llo://x",
        "https://a.b/path",
        "https://u@a.b",
    ] {
        let error = account.resolve_url("x", &[origin]).unwrap_err();
        assert_eq!(error.code(), ErrorCode::Usage, "{origin}: {error}");
    }
    assert!(
        account
            .resolve_url("x", &["http://localhost:3000", "http://app.localhost"])
            .is_ok()
    );
}

#[test]
fn the_base_url_is_read_as_the_client_reads_it() {
    // A port the client reads as 443 keeps the production family.
    let account =
        Client::builder(Config::default().with_base_url("https://3.basecampapi.com:000443"))
            .access_token("test")
            .build()
            .unwrap()
            .for_account("1234567");
    let got = account
        .resolve_url("https://app.basecamp.com/1234567/todos/1", &[])
        .unwrap();
    assert!(matches!(got, ResolvedUrl::Resource(_)), "{got:?}");

    // A base URL the parser reads differently from the resolver's grammar gives no origin,
    // so the family of the host after its `@` is not borrowed.
    let account = Client::builder(
        Config::default().with_base_url("https://staging.example.test\\@3.basecampapi.com"),
    )
    .access_token("test")
    .build();
    if let Ok(client) = account {
        let got = client
            .for_account("1234567")
            .resolve_url("https://app.basecamp.com/1234567/todos/1", &[])
            .unwrap();
        assert_eq!(got, ResolvedUrl::Foreign);
    }

    // A development host listed as `10.1` is honored for a plain-http origin spelled so.
    let account = Client::builder(Config::default())
        .access_token("test")
        .development_http_hosts(["10.1"])
        .build()
        .unwrap()
        .for_account("1234567");
    let got = account
        .resolve_url("http://10.1:3000/1234567/todos/1", &["http://10.1:3000"])
        .unwrap();
    assert!(matches!(got, ResolvedUrl::Resource(_)), "{got:?}");
}

#[test]
fn an_occurrence_carries_its_date_as_the_read_takes_it() {
    let account = Client::builder(Config::default())
        .access_token("test")
        .build()
        .unwrap()
        .for_account("1234567");
    let got = account
        .resolve_url(
            "https://3.basecamp.com/1234567/buckets/1/schedule_entries/2/occurrences/20240229",
            &[],
        )
        .unwrap();
    let ResolvedUrl::Resource(r) = got else {
        panic!("{got:?}")
    };
    assert_eq!(r.kind(), ResourceKind::ScheduleEntryOccurrence);
    assert_eq!(r.id("entryId"), Some(2));
    assert_eq!(r.date("date"), Some("2024-02-29"));
    assert_eq!(r.id("date"), None);
}
