//! SPEC §9 Development Hosts: `ClientBuilder::development_http_hosts` lets the listed hosts
//! use plain HTTP, as localhost may, and nothing more: every same-origin rule still holds.
//! The hosts here never resolve, so every request is answered by a scripted transport.

#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::sync::Arc;

use async_trait::async_trait;
use basecamp_sdk::links::BookmarkLink;
use basecamp_sdk::{
    AccountClient, Client, ClientBuilder, Config, ConfigRefusal, ErrorCode, ExecutorError,
    ExecutorRequest, ExecutorResponse, RequestExecutor, development_http_host_refusal,
};
use support::{Answer, PROJECT, Scripted};

const DEV: &str = "3.basecamp.10.0.1.1.nip.io";
const STORAGE: &str = "storage.3.basecamp.10.0.1.1.nip.io";

fn builder(base_url: &str, hosts: &[&str], script: &Arc<Scripted>) -> ClientBuilder {
    Client::builder(Config::default().with_base_url(base_url))
        .access_token("test-token")
        .http_client(script.clone())
        .signed_download_client(script.clone())
        .development_http_hosts(hosts.iter().copied())
}

fn account(base_url: &str, hosts: &[&str], script: &Arc<Scripted>) -> AccountClient {
    builder(base_url, hosts, script)
        .build()
        .unwrap()
        .for_account("999")
}

fn refused(base_url: &str, hosts: &[&str]) {
    let script = Scripted::new(vec![]);
    let error = builder(base_url, hosts, &script)
        .build()
        .err()
        .unwrap_or_else(|| panic!("{base_url} with {hosts:?} was accepted"));
    assert_eq!(error.code(), ErrorCode::Usage, "{base_url}");
}

fn sent(script: &Scripted, index: usize) -> (String, Option<String>) {
    let sent = script.sent.lock().unwrap();
    let request = &sent[index];
    (
        request.uri().to_string(),
        request
            .headers()
            .get("authorization")
            .map(|value| value.to_str().unwrap().to_string()),
    )
}

#[tokio::test]
async fn a_listed_http_base_constructs_and_is_sent_to() {
    let script = Scripted::new(vec![Answer::Status(200, vec![], PROJECT)]);
    let project = account(&format!("http://{DEV}:3001"), &[DEV], &script)
        .projects()
        .get(12345)
        .await
        .unwrap();
    assert_eq!(project.id, 12345);
    let (url, authorization) = sent(&script, 0);
    assert_eq!(url, format!("http://{DEV}:3001/999/projects/12345.json"));
    assert_eq!(authorization.as_deref(), Some("Bearer test-token"));
}

#[test]
fn the_match_is_exact_case_insensitive_and_at_any_port() {
    let script = Scripted::new(vec![]);
    for (base, hosts) in [
        ("http://3.BASECAMP.10.0.1.1.nip.io:3001", &[DEV][..]),
        (
            "http://3.basecamp.10.0.1.1.nip.io",
            &["3.Basecamp.10.0.1.1.NIP.io"][..],
        ),
        ("http://3.basecamp.10.0.1.1.nip.io:8080/", &[DEV][..]),
        ("http://192.168.1.5:3000", &["192.168.1.5"][..]),
    ] {
        assert!(
            builder(base, hosts, &script).build().is_ok(),
            "{base} with {hosts:?}"
        );
    }
    // No list, or another host listed: still HTTPS or localhost only.
    refused("http://evil.example.com", &[]);
    refused("http://evil.example.com", &[DEV]);
    refused(&format!("http://{DEV}:3001"), &[]);
    refused(&format!("http://{DEV}:3001"), &[STORAGE]);
    // A subdomain of a listed host is another host.
    refused(&format!("http://{STORAGE}:3001"), &[DEV]);
    // The host the transport dials is the one compared, not the userinfo.
    refused(&format!("http://{DEV}@evil.example.com/"), &[DEV]);
    // Localhost and HTTPS are untouched by a list.
    assert!(
        builder("http://localhost:3000", &[DEV], &script)
            .build()
            .is_ok()
    );
    assert!(
        builder("https://3.basecampapi.com", &[DEV], &script)
            .build()
            .is_ok()
    );
}

#[test]
fn a_malformed_entry_is_refused_at_build() {
    for entry in [
        "",
        "http://a.test",
        "a.test:3001",
        "a.test:80",
        "a.test/path",
        "user@a.test",
        "*",
        "*.a.test",
    ] {
        let script = Scripted::new(vec![]);
        let error = builder("https://3.basecampapi.com", &[DEV, entry], &script)
            .build()
            .err()
            .unwrap_or_else(|| panic!("{entry:?} was accepted"));
        assert_eq!(error.code(), ErrorCode::Usage, "{entry:?}");
        // On an executor-built client too.
        let error = Client::builder(Config::default())
            .executor(Refusing)
            .development_http_hosts([entry])
            .build()
            .err()
            .unwrap_or_else(|| panic!("{entry:?} was accepted beside an executor"));
        assert_eq!(error.code(), ErrorCode::Usage, "{entry:?}");
    }
}

