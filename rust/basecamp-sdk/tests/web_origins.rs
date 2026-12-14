//! `ClientBuilder::web_origins` (SPEC §24 step 2, §25 `acceptedOrigins`): a link on a listed
//! origin is taken, and sent to the base URL's origin; the listed origin never hears of it.

#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::sync::Arc;

use basecamp_sdk::links::SubscriptionLink;
use basecamp_sdk::{
    Client, ClientBuilder, Config, ErrorCode, ResolvedUrl, development_http_host_refusal,
    web_origin_refusal,
};
use support::{Answer, Scripted};

const ORIGIN: &str = "https://staging-3.example.test";
const PATH: &str = "/999/buckets/5/recordings/42/subscription";

fn builder(script: &Arc<Scripted>, web_origins: &[&str]) -> ClientBuilder {
    Client::builder(Config::default().with_base_url(ORIGIN))
        .access_token("test-token")
        .http_client(script.clone())
        .development_http_hosts(["dev.example.test"])
        .web_origins(web_origins.iter().copied())
}

#[tokio::test]
async fn a_link_on_a_listed_origin_goes_to_the_base_urls_origin_with_the_credential() {
    for origin in [
        "https://app.example.test",
        "https://APP.example.test/",
        "https://app.example.test:443",
        "https://web.example.test:8443",
        "http://3.basecamp.localhost:3001",
        "http://dev.example.test:3001",
    ] {
        let script = Scripted::new(vec![Answer::Status(204, vec![], "")]);
        let account = builder(&script, &[origin])
            .build()
            .unwrap()
            .for_account("999");
        let link = SubscriptionLink::new(format!("{}{PATH}", origin.trim_end_matches('/')));
        account
            .subscriptions()
            .unsubscribe_by_link(&link)
            .await
            .expect(origin);
        let sent = script.sent.lock().unwrap();
        let sent: Vec<_> = sent
            .iter()
            .map(|r| (r.uri().to_string(), r.headers()["authorization"].clone()))
            .collect();
        assert_eq!(
            sent,
            vec![(
                format!("{ORIGIN}{PATH}"),
                "Bearer test-token".parse().unwrap()
            )],
            "{origin}"
        );
    }
}

#[tokio::test]
async fn the_match_is_exact_and_a_refusal_sends_nothing() {
    let script = Scripted::new(vec![]);
    let account = builder(&script, &["https://app.example.test"])
        .build()
        .unwrap()
        .for_account("999");
    let origins = [
        "https://x.app.example.test",
        "https://example.test",
        "https://app.example.test.evil.test",
        "https://app.example.test.",
        "https://app.example.test:8443",
        "http://app.example.test",
        "https://u@app.example.test",
        "https://app.basecamp.com",
    ]
    .map(|origin| format!("{origin}{PATH}"));
    let paths = [
        "/1234/buckets/5/recordings/42/subscription",
        "/999/my/bookmarks/x",
        "/999/buckets/5/recordings/42/subscription?x=1",
    ]
    .map(|path| format!("https://app.example.test{path}"));
    for link in origins.iter().chain(&paths) {
        let error = account
            .subscriptions()
            .unsubscribe_by_link(&SubscriptionLink::new(link.clone()))
            .await
            .expect_err(link);
        assert_eq!(error.code(), ErrorCode::Usage, "{link}");
    }
    let bare = builder(&script, &[]).build().unwrap().for_account("999");
    let unlisted = SubscriptionLink::new(format!("https://app.example.test{PATH}"));
    let error = bare
        .subscriptions()
        .unsubscribe_by_link(&unlisted)
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::Usage);
    assert!(script.sent.lock().unwrap().is_empty());
}

/// A base URL's family is read off the string as written (SPEC §25), for links as for
/// `resolve_url`: a host the URL parser repairs into production's is not production's.
#[tokio::test]
async fn a_base_urls_family_is_read_as_written() {
    let script = Scripted::new(vec![]);
    let account = Client::builder(Config::default().with_base_url("https://%33.basecampapi.com"))
        .access_token("test-token")
        .http_client(script.clone())
        .build()
        .unwrap()
        .for_account("999");
    let link = SubscriptionLink::new(format!("https://app.basecamp.com{PATH}"));
    let error = account.subscriptions().unsubscribe_by_link(&link).await;
    assert_eq!(error.unwrap_err().code(), ErrorCode::Usage);
    assert!(script.sent.lock().unwrap().is_empty());
}

#[test]
fn a_malformed_entry_is_refused_at_construction() {
    for entry in [
        "",
        "app.example.test",
        "https://",
        "https://*.example.test",
        "https://app.example.test/999",
        "https://app.example.test//",
        "https://app.example.test?x",
        "https://app.example.test#x",
        "https://u:p@app.example.test",
        "https://app.example.test:0",
        "https://app.example.test:",
        "ftp://app.example.test",
        " https://app.example.test",
        "http://app.example.test",
    ] {
        let script = Scripted::new(vec![]);
        let error = builder(&script, &["https://fine.example.test", entry])
            .build()
            .err()
            .unwrap_or_else(|| panic!("{entry:?} was accepted"));
        assert_eq!(error.code(), ErrorCode::Usage, "{entry:?}");
    }
}

