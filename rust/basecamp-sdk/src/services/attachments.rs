//! Attachments: the generated wire methods plus the `upload` composite of SPEC §18
//! "Attachment Uploads".
//!
//! [`AttachmentsService::upload`] makes the direct upload in two generated calls:
//! [`AttachmentsService::create_direct_upload`] for the attachment awaiting its file, then
//! [`AttachmentsService::upload_direct_upload_with_body`] for its bytes, addressed by the
//! returned `attachable_sgid` on the client's own base URL. The create's
//! `direct_upload.url` is never followed: bc3 answers the sgid route on every host it
//! serves, so the `Authorization` header never leaves the configured origin. Hooks observe
//! `CreateDirectUpload` then `UploadDirectUpload` under their own identities.
//!
//! Request options attach to the [`AccountClient`](crate::AccountClient) scope
//! ([`AccountClient::with_request_options`](crate::AccountClient::with_request_options)),
//! so both calls carry whatever the client the service came from carries (SPEC §18 rule 7).
//! The PUT alone carries a copy of them with `Content-MD5` added: the RFC 1864 digest of
//! the bytes it sends, which lets bc3 answer a resend of a PUT it already stored with 204.
//! A caller of the generated `upload_direct_upload` sends that header itself, in its
//! request options' headers.

use std::fmt;
use std::path::{Path, PathBuf};
use std::sync::Arc;
use std::sync::atomic::{AtomicBool, Ordering};

use bytes::Bytes;
use futures_util::{Stream, StreamExt};
use tokio::io::AsyncReadExt;

pub use crate::generated::services::attachments::AttachmentsService;

use crate::error::{Error, ErrorCode};
use crate::executor::{ByteStream, RequestBody};
use crate::generated::types::{CreateDirectUploadRequestContent, DirectUploadBlob};

/// The hint a 507 on the create carries when bc3 sent none (SPEC §18).
pub const STORAGE_LIMIT_HINT: &str =
    "The account has reached its storage limit. Free up space or upgrade before uploading.";
/// The hint a 404 on the PUT carries when bc3 sent none (SPEC §18).
pub const UPLOAD_GONE_HINT: &str = "This direct upload can't take a file: its 24 hours to upload have passed, or it no longer exists. Start a new upload.";
/// The hint a 403 on the PUT carries when bc3 sent none (SPEC §18).
pub const UPLOAD_REFUSED_HINT: &str =
    "This direct upload already holds a file, or you can't upload to it. Start a new upload.";

/// The content type when neither the caller nor the filename's extension names one; bc3
/// sniffs the type itself.
const FALLBACK_CONTENT_TYPE: &str = "application/octet-stream";

type Opener = Arc<dyn Fn() -> ByteStream + Send + Sync>;
type Progress = Arc<dyn Fn(u64, u64) + Send + Sync>;

/// Where the bytes of an [`AttachmentsService::upload`] come from.
#[derive(Clone)]
pub struct UploadSource(Source);

#[derive(Clone)]
enum Source {
    Bytes(Bytes),
    File(PathBuf),
    Stream { open: Opener, length: Option<u64> },
}

impl UploadSource {
    /// Bytes held in memory. The upload needs a filename for them.
    pub fn bytes(bytes: impl Into<Bytes>) -> UploadSource {
        UploadSource(Source::Bytes(bytes.into()))
    }

    /// A file on disk, read as it is sent. Its name is the upload's default filename and
    /// its size, read when the upload starts, the declared byte size.
    pub fn file(path: impl Into<PathBuf>) -> UploadSource {
        UploadSource(Source::File(path.into()))
    }

    /// A stream the SDK opens with `open`: once before the create, to compute the PUT's
    /// `Content-MD5`, then once per attempt, so a resent PUT starts again from byte zero.
    /// Each opening must yield the same bytes. `length` is its exact size in bytes: the
    /// create declares it before a byte is read, so a stream given `None` is a `usage`
    /// error before any request. The upload needs a filename for it.
    pub fn stream<F, S>(length: Option<u64>, open: F) -> UploadSource
    where
        F: Fn() -> S + Send + Sync + 'static,
        S: Stream<Item = Result<Bytes, std::io::Error>> + Send + 'static,
    {
        UploadSource(Source::Stream {
            open: Arc::new(move || Box::pin(open()) as ByteStream),
            length,
        })
    }
}