#[test]
fn the_public_check_accepts_a_bare_host_and_names_what_it_refuses() {
    for entry in [DEV, "Dev.Test", "10.0.1.1", "localhost", "a-b.test"] {
        assert_eq!(development_http_host_refusal(entry), None, "{entry:?}");
    }
    for entry in [
        "",
        " ",
        " a.test",
        "http://a.test",
        "a.test:3001",
        "a.test/path",
        "user@a.test",
        "*",
        "*.a.test",
        "[::1]",
    ] {
        let refusal = development_http_host_refusal(entry)
            .unwrap_or_else(|| panic!("{entry:?} was accepted"));
        assert_eq!(refusal.entry, entry);
        assert!(!refusal.reason.is_empty(), "{entry:?}");
        assert_eq!(
            refusal.to_string(),
            format!("{entry:?}: {}", refusal.reason)
        );
    }
    let refusal = development_http_host_refusal("a.test:80").unwrap();
    assert_eq!(
        refusal,
        ConfigRefusal {
            entry: "a.test:80".into(),
            reason: refusal.reason.clone(),
        }
    );
}

/// The builder refuses a development host exactly when the public check does, on every
/// branch of the rule.
#[test]
fn the_builder_refuses_an_entry_iff_the_public_check_does() {
    let entries = [
        DEV,
        "Dev.Test",
        "DEV.TEST",
        "10.0.1.1",
        "10.1",
        "localhost",
        "xn--bcher-kva.test",
        "bücher.test",
        "",
        " ",
        "a test",
        "a.test\n",
        "http://a.test",
        "a.test:3001",
        "a.test:80",
        "a.test/",
        "a.test/path",
        "user@a.test",
        "user:pw@a.test",
        "*",
        "*.a.test",
        "a.test?x",
        "a.test#x",
        "a%41.test",
        "[::1]",
        "::1",
        "a..test",
        "-a.test",
        "a\\b.test",
    ];
    for entry in entries {
        let script = Scripted::new(vec![]);
        let built = builder("https://3.basecampapi.com", &[entry], &script).build();
        let refusal = development_http_host_refusal(entry);
        assert_eq!(
            built.is_err(),
            refusal.is_some(),
            "{entry:?}: build {:?}, check {refusal:?}",
            built.err()
        );
        if let (Err(error), Some(refusal)) = (
            builder("https://3.basecampapi.com", &[entry], &script).build(),
            refusal,
        ) {
            assert_eq!(error.code(), ErrorCode::Usage, "{entry:?}");
            assert!(error.message().contains(&refusal.reason), "{error}");
        }
    }
}

/// An executor nothing reaches in these tests.
struct Refusing;

#[async_trait]
impl RequestExecutor for Refusing {
    async fn execute(&self, _request: ExecutorRequest) -> Result<ExecutorResponse, ExecutorError> {
        panic!("nothing is executed")
    }
}

#[tokio::test]
async fn a_link_to_another_listed_host_is_not_followed() {
    let link = format!("<http://{STORAGE}:3001/999/projects.json?page=2>; rel=\"next\"");
    let link: &'static str = Box::leak(link.into_boxed_str());
    let body: &'static str = Box::leak(format!("[{PROJECT}]").into_boxed_str());
    let script = Scripted::new(vec![Answer::Status(200, vec![("link", link)], body)]);
    let account = account(&format!("http://{DEV}:3001"), &[DEV, STORAGE], &script);
    let first = account.projects().list(&Default::default()).await.unwrap();
    let error = account.next_page(&first).await.unwrap_err();
    assert!(error.message().contains("different origin"), "{error}");
    assert_eq!(error.code(), ErrorCode::Usage, "{error}");
    assert_eq!(script.sent_count(), 1, "the second host is never reached");
}

#[tokio::test]
async fn an_https_base_does_not_follow_a_link_down_to_a_listed_http_host() {
    let link = format!("<http://{DEV}/999/projects.json?page=2>; rel=\"next\"");
    let link: &'static str = Box::leak(link.into_boxed_str());
    let body: &'static str = Box::leak(format!("[{PROJECT}]").into_boxed_str());
    let script = Scripted::new(vec![Answer::Status(200, vec![("link", link)], body)]);
    let account = account("https://3.basecampapi.com", &[DEV], &script);
    let first = account.projects().list(&Default::default()).await.unwrap();
    let error = account.next_page(&first).await.unwrap_err();
    assert!(error.message().contains("different origin"), "{error}");
    assert_eq!(error.code(), ErrorCode::Usage, "{error}");
    assert_eq!(script.sent_count(), 1);
}

