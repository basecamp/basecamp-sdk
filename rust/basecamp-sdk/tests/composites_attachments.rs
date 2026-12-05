//! SPEC §18 `attachments.upload`, from `conformance/tests/attachments_upload.json` and
//! the native cases the fixture cannot state: the source kinds, progress, and the
//! usage refusals that precede any request.

#![allow(clippy::unwrap_used, clippy::expect_used)]
#![cfg(feature = "reqwest")]

mod composites_support;
mod support;

use std::sync::{Arc, Mutex};

use async_trait::async_trait;
use basecamp_sdk::http::{HeaderMap, StatusCode};
use basecamp_sdk::services::attachments::{
    STORAGE_LIMIT_HINT, UPLOAD_GONE_HINT, UPLOAD_REFUSED_HINT, UploadOptions, UploadSource,
    UploadedAttachment,
};
use basecamp_sdk::{
    Client, Config, ErrorCode, ExecutorError, ExecutorRequest, ExecutorResponse, RequestExecutor,
};
use bytes::Bytes;
use composites_support::{raw_body_matches, run, run_recording};
use serde_json::{Value, json};
use support::account;
use wiremock::matchers::{method, path};
use wiremock::{Mock, MockServer, ResponseTemplate};

const FIXTURE: &str = "attachments_upload";
const SGID: &str = "BAh7CEkiCGdpZAY6BkVUSSIrZ2lkOi8vYmMzL0F0dGFjaG1lbnQvMTA0NjYyODUxMw--f4fec6f98ff48e45ceb144416a3a68234452a864";

fn hello() -> (UploadSource, UploadOptions) {
    (
        UploadSource::bytes(Bytes::from_static(b"hello upload")),
        UploadOptions::new()
            .filename("logo.png")
            .content_type("image/png"),
    )
}

fn created(direct_upload_url: &str) -> Value {
    json!({
        "id": 1_046_628_513,
        "attachable_sgid": SGID,
        "filename": "logo.png",
        "content_type": "image/png",
        "byte_size": 12,
        "previewable": true,
        "preview_status_url": format!("https://3.basecampapi.com/999/attachments/{SGID}.json"),
        "direct_upload": {"url": direct_upload_url, "headers": {"Content-type": "image/png"}}
    })
}

/// A server that answers the create with `create` and the PUT to the sgid route with 204.
async fn upload_server(create: Value) -> MockServer {
    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path("/999/attachments/direct_uploads.json"))
        .respond_with(ResponseTemplate::new(200).set_body_json(create))
        .expect(1)
        .mount(&server)
        .await;
    Mock::given(method("PUT"))
        .and(path(format!("/999/attachments/direct_uploads/{SGID}")))
        .respond_with(ResponseTemplate::new(204))
        .expect(1)
        .mount(&server)
        .await;
    server
}

#[tokio::test]
async fn upload_creates_then_puts_the_bytes_to_the_sgid_route() {
    let (result, requests) = run_recording(
        FIXTURE,
        "AttachmentsUpload sends the bytes to the configured origin, never to direct_upload.url",
        |account| async move {
            let (source, options) = hello();
            account.attachments().upload(source, options).await
        },
    )
    .await;
    let uploaded = result.expect("uploaded");
    assert_eq!(uploaded.attachable_sgid, SGID);
    assert_eq!(uploaded.filename, "logo.png");
    assert_eq!(uploaded.content_type, "image/png");
    assert_eq!(uploaded.byte_size, 12);
    assert_eq!(uploaded.previewable, Some(true));
    assert_eq!(
        uploaded.preview_status_url.as_deref(),
        Some(format!("https://3.basecampapi.com/999/attachments/{SGID}.json").as_str())
    );

    let create: Value = serde_json::from_slice(&requests[0].body).unwrap();
    assert_eq!(
        create,
        json!({"blob": {"filename": "logo.png", "byte_size": 12, "content_type": "image/png"}})
    );
    let put = &requests[1];
    assert_eq!(put.body, b"hello upload");
    assert_eq!(put.headers.get("content-type").unwrap(), "image/png");
    assert!(put.headers.get("authorization").is_some());
}

#[tokio::test]
async fn upload_ignores_a_foreign_direct_upload_url() {
    let server = upload_server(created(&format!(
        "https://uploads.example.net/elsewhere/{SGID}"
    )))
    .await;
    let (source, options) = hello();
    let uploaded = account(&server)
        .attachments()
        .upload(source, options)
        .await
        .unwrap();
    assert_eq!(uploaded.attachable_sgid, SGID);
    let requests = server.received_requests().await.unwrap();
    assert_eq!(requests.len(), 2);
    // Reaching this server at all is the proof: the foreign host is never dialled.
    assert_eq!(
        requests[1].url.path(),
        format!("/999/attachments/direct_uploads/{SGID}")
    );
}