impl fmt::Debug for UploadSource {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match &self.0 {
            Source::Bytes(bytes) => f
                .debug_tuple("UploadSource::Bytes")
                .field(&bytes.len())
                .finish(),
            Source::File(path) => f.debug_tuple("UploadSource::File").field(path).finish(),
            Source::Stream { length, .. } => f
                .debug_struct("UploadSource::Stream")
                .field("length", length)
                .finish_non_exhaustive(),
        }
    }
}

/// The optional parts of an [`AttachmentsService::upload`].
#[derive(Clone, Default)]
pub struct UploadOptions {
    filename: Option<String>,
    content_type: Option<String>,
    on_progress: Option<Progress>,
}

impl UploadOptions {
    /// No filename, content type or progress callback.
    pub fn new() -> UploadOptions {
        UploadOptions::default()
    }

    /// The attachment's filename. Defaults to a file source's name; required for bytes or
    /// a stream.
    #[must_use]
    pub fn filename(mut self, filename: impl Into<String>) -> UploadOptions {
        self.filename = Some(filename.into());
        self
    }

    /// The attachment's content type. Defaults to the type the filename's extension
    /// names, else `application/octet-stream`.
    #[must_use]
    pub fn content_type(mut self, content_type: impl Into<String>) -> UploadOptions {
        self.content_type = Some(content_type.into());
        self
    }

    /// Upload progress: bytes sent so far, and the total. Reported as the PUT's body goes
    /// out where the client's stack reports it ([`AccountClient::supports_upload_progress`]),
    /// and in every case once with `(total, total)` when the PUT has answered. A callback
    /// that panics is ignored.
    ///
    /// [`AccountClient::supports_upload_progress`]: crate::AccountClient::supports_upload_progress
    #[must_use]
    pub fn on_progress(
        mut self,
        on_progress: impl Fn(u64, u64) + Send + Sync + 'static,
    ) -> UploadOptions {
        self.on_progress = Some(Arc::new(on_progress));
        self
    }
}

impl fmt::Debug for UploadOptions {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.debug_struct("UploadOptions")
            .field("filename", &self.filename)
            .field("content_type", &self.content_type)
            .field("on_progress", &self.on_progress.is_some())
            .finish()
    }
}

/// An attachment whose file has been uploaded: what the create answered, with the
/// filename, content type and size the caller sent where the answer omits them.
#[derive(Debug, Clone, PartialEq, Eq, serde::Serialize, serde::Deserialize)]
#[non_exhaustive]
pub struct UploadedAttachment {
    /// The sgid rich text embeds the attachment by.
    pub attachable_sgid: String,
    /// The attachment's filename.
    pub filename: String,
    /// The attachment's content type.
    pub content_type: String,
    /// The attachment's size in bytes.
    pub byte_size: u64,
    /// Whether bc3 renders a preview of it.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub previewable: Option<bool>,
    /// Where the preview's status can be polled.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub preview_status_url: Option<String>,
}

impl UploadedAttachment {
    /// The `<bc-attachment>` tag that embeds this attachment in rich text, with a
    /// `caption` attribute when one is given, each attribute value escaped for an HTML
    /// attribute. Content carrying it saves only once the upload's PUT has answered: bc3
    /// refuses rich text naming an attachment whose file it does not hold yet (422).
    pub fn rich_text_tag(&self, caption: Option<&str>) -> String {
        let caption = caption
            .map(|caption| format!(" caption=\"{}\"", escape_attribute(caption)))
            .unwrap_or_default();
        format!(
            "<bc-attachment sgid=\"{}\"{caption}></bc-attachment>",
            escape_attribute(&self.attachable_sgid)
        )
    }
}

fn escape_attribute(value: &str) -> String {
    let mut escaped = String::with_capacity(value.len());
    for character in value.chars() {
        match character {
            '&' => escaped.push_str("&amp;"),
            '<' => escaped.push_str("&lt;"),
            '>' => escaped.push_str("&gt;"),
            '"' => escaped.push_str("&quot;"),
            '\'' => escaped.push_str("&#39;"),
            other => escaped.push(other),
        }
    }
    escaped
}