#[test]
fn the_public_check_accepts_an_origin_and_names_what_it_refuses() {
    let none: [&str; 0] = [];
    for origin in [
        "https://app.example.test",
        "https://APP.example.test/",
        "https://web.example.test:8443",
        "http://localhost:3000",
        "http://3.basecamp.localhost:3001",
    ] {
        assert_eq!(web_origin_refusal(origin, &none), None, "{origin:?}");
    }
    assert_eq!(
        web_origin_refusal("http://dev.example.test:3001", &["DEV.example.test"]),
        None
    );
    for origin in [
        "",
        "app.example.test",
        "https://app.example.test/999",
        "https://u@app.example.test",
        "https://*.example.test",
        " https://app.example.test",
        "http://app.example.test",
        "http://dev.example.test",
    ] {
        let refusal =
            web_origin_refusal(origin, &none).unwrap_or_else(|| panic!("{origin:?} was accepted"));
        assert_eq!(refusal.entry, origin);
        assert!(!refusal.reason.is_empty(), "{origin:?}");
        assert_eq!(
            refusal.to_string(),
            format!("{origin:?}: {}", refusal.reason)
        );
    }
}

#[test]
fn the_public_check_ignores_a_development_host_the_builder_would_refuse() {
    // Listed with a port, the host is not a development host, so plain http is refused;
    // listed bare beside it, it is.
    assert!(
        web_origin_refusal("http://dev.example.test:3001", &["dev.example.test:3001"]).is_some()
    );
    assert!(
        web_origin_refusal(
            "http://dev.example.test:3001",
            &["dev.example.test:3001", "Dev.Example.Test"]
        )
        .is_none()
    );
    assert!(web_origin_refusal("http://dev.example.test", &["http://dev.example.test"]).is_some());
}

/// The builder refuses a web origin exactly when the public check does, given the development
/// hosts the public check would keep: every branch of the rule, with each list.
#[test]
fn the_builder_refuses_an_origin_iff_the_public_check_does() {
    let origins = [
        "https://app.example.test",
        "https://APP.EXAMPLE.TEST",
        "HTTPS://app.example.test/",
        "https://app.example.test:443",
        "https://app.example.test:8443",
        "https://10.0.1.1",
        "https://bücher.example.test",
        "http://localhost",
        "http://localhost:3000",
        "http://3.basecamp.localhost:3001",
        "http://127.0.0.1:3000",
        "http://[::1]:3000",
        "http://app.example.test",
        "http://dev.example.test",
        "http://DEV.example.test:3001",
        "http://x.dev.example.test",
        "",
        " ",
        "app.example.test",
        "https://",
        "https://*.example.test",
        "https://app.example.test/999",
        "https://app.example.test//",
        "https://app.example.test?x",
        "https://app.example.test#x",
        "https://u:p@app.example.test",
        "https://u@app.example.test",
        "https://app.example.test:0",
        "https://app.example.test:",
        "ftp://app.example.test",
        " https://app.example.test",
        "https://app.example.test ",
        "https://app\\example.test",
    ];
    let lists: [&[&str]; 4] = [
        &[],
        &["dev.example.test"],
        &["DEV.Example.Test", "other.test"],
        &["dev.example.test:3001", "*.example.test", ""],
    ];
    for hosts in lists {
        let valid: Vec<&str> = hosts
            .iter()
            .copied()
            .filter(|host| development_http_host_refusal(host).is_none())
            .collect();
        for origin in origins {
            let script = Scripted::new(vec![]);
            let built = Client::builder(Config::default())
                .access_token("test-token")
                .http_client(script.clone())
                .development_http_hosts(valid.iter().copied())
                .web_origins([origin])
                .build();
            let refusal = web_origin_refusal(origin, hosts);
            assert_eq!(
                built.is_err(),
                refusal.is_some(),
                "{origin:?} with {hosts:?}: check {refusal:?}"
            );
            if let Err(error) = built {
                assert_eq!(error.code(), ErrorCode::Usage, "{origin:?}");
            }
        }
    }
}

#[test]
fn it_is_resolve_urls_default_which_a_calls_origins_add_to() {
    let script = Scripted::new(vec![]);
    let account = builder(&script, &["https://app.example.test"])
        .build()
        .unwrap()
        .for_account("1234567");
    let app = "https://app.example.test/1234567/buckets/1/todos/2";
    let call = "https://call.example.test/1234567/buckets/1/todos/2";
    let extra = ["https://call.example.test"];
    for (url, origins) in [(app, &[][..]), (app, &extra[..]), (call, &extra[..])] {
        let resolved = account.resolve_url(url, origins).unwrap();
        assert!(matches!(resolved, ResolvedUrl::Resource { .. }), "{url}");
    }
    let resolved = account.resolve_url(call, &[]).unwrap();
    assert!(matches!(resolved, ResolvedUrl::Foreign), "{call}");
}