#[tokio::test]
async fn a_full_account_gets_the_storage_hint_and_no_put() {
    let error = run(
        FIXTURE,
        "AttachmentsUpload: a full account answers the create with 507, and no PUT follows",
        |account| async move {
            let (source, options) = hello();
            account.attachments().upload(source, options).await
        },
    )
    .await
    .expect_err("refused");
    assert_eq!(error.code(), ErrorCode::LimitExceeded);
    assert_eq!(error.http_status(), Some(507));
}

#[tokio::test]
async fn a_404_on_the_put_gets_the_deleted_upload_hint() {
    let error = run(
        FIXTURE,
        "AttachmentsUpload: a 404 on the PUT is not_found with the deleted-upload hint",
        |account| async move {
            let (source, options) = hello();
            account.attachments().upload(source, options).await
        },
    )
    .await
    .expect_err("refused");
    assert_eq!(error.code(), ErrorCode::NotFound);
    assert_eq!(error.http_status(), Some(404));
}

#[tokio::test]
async fn a_403_on_the_put_gets_the_already_uploaded_hint() {
    let error = run(
        FIXTURE,
        "AttachmentsUpload: a 403 on the PUT is forbidden with the already-uploaded hint",
        |account| async move {
            let (source, options) = hello();
            account.attachments().upload(source, options).await
        },
    )
    .await
    .expect_err("refused");
    assert_eq!(error.code(), ErrorCode::Forbidden);
    assert_eq!(error.http_status(), Some(403));
}

#[tokio::test]
async fn a_hint_bc3_sent_is_kept() {
    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path("/999/attachments/direct_uploads.json"))
        .respond_with(
            ResponseTemplate::new(507)
                .set_body_json(json!({"error": "Full", "error_description": "Delete old files"})),
        )
        .expect(1)
        .mount(&server)
        .await;
    let (source, options) = hello();
    let error = account(&server)
        .attachments()
        .upload(source, options)
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::LimitExceeded);
    assert_eq!(error.hint(), Some("Delete old files"));
}

#[tokio::test]
async fn a_stream_without_a_length_is_refused_before_any_request() {
    let server = MockServer::start().await;
    let source = UploadSource::stream(None, || {
        futures_util::stream::iter([Ok::<_, std::io::Error>(Bytes::from_static(b"x"))])
    });
    let error = account(&server)
        .attachments()
        .upload(source, UploadOptions::new().filename("x.bin"))
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::Usage);
    assert!(server.received_requests().await.unwrap().is_empty());
}

#[tokio::test]
async fn bytes_without_a_filename_are_refused_before_any_request() {
    let server = MockServer::start().await;
    let error = account(&server)
        .attachments()
        .upload(
            UploadSource::bytes(Bytes::from_static(b"x")),
            UploadOptions::new(),
        )
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::Usage);
    assert!(server.received_requests().await.unwrap().is_empty());
}

#[tokio::test]
async fn a_stream_with_its_length_is_sent_and_reports_progress() {
    let server = upload_server(created("https://3.basecampapi.com/ignored")).await;
    let source = UploadSource::stream(Some(12), || {
        futures_util::stream::iter([
            Ok::<_, std::io::Error>(Bytes::from_static(b"hello ")),
            Ok(Bytes::from_static(b"upload")),
        ])
    });
    let progress = Arc::new(Mutex::new(Vec::new()));
    let seen = progress.clone();
    account(&server)
        .attachments()
        .upload(
            source,
            UploadOptions::new()
                .filename("logo.png")
                .on_progress(move |sent, total| seen.lock().unwrap().push((sent, total))),
        )
        .await
        .unwrap();
    let requests = server.received_requests().await.unwrap();
    let create: Value = serde_json::from_slice(&requests[0].body).unwrap();
    assert_eq!(create["blob"]["byte_size"], 12);
    assert_eq!(create["blob"]["content_type"], "image/png");
    assert_eq!(requests[1].body, b"hello upload");
    let progress = progress.lock().unwrap();
    assert_eq!(progress.last(), Some(&(12, 12)), "{progress:?}");
    assert!(
        progress.iter().all(|(_, total)| *total == 12),
        "{progress:?}"
    );
}