/// The content type a filename's extension names, from a small table of the types people
/// attach; `None` for anything else.
fn content_type_for(filename: &str) -> Option<&'static str> {
    let extension = Path::new(filename)
        .extension()?
        .to_str()?
        .to_ascii_lowercase();
    Some(match extension.as_str() {
        "png" => "image/png",
        "jpg" | "jpeg" => "image/jpeg",
        "gif" => "image/gif",
        "webp" => "image/webp",
        "svg" => "image/svg+xml",
        "heic" => "image/heic",
        "heif" => "image/heif",
        "bmp" => "image/bmp",
        "tif" | "tiff" => "image/tiff",
        "ico" => "image/vnd.microsoft.icon",
        "pdf" => "application/pdf",
        "txt" => "text/plain",
        "md" => "text/markdown",
        "csv" => "text/csv",
        "html" | "htm" => "text/html",
        "css" => "text/css",
        "rtf" => "application/rtf",
        "json" => "application/json",
        "xml" => "application/xml",
        "zip" => "application/zip",
        "gz" => "application/gzip",
        "tar" => "application/x-tar",
        "doc" => "application/msword",
        "docx" => "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
        "xls" => "application/vnd.ms-excel",
        "xlsx" => "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        "ppt" => "application/vnd.ms-powerpoint",
        "pptx" => "application/vnd.openxmlformats-officedocument.presentationml.presentation",
        "key" => "application/vnd.apple.keynote",
        "numbers" => "application/vnd.apple.numbers",
        "pages" => "application/vnd.apple.pages",
        "mp3" => "audio/mpeg",
        "m4a" => "audio/mp4",
        "wav" => "audio/wav",
        "mp4" => "video/mp4",
        "m4v" => "video/x-m4v",
        "mov" => "video/quicktime",
        "webm" => "video/webm",
        _ => return None,
    })
}

/// Supplies the SPEC §18 hint for a status bc3 answers without one, keeping the error's
/// code, status and everything else it carries.
fn with_upload_hint(error: Error, code: ErrorCode, status: u16, hint: &str) -> Error {
    if error.code() == code
        && error.http_status() == Some(status)
        && error.hint().is_none_or(str::is_empty)
    {
        error.with_hint(hint)
    } else {
        error
    }
}

/// The `Content-MD5` (RFC 1864) of the bytes the source holds, read once and apart from
/// the PUT's body, so the read reports no progress. A source that can't be read is a
/// `usage` error, as an unreadable file's size is.
async fn content_md5(source: &UploadSource) -> Result<String, Error> {
    let mut md5 = crate::checksum::Md5::new();
    match &source.0 {
        Source::Bytes(bytes) => md5.update(bytes),
        Source::File(path) => {
            let unreadable = |error: std::io::Error| {
                Error::usage(format!("{} could not be read: {error}", path.display()))
            };
            let mut file = tokio::fs::File::open(path).await.map_err(unreadable)?;
            let mut buffer = vec![0; 64 * 1024];
            loop {
                let read = file.read(&mut buffer).await.map_err(unreadable)?;
                if read == 0 {
                    break;
                }
                md5.update(&buffer[..read]);
            }
        }
        Source::Stream { open, .. } => {
            let mut stream = open();
            while let Some(chunk) = stream.next().await {
                let chunk = chunk.map_err(|error| {
                    Error::usage(format!("the upload's stream could not be read: {error}"))
                })?;
                md5.update(&chunk);
            }
        }
    }
    Ok(crate::checksum::content_md5(&md5.finish()))
}

/// The filename and exact byte size an upload declares, or the `usage` error that stops it
/// before any request.
async fn name_and_size(
    source: &UploadSource,
    filename: Option<String>,
) -> Result<(String, u64), Error> {
    Ok(match &source.0 {
        Source::Bytes(bytes) => (
            filename.ok_or_else(|| Error::usage("an upload of bytes needs a filename"))?,
            bytes.len() as u64,
        ),
        Source::File(path) => {
            let metadata = tokio::fs::metadata(path).await.map_err(|error| {
                Error::usage(format!("{} could not be read: {error}", path.display()))
            })?;
            if !metadata.is_file() {
                return Err(Error::usage(format!(
                    "{} is not a file to upload",
                    path.display()
                )));
            }
            let filename = match filename {
                Some(filename) => filename,
                None => path
                    .file_name()
                    .and_then(|name| name.to_str())
                    .map(ToString::to_string)
                    .ok_or_else(|| {
                        Error::usage(format!("{} names no file to upload", path.display()))
                    })?,
            };
            (filename, metadata.len())
        }
        Source::Stream { length, .. } => (
            filename.ok_or_else(|| Error::usage("an upload of a stream needs a filename"))?,
            length.ok_or_else(|| {
                Error::usage("an upload of a stream needs its exact length in bytes")
            })?,
        ),
    })
}