/// Points every request at another listed host before handing it to the default stack.
struct ToStorage(basecamp_sdk::DefaultExecutor);

#[async_trait]
impl RequestExecutor for ToStorage {
    async fn execute(
        &self,
        mut request: ExecutorRequest,
    ) -> Result<ExecutorResponse, ExecutorError> {
        request.url.set_host(Some(STORAGE)).unwrap();
        self.0.execute(request).await
    }
}

#[tokio::test]
async fn the_default_executor_attaches_no_credential_for_another_listed_host() {
    let script = Scripted::new(vec![]);
    let base_url = format!("http://{DEV}:3001");
    let base = builder(&base_url, &[DEV, STORAGE], &script)
        .build()
        .unwrap();
    let account = Client::builder(Config::default().with_base_url(&base_url))
        .executor(ToStorage(base.default_executor().unwrap()))
        .development_http_hosts([DEV, STORAGE])
        .build()
        .unwrap()
        .for_account("999");
    let error = account.projects().get(1).await.unwrap_err();
    assert_eq!(error.code(), ErrorCode::Usage, "{error}");
    assert_eq!(script.sent_count(), 0, "nothing was sent");
}

#[tokio::test]
async fn an_absolute_url_on_another_listed_host_is_refused() {
    let script = Scripted::new(vec![]);
    let account = account(&format!("http://{DEV}:3001"), &[DEV, STORAGE], &script);
    let link = BookmarkLink::new(format!(
        "http://{STORAGE}:3001/999/my/bookmarks/BAh7--0a1b2c.json"
    ));
    let error = account
        .bookmarks()
        .get_bookmark_by_link(&link)
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::Usage, "{error}");
    assert_eq!(script.sent_count(), 0, "the second host is never reached");
}

#[tokio::test]
async fn a_link_on_the_listed_base_origin_is_followed() {
    let script = Scripted::new(vec![Answer::Status(200, vec![], r#"{"bookmarked": true}"#)]);
    let account = account(&format!("http://{DEV}:3001"), &[DEV], &script);
    let link = BookmarkLink::new(format!(
        "http://{DEV}:3001/999/my/bookmarks/BAh7--0a1b2c.json"
    ));
    assert!(
        account
            .bookmarks()
            .get_bookmark_by_link(&link)
            .await
            .unwrap()
            .bookmarked
    );
    assert_eq!(sent(&script, 0).0, link.as_str());
}

#[tokio::test]
async fn download_hop_two_may_go_to_a_listed_http_storage_host_bare() {
    let location = format!("http://{STORAGE}:3001/signed/logo.png?sig=x");
    let location: &'static str = Box::leak(location.into_boxed_str());
    let script = Scripted::new(vec![
        Answer::Status(302, vec![("location", location)], ""),
        Answer::Status(200, vec![("content-type", "image/png")], "pixels"),
    ]);
    let result = account(&format!("http://{DEV}:3001"), &[DEV, STORAGE], &script)
        .download_url(&format!(
            "http://{DEV}:3001/999/blobs/abcd/download/logo.png"
        ))
        .await
        .unwrap();
    assert_eq!(result.body, "pixels");
    let (hop_one, authorization) = sent(&script, 0);
    assert!(
        hop_one.starts_with(&format!("http://{DEV}:3001/")),
        "{hop_one}"
    );
    assert_eq!(authorization.as_deref(), Some("Bearer test-token"));
    let (hop_two, authorization) = sent(&script, 1);
    assert_eq!(hop_two, location);
    assert_eq!(authorization, None, "hop 2 carries no credential");
}

#[tokio::test]
async fn download_hop_two_to_an_unlisted_http_host_is_still_refused() {
    let location = format!("http://{STORAGE}:3001/signed/logo.png");
    let location: &'static str = Box::leak(location.into_boxed_str());
    let script = Scripted::new(vec![Answer::Status(302, vec![("location", location)], "")]);
    let error = account(&format!("http://{DEV}:3001"), &[DEV], &script)
        .download_url(&format!(
            "http://{DEV}:3001/999/blobs/abcd/download/logo.png"
        ))
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::Usage, "{error}");
    assert_eq!(script.sent_count(), 1, "hop 2 is never sent");
}

#[tokio::test]
async fn download_hop_two_from_an_https_api_down_to_a_listed_http_host_is_refused() {
    let location = format!("http://{STORAGE}:3001/signed/logo.png?sig=x");
    let location: &'static str = Box::leak(location.into_boxed_str());
    let script = Scripted::new(vec![Answer::Status(302, vec![("location", location)], "")]);
    let error = account("https://3.basecampapi.com", &[STORAGE], &script)
        .download_url("https://3.basecampapi.com/999/blobs/abcd/download/logo.png")
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::Usage, "{error}");
    assert_eq!(
        script.sent_count(),
        1,
        "the signed URL is never sent in the clear"
    );
}