#[tokio::test]
async fn a_file_defaults_its_filename_size_and_content_type() {
    let dir = std::env::temp_dir().join(format!(
        "basecamp-sdk-attachments-{}-{}",
        std::process::id(),
        std::time::SystemTime::now()
            .duration_since(std::time::UNIX_EPOCH)
            .unwrap()
            .as_nanos()
    ));
    std::fs::create_dir_all(&dir).unwrap();
    let file = dir.join("report.pdf");
    std::fs::write(&file, b"%PDF-1.7 tiny").unwrap();

    let server = MockServer::start().await;
    Mock::given(method("POST"))
        .and(path("/999/attachments/direct_uploads.json"))
        .respond_with(ResponseTemplate::new(200).set_body_json(json!({
            "id": 1,
            "attachable_sgid": SGID,
            "direct_upload": {"url": "https://elsewhere.example/x", "headers": {}}
        })))
        .expect(1)
        .mount(&server)
        .await;
    Mock::given(method("PUT"))
        .and(path(format!("/999/attachments/direct_uploads/{SGID}")))
        .respond_with(ResponseTemplate::new(204))
        .expect(1)
        .mount(&server)
        .await;
    let uploaded = account(&server)
        .attachments()
        .upload(UploadSource::file(&file), UploadOptions::new())
        .await
        .unwrap();
    let _ = std::fs::remove_dir_all(&dir);

    let requests = server.received_requests().await.unwrap();
    let create: Value = serde_json::from_slice(&requests[0].body).unwrap();
    assert_eq!(
        create,
        json!({"blob": {"filename": "report.pdf", "byte_size": 13, "content_type": "application/pdf"}})
    );
    assert_eq!(requests[1].body, b"%PDF-1.7 tiny");
    // The create's answer omitted them, so the result keeps what was sent.
    assert_eq!(uploaded.filename, "report.pdf");
    assert_eq!(uploaded.content_type, "application/pdf");
    assert_eq!(uploaded.byte_size, 13);
    assert_eq!(uploaded.previewable, None);
}

#[tokio::test]
async fn an_unknown_extension_falls_back_to_octet_stream() {
    let server = upload_server(created("https://3.basecampapi.com/ignored")).await;
    account(&server)
        .attachments()
        .upload(
            UploadSource::bytes(Bytes::from_static(b"hello upload")),
            UploadOptions::new().filename("blob.unknownext"),
        )
        .await
        .unwrap();
    let requests = server.received_requests().await.unwrap();
    let create: Value = serde_json::from_slice(&requests[0].body).unwrap();
    assert_eq!(create["blob"]["content_type"], "application/octet-stream");
    assert_eq!(
        requests[1].headers.get("content-type").unwrap(),
        "application/octet-stream"
    );
}

#[tokio::test]
async fn the_raw_put_makes_one_request() {
    run(
        FIXTURE,
        "UploadDirectUpload makes exactly one PUT to the sgid route",
        |account| async move {
            account
                .attachments()
                .upload_direct_upload(SGID, "image/png", Bytes::from_static(b"hello upload"))
                .await
        },
    )
    .await
    .expect("uploaded");
}

fn uploaded(sgid: &str) -> UploadedAttachment {
    serde_json::from_value(json!({
        "attachable_sgid": sgid,
        "filename": "a.png",
        "content_type": "image/png",
        "byte_size": 1
    }))
    .unwrap()
}

#[test]
fn rich_text_tag_without_a_caption() {
    assert_eq!(
        uploaded(SGID).rich_text_tag(None),
        format!("<bc-attachment sgid=\"{SGID}\"></bc-attachment>")
    );
}

#[test]
fn rich_text_tag_with_a_caption_escapes_it() {
    assert_eq!(
        uploaded("s").rich_text_tag(Some(r#"Q&A <draft> "final" it's"#)),
        "<bc-attachment sgid=\"s\" caption=\"Q&amp;A &lt;draft&gt; &quot;final&quot; it&#39;s\"></bc-attachment>"
    );
}

#[tokio::test]
async fn a_zero_byte_upload_still_reports_completion_once() {
    let server = upload_server(created("https://3.basecampapi.com/ignored")).await;
    let progress = Arc::new(Mutex::new(Vec::new()));
    let seen = progress.clone();
    account(&server)
        .attachments()
        .upload(
            UploadSource::bytes(Bytes::new()),
            UploadOptions::new()
                .filename("empty.txt")
                .on_progress(move |sent, total| seen.lock().unwrap().push((sent, total))),
        )
        .await
        .unwrap();
    let progress = progress.lock().unwrap();
    assert_eq!(progress.last(), Some(&(0, 0)));
    assert_eq!(
        progress.iter().filter(|report| **report == (0, 0)).count(),
        1,
        "completion is reported exactly once: {progress:?}"
    );
}

#[tokio::test]
async fn a_directory_is_refused_before_any_request() {
    let server = MockServer::start().await;
    let error = account(&server)
        .attachments()
        .upload(
            UploadSource::file(std::env::temp_dir()),
            UploadOptions::new(),
        )
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::Usage);
    assert!(server.received_requests().await.unwrap().is_empty());
}

#[tokio::test]
async fn an_empty_filename_is_refused_before_any_request() {
    let server = MockServer::start().await;
    let error = account(&server)
        .attachments()
        .upload(
            UploadSource::bytes(Bytes::from_static(b"x")),
            UploadOptions::new().filename(""),
        )
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::Usage);
    assert!(server.received_requests().await.unwrap().is_empty());
}