impl AttachmentsService<'_> {
    /// Uploads a file as an attachment rich text can embed: creates the direct upload,
    /// then PUTs the bytes to its `attachable_sgid` on the client's own base URL.
    ///
    /// The filename defaults to a file source's name and is required for bytes or a
    /// stream; the content type defaults to the type the filename's extension names, else
    /// `application/octet-stream`. The declared byte size is the source's exact length, so
    /// a stream without one is refused as `usage` before any request, as is a file whose
    /// size cannot be read.
    ///
    /// Before the create, the source is read once, without progress reports, for the MD5
    /// the PUT sends as `Content-MD5` (RFC 1864), replacing any `Content-MD5` among the
    /// client's request options; the create carries the options as they are. With it bc3
    /// answers a resend of a PUT whose file it already stored with 204, so the PUT is
    /// safely resent on 429 and 503 like any idempotent request. A source that cannot be
    /// read fails as `usage` before anything is staged. Every source here can be read
    /// twice (bytes, a file, a stream factory); a one-shot stream, which the SDK could hash
    /// only by holding it whole, is not a source this takes.
    ///
    /// A full account answers the create with 507 (`limit_exceeded`) and no PUT follows. A
    /// PUT answered 404 (`not_found`) means the direct upload's 24 hours to take its file
    /// have passed or it no longer exists; 403 (`forbidden`) means it already holds a file
    /// or the caller can't upload to it. Either way, start a new upload. Each carries SPEC
    /// §18's hint when bc3 sent none.
    ///
    /// ```no_run
    /// # async fn example(account: basecamp_sdk::AccountClient) -> Result<(), basecamp_sdk::Error> {
    /// use basecamp_sdk::services::attachments::{UploadOptions, UploadSource};
    ///
    /// let uploaded = account
    ///     .attachments()
    ///     .upload(UploadSource::file("report.pdf"), UploadOptions::new())
    ///     .await?;
    /// let content = format!("<div>{}</div>", uploaded.rich_text_tag(Some("Q3 report")));
    /// # let _ = content;
    /// # Ok(())
    /// # }
    /// ```
    pub async fn upload(
        &self,
        source: UploadSource,
        options: UploadOptions,
    ) -> Result<UploadedAttachment, Error> {
        let UploadOptions {
            filename,
            content_type,
            on_progress,
        } = options;
        let (filename, byte_size) = name_and_size(&source, filename).await?;
        if filename.is_empty() {
            return Err(Error::usage("an upload needs a non-empty filename"));
        }
        let content_type = content_type
            .filter(|content_type| !content_type.is_empty())
            .unwrap_or_else(|| {
                content_type_for(&filename)
                    .unwrap_or(FALLBACK_CONTENT_TYPE)
                    .to_string()
            });
        let declared_size = i64::try_from(byte_size).map_err(|_| {
            Error::usage("an upload's byte size must fit in a signed 64-bit integer")
        })?;
        // Hashed before the create, so a source that can't be read stages nothing, and once
        // per upload, so every attempt of the PUT names the same bytes.
        let digest = content_md5(&source).await?;
        let put_client =
            self.client()
                .with_request_options(crate::request_options::with_content_md5(
                    self.client().request_options(),
                    &digest,
                ));

        let created = self
            .create_direct_upload(&CreateDirectUploadRequestContent {
                blob: DirectUploadBlob {
                    filename: filename.clone(),
                    byte_size: declared_size,
                    content_type: content_type.clone(),
                },
            })
            .await
            .map_err(|error| {
                with_upload_hint(error, ErrorCode::LimitExceeded, 507, STORAGE_LIMIT_HINT)
            })?;
        if created.attachable_sgid.is_empty() {
            return Err(Error::new(
                ErrorCode::ApiError,
                "the direct upload bc3 created has an empty attachable_sgid",
            ));
        }

        let mut body = match source.0 {
            Source::Bytes(bytes) => RequestBody::bytes(content_type.clone(), bytes),
            Source::File(path) => RequestBody::file(content_type.clone(), path),
            Source::Stream { open, .. } => {
                RequestBody::stream(content_type.clone(), move || open())
            }
        }
        .with_length(byte_size);
        // Whether the stack already reported the last byte. A flag, not a high-water mark:
        // a zero-byte upload may see no report at all, and still gets its (0, 0) below.
        let completed = Arc::new(AtomicBool::new(false));
        if let Some(on_progress) = &on_progress {
            let on_progress = on_progress.clone();
            let completed = completed.clone();
            body = body.on_progress(move |sent, total| {
                if sent >= byte_size {
                    completed.store(true, Ordering::Relaxed);
                }
                on_progress(sent, total.unwrap_or(byte_size));
            });
        }
        put_client
            .attachments()
            .upload_direct_upload_with_body(&created.attachable_sgid, body)
            .await
            .map_err(|error| {
                let error = with_upload_hint(error, ErrorCode::NotFound, 404, UPLOAD_GONE_HINT);
                with_upload_hint(error, ErrorCode::Forbidden, 403, UPLOAD_REFUSED_HINT)
            })?;
        if let Some(on_progress) = on_progress
            && !completed.load(Ordering::Relaxed)
        {
            crate::hooks::guarded(|| on_progress(byte_size, byte_size));
        }

        Ok(UploadedAttachment {
            attachable_sgid: created.attachable_sgid,
            filename: created
                .filename
                .filter(|name| !name.is_empty())
                .unwrap_or(filename),
            content_type: created
                .content_type
                .filter(|content_type| !content_type.is_empty())
                .unwrap_or(content_type),
            byte_size: created
                .byte_size
                .and_then(|size| u64::try_from(size).ok())
                .unwrap_or(byte_size),
            previewable: created.previewable,
            preview_status_url: created.preview_status_url,
        })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn attachment(sgid: &str) -> UploadedAttachment {
        UploadedAttachment {
            attachable_sgid: sgid.to_string(),
            filename: "a.png".to_string(),
            content_type: "image/png".to_string(),
            byte_size: 1,
            previewable: None,
            preview_status_url: None,
        }
    }

    #[test]
    fn rich_text_tag_without_a_caption() {
        assert_eq!(
            attachment("BAh7--abc").rich_text_tag(None),
            "<bc-attachment sgid=\"BAh7--abc\"></bc-attachment>"
        );
    }

    #[test]
    fn rich_text_tag_escapes_the_caption_and_the_sgid() {
        assert_eq!(
            attachment("a\"b").rich_text_tag(Some("Tom & \"Jerry's\" <cut>")),
            "<bc-attachment sgid=\"a&quot;b\" caption=\"Tom &amp; &quot;Jerry&#39;s&quot; &lt;cut&gt;\"></bc-attachment>"
        );
    }

    /// A file larger than one 64 KiB read, hashed in pieces, matches the shared vector for
    /// the same bytes (`conformance/vectors/content-md5.json`, "1000003 x \"a\"").
    #[tokio::test]
    async fn a_file_larger_than_one_read_hashes_in_pieces() {
        let dir = std::env::temp_dir().join(format!(
            "basecamp-sdk-md5-{}-{}",
            std::process::id(),
            std::time::SystemTime::now()
                .duration_since(std::time::UNIX_EPOCH)
                .map_or(0, |elapsed| elapsed.as_nanos())
        ));
        std::fs::create_dir_all(&dir).ok();
        let path = dir.join("large.bin");
        std::fs::write(&path, vec![b'a'; 1_000_003]).ok();
        let digest = content_md5(&UploadSource::file(&path)).await;
        let _ = std::fs::remove_dir_all(&dir);
        assert_eq!(digest.ok().as_deref(), Some("Wr5RthrYjslmAd+szcM5aQ=="));
    }

    #[test]
    fn content_type_comes_from_the_extension_or_nothing() {
        assert_eq!(content_type_for("logo.PNG"), Some("image/png"));
        assert_eq!(content_type_for("report.pdf"), Some("application/pdf"));
        assert_eq!(content_type_for("archive.unknownext"), None);
        assert_eq!(content_type_for("README"), None);
    }
}