/// An executor that answers the create and the PUT and never reports upload progress, as
/// SPEC §13 lets one do: the composite still owes the caller its completion report.
struct Silent;

#[async_trait]
impl RequestExecutor for Silent {
    async fn execute(&self, request: ExecutorRequest) -> Result<ExecutorResponse, ExecutorError> {
        let (status, body) = if request.method.as_str() == "POST" {
            (
                200,
                created("https://3.basecampapi.com/ignored").to_string(),
            )
        } else {
            (204, String::new())
        };
        Ok(ExecutorResponse::new(
            StatusCode::from_u16(status).unwrap(),
            HeaderMap::new(),
            body,
        ))
    }
}

async fn progress_under_a_silent_executor(data: &'static [u8]) -> Vec<(u64, u64)> {
    let account = Client::builder(Config::default().with_base_url("https://3.basecampapi.com"))
        .executor(Arc::new(Silent))
        .build()
        .unwrap()
        .for_account("999");
    let progress = Arc::new(Mutex::new(Vec::new()));
    let seen = progress.clone();
    account
        .attachments()
        .upload(
            UploadSource::bytes(Bytes::from_static(data)),
            UploadOptions::new()
                .filename("empty.txt")
                .on_progress(move |sent, total| seen.lock().unwrap().push((sent, total))),
        )
        .await
        .unwrap();
    progress.lock().unwrap().clone()
}

#[tokio::test]
async fn completion_is_reported_once_when_the_executor_reports_nothing() {
    assert_eq!(progress_under_a_silent_executor(b"").await, vec![(0, 0)]);
    assert_eq!(progress_under_a_silent_executor(b"abc").await, vec![(3, 3)]);
}

/// bc3 answering `error_description: ""` has said nothing: the §18 hint still applies.
#[tokio::test]
async fn an_empty_error_description_still_gets_the_upload_hint() {
    let empty = json!({"error": "No", "error_description": ""});
    for (create_status, put_status, code, hint) in [
        (507, 204, ErrorCode::LimitExceeded, STORAGE_LIMIT_HINT),
        (200, 404, ErrorCode::NotFound, UPLOAD_GONE_HINT),
        (200, 403, ErrorCode::Forbidden, UPLOAD_REFUSED_HINT),
    ] {
        let server = MockServer::start().await;
        let create = if create_status == 200 {
            ResponseTemplate::new(200).set_body_json(created("https://3.basecampapi.com/ignored"))
        } else {
            ResponseTemplate::new(create_status).set_body_json(empty.clone())
        };
        Mock::given(method("POST"))
            .and(path("/999/attachments/direct_uploads.json"))
            .respond_with(create)
            .mount(&server)
            .await;
        Mock::given(method("PUT"))
            .and(path(format!("/999/attachments/direct_uploads/{SGID}")))
            .respond_with(ResponseTemplate::new(put_status).set_body_json(empty.clone()))
            .mount(&server)
            .await;
        let (source, options) = hello();
        let error = account(&server)
            .attachments()
            .upload(source, options)
            .await
            .unwrap_err();
        assert_eq!(error.code(), code);
        assert_eq!(error.hint(), Some(hint), "{code:?}");
    }
}

/// A create that answers an empty `attachable_sgid` names no upload to PUT to: refused as
/// a malformed 2xx, never a PUT to `.../direct_uploads/`.
#[tokio::test]
async fn an_empty_attachable_sgid_is_refused_before_the_put() {
    let server = MockServer::start().await;
    let mut create = created("https://3.basecampapi.com/ignored");
    create["attachable_sgid"] = json!("");
    Mock::given(method("POST"))
        .and(path("/999/attachments/direct_uploads.json"))
        .respond_with(ResponseTemplate::new(200).set_body_json(create))
        .mount(&server)
        .await;
    Mock::given(method("PUT"))
        .respond_with(ResponseTemplate::new(204))
        .mount(&server)
        .await;
    let (source, options) = hello();
    let error = account(&server)
        .attachments()
        .upload(source, options)
        .await
        .unwrap_err();
    assert_eq!(error.code(), ErrorCode::ApiError);
    assert_eq!(server.received_requests().await.unwrap().len(), 1);
}

#[test]
fn a_raw_body_matches_bytes_not_a_lossy_decode() {
    assert!(raw_body_matches(b"hello upload", "hello upload"));
    assert!(raw_body_matches(b"", ""));
    assert!(!raw_body_matches(&[0xff], "\u{FFFD}"));
    assert!(!raw_body_matches(b"hello", "hello upload"));
}
