//! SPEC §8: `Link`-header pagination.

use std::ops::Deref;
use std::sync::Arc;

use futures_util::Stream;
use serde::de::DeserializeOwned;
use url::Url;

use crate::client::{AccountClient, Response};
use crate::error::Error;
use crate::hooks::OperationInfo;
use crate::operation::Operation;
use crate::request_options::{Carried, RequestOptions};
use crate::route::Route;
use crate::security::{is_same_origin, redact_url};

/// One page of a paginated read, with the cursor Basecamp handed out for the next one.
///
/// The page derefs to its value, so `page.iter()` on a `Page<Vec<T>>` reads the same as it
/// would on the list itself.
#[derive(Debug, Clone)]
pub struct Page<T> {
    value: T,
    next: Option<Result<Url, String>>,
    total_count: Option<u64>,
    route: &'static Route,
    /// What the hooks were told about the read, path parameters included, so a follow-on
    /// page is reported as the same operation on the same record.
    info: OperationInfo,
    /// The request asked for exactly this page (SPEC §8's positive `page`): the cursor is
    /// reported, never followed.
    pinned: bool,
    /// The read's request options (SPEC §13), which every follow-on page carries.
    options: Carried,
}

impl<T> Page<T> {
    pub(crate) fn new(
        value: T,
        response: &Response,
        route: &'static Route,
        info: OperationInfo,
        pinned: bool,
    ) -> Page<T> {
        let next = next_link(response);
        let total_count = total_count_of(response);
        Page {
            value,
            next,
            total_count,
            route,
            info,
            pinned,
            options: Carried::default(),
        }
    }

    /// The page, carrying the request options of the read that fetched it.
    pub(crate) fn carrying(mut self, options: Option<Arc<RequestOptions>>) -> Page<T> {
        self.options = Carried(options);
        self
    }

    pub(crate) fn options(&self) -> Option<&Arc<RequestOptions>> {
        self.options.0.as_ref()
    }

    pub(crate) fn route(&self) -> &'static Route {
        self.route
    }

    pub(crate) fn info(&self) -> &OperationInfo {
        &self.info
    }

    /// The page's contents, owned.
    pub fn into_inner(self) -> T {
        self.value
    }

    /// The page's contents.
    pub fn value(&self) -> &T {
        &self.value
    }

    /// The URL of the page after this one, as the `Link` header named it, when it named
    /// one that is a URL.
    pub fn next_url(&self) -> Option<&Url> {
        self.next.as_ref().and_then(|next| next.as_ref().ok())
    }

    /// Whether Basecamp named a page after this one, whether or not its target resolves.
    pub fn has_next(&self) -> bool {
        self.next.is_some()
    }

    /// Whether the request selected exactly this page. A pinned page's cursor says more
    /// exists — [`Page::has_next`], [`ListMeta::truncated`] — and is never followed.
    pub fn is_pinned(&self) -> bool {
        self.pinned
    }

    /// The next target to follow, as a URL, or a usage error when Basecamp named one that
    /// is not; none for a pinned page.
    pub(crate) fn next_target(&self) -> Option<Result<Url, Error>> {
        if self.pinned {
            return None;
        }
        self.next.as_ref().map(|next| match next {
            Ok(url) => Ok(url.clone()),
            Err(_) => Err(unresolvable_next()),
        })
    }

    /// The `X-Total-Count` header, when the read carried one.
    pub fn total_count(&self) -> Option<u64> {
        self.total_count
    }
}

/// What one page of a paginated read holds: the array itself for the reads that answer a
/// bare array, or the member of an envelope that the model names as the collection (the
/// generated shape of such a read implements this). [`AccountClient::collect_all`] and
/// [`AccountClient::items`] gather over it; the envelope's other members are the same on
/// every page, so read them off the first.
pub trait PageItems {
    /// The element type.
    type Item;

    /// The page's items, in order.
    fn into_items(self) -> Vec<Self::Item>;
}

impl<T> PageItems for Vec<T> {
    type Item = T;

    fn into_items(self) -> Vec<T> {
        self
    }
}

impl<T> Deref for Page<T> {
    type Target = T;

    fn deref(&self) -> &T {
        &self.value
    }
}

/// SPEC §8's `ListResult`: every item an auto-paginating read collected, and what it
/// learned about the collection on the way.
#[derive(Debug, Clone, PartialEq, Eq)]
#[non_exhaustive]
pub struct ListResult<T> {
    /// The items, in page order.
    pub items: Vec<T>,
    /// What the read learned about the collection.
    pub meta: ListMeta,
}

/// What an auto-paginating read learned about the collection.
#[derive(Debug, Clone, PartialEq, Eq, Default)]
#[non_exhaustive]
pub struct ListMeta {
    /// `X-Total-Count`, or 0 when the server sent none.
    pub total_count: u64,
    /// Items beyond those returned were available: a next link was left unfollowed —
    /// because `max_items` was reached or the client's page cap was hit — or excess items
    /// were dropped.
    pub truncated: bool,
    /// The page the read stopped before, when it stopped early.
    pub next_url: Option<Url>,
}

impl AccountClient {
    /// Reads the page after the given one, or `None` when Basecamp named no next page or
    /// the page was pinned. The read is the same operation as the first page — same hooks
    /// identity, same retry policy — and a `Link` header pointing off the API origin (the
    /// configured base URL's), or downgrading it to plain HTTP, is refused rather than
    /// followed, even when an executor answered the page from another origin.
    pub fn next_page<T: DeserializeOwned>(
        &self,
        page: &Page<T>,
    ) -> impl Future<Output = Result<Option<Page<T>>, Error>> + Send + '_ {
        // The follow-up is built here, not in the future, so the future never holds
        // `&Page<T>` across an await and is `Send` whatever `T` is.
        let operation = page.next_target().map(|next| self.follow_up(page, &next?));
        async move {
            match operation {
                None => Ok(None),
                Some(operation) => self.send_page(operation?).await.map(Some),
            }
        }
    }

    /// Reads every page after the first, up to `max_items` items and the client's page cap,
    /// and hands back everything as one list. Stopping early is reported in
    /// [`ListMeta::truncated`], never silently. A pinned page is the whole answer: nothing
    /// is followed, and `truncated` says whether the page named a successor.
    pub async fn collect_all<P: PageItems + DeserializeOwned>(
        &self,
        first: Page<P>,
        max_items: Option<usize>,
    ) -> Result<ListResult<P::Item>, Error> {
        let total_count = first.total_count().unwrap_or(0);
        let max_pages = self.max_pages();
        let mut page = first;
        let mut pages = 1;
        let mut items = Vec::new();
        let route = page.route();
        let info = page.info().clone();
        let options = page.options().cloned();
        loop {
            // The successor is resolved and validated only once it is about to be
            // fetched: a page the caps end the walk on may name one the walk never needs.
            let next_target = page.next_target();
            let more = page.has_next();
            let named = page.next_url().cloned();
            items.extend(page.into_inner().into_items());
            if let Some(cap) = max_items
                && items.len() >= cap
            {
                let truncated = more || items.len() > cap;
                items.truncate(cap);
                return Ok(ListResult {
                    items,
                    meta: ListMeta {
                        total_count,
                        truncated,
                        next_url: named,
                    },
                });
            }
            let Some(next) = next_target.transpose()? else {
                return Ok(ListResult {
                    items,
                    meta: ListMeta {
                        total_count,
                        truncated: more,
                        next_url: named,
                    },
                });
            };
            if pages >= max_pages {
                return Ok(ListResult {
                    items,
                    meta: ListMeta {
                        total_count,
                        truncated: true,
                        next_url: Some(next),
                    },
                });
            }
            let operation = self.follow_up_at(route, &info, &next, options.as_ref())?;
            page = self.send_page(operation).await?;
            pages += 1;
        }
    }
}

/// The pages of a walk: the one in hand, the follow-up that fetches the next one, or the
/// refusal a bad cursor earned — held back until the page before it has been yielded.
enum Pending<T> {
    Page(Page<T>),
    Fetch(Operation),
    Refused(Error),
}

impl AccountClient {
    /// Every page from `first` onward as a lazy stream, one request per page as it is
    /// polled, up to the client's page cap. An error ends the stream; the pages before it
    /// have already been yielded. Cancellation-safe: dropping the stream between pages
    /// sends nothing more. The cap ends the stream after its last page, whose
    /// [`Page::has_next`] still says whether more was available.
    pub fn pages<T: DeserializeOwned + Send + 'static>(
        &self,
        first: Page<T>,
    ) -> impl Stream<Item = Result<Page<T>, Error>> + Send + '_ {
        let max_pages = self.max_pages();
        // The page in hand is yielded before its successor is asked for, so taking one
        // page costs one request and a failing follow-up comes after the pages before it.
        futures_util::stream::try_unfold(
            (Some(Pending::Page(first)), 0usize),
            move |(pending, yielded)| async move {
                let page = match pending {
                    None => return Ok(None),
                    Some(Pending::Page(page)) => page,
                    Some(Pending::Fetch(operation)) => self.send_page(operation).await?,
                    Some(Pending::Refused(error)) => return Err(error),
                };
                let following = if yielded + 1 < max_pages {
                    self.pending_follow_up(&page)
                } else {
                    None
                };
                Ok(Some((page, (following, yielded + 1))))
            },
        )
    }

    /// Every item from `first` onward as a lazy stream, page by page. A page cap that
    /// leaves a next page unread ends the stream with a `usage` error after the items it
    /// did read, so a capped collection is never mistaken for a complete one (SPEC §8).
    pub fn items<P>(&self, first: Page<P>) -> impl Stream<Item = Result<P::Item, Error>> + Send + '_
    where
        P: PageItems + DeserializeOwned + Send + 'static,
        P::Item: Send + 'static,
    {
        use futures_util::TryStreamExt;
        let max_pages = self.max_pages();
        futures_util::stream::try_unfold(
            (Some(Pending::Page(first)), 0usize),
            move |(pending, yielded)| async move {
                let page = match pending {
                    None => return Ok::<_, Error>(None),
                    Some(Pending::Page(page)) => page,
                    Some(Pending::Fetch(operation)) => self.send_page(operation).await?,
                    Some(Pending::Refused(error)) => return Err(error),
                };
                let capped = yielded + 1 >= max_pages;
                let following = if capped {
                    None
                } else {
                    self.pending_follow_up(&page)
                };
                let truncated = capped && page.has_next();
                let mut items: Vec<Result<P::Item, Error>> =
                    page.into_inner().into_items().into_iter().map(Ok).collect();
                if truncated {
                    items.push(Err(Error::usage(format!(
                        "collection truncated at the page cap (max_pages = {max_pages}) with a next page available"
                    ))));
                }
                Ok(Some((
                    futures_util::stream::iter(items),
                    (following, yielded + 1),
                )))
            },
        )
        .try_flatten()
    }

    fn pending_follow_up<T>(&self, page: &Page<T>) -> Option<Pending<T>> {
        let next = page.next_target()?;
        Some(match next.and_then(|next| self.follow_up(page, &next)) {
            Ok(operation) => Pending::Fetch(operation),
            Err(error) => Pending::Refused(error),
        })
    }
}

/// A response's `rel="next"` target, resolved against the URL the response answered; the
/// raw target when it does not resolve to a URL. The walk and the page read both read the
/// next page here, so they cannot disagree about what it is.
fn next_link(response: &Response) -> Option<Result<Url, String>> {
    response
        .header("link")
        .and_then(parse_next_link)
        .map(|target| response.url.join(&target).map_err(|_| target))
}

/// `X-Total-Count`, when the response carried one that reads as a count. The walk's
/// [`ListMeta::total_count`] reads it here; a page read is stricter
/// ([`page_total_count`]).
fn total_count_of(response: &Response) -> Option<u64> {
    response
        .header("x-total-count")
        .and_then(|value| value.trim().parse().ok())
}

/// SPEC §8 step 6: `X-Total-Count` as a non-negative decimal integer — ASCII digits only,
/// optionally surrounded by whitespace — or `None` when the header is absent or anything
/// else (a sign, a separator, a fraction, a value past `u64`).
fn page_total_count(value: Option<&str>) -> Option<u64> {
    let digits = value?.trim();
    if digits.is_empty() || !digits.bytes().all(|byte| byte.is_ascii_digit()) {
        return None;
    }
    digits.parse().ok()
}

/// The refusal for a `rel="next"` target that does not resolve to a URL.
fn unresolvable_next() -> Error {
    Error::usage("pagination Link header names a target that is not a URL")
}

/// SPEC §8: a next page off the origin of the page that named it — another host, another
/// port, or plain HTTP in place of HTTPS — is refused, whether the walk is about to follow
/// it or a page read is about to hand it out.
pub(crate) fn require_same_origin_next(next: &Url, origin: &Url) -> Result<(), Error> {
    if is_same_origin(next, origin) {
        Ok(())
    } else {
        Err(Error::usage(format!(
            "pagination Link header points to a different origin: {}",
            redact_url(next)
        )))
    }
}

/// SPEC §8's single-page read: one page of a `Link`-paginated collection and the
/// continuation for the page after it.
///
/// Every `Link`-paginated operation has a page sibling — `list` has `list_page`,
/// `person_progress` has `person_progress_page` — that sends exactly one request and answers
/// this. Pass [`PageRead::next`] back to the same sibling to read the following page; it is
/// a plain string, so it can be stored and handed back later, but it is opaque: nothing
/// other than the sibling that produced it should read it.
///
/// Unlike [`ListMeta::total_count`], [`PageRead::total_count`] tells an absent
/// `X-Total-Count` (`None`) apart from an empty collection (`Some(0)`).
///
/// SPEC §8 calls this record `Page<T>`; here it is `PageRead` because [`Page`] is
/// already the walk's public cursor type, and renaming that would break every walking caller.
#[derive(Debug, Clone, PartialEq, Eq)]
#[non_exhaustive]
pub struct PageRead<T> {
    /// This page's items, decoded as the walk decodes them.
    pub items: Vec<T>,
    /// The continuation for the page after this one: the absolute URL Basecamp's `Link`
    /// header named, already checked to share this page's origin. `None` on the last page.
    pub next: Option<String>,
    /// `X-Total-Count` as a non-negative decimal integer; `None` when the response carried
    /// none, or one that is not such an integer.
    pub total_count: Option<u64>,
}

impl<T> PageRead<T> {
    /// Whether there is a page after this one.
    pub fn has_next(&self) -> bool {
        self.next.is_some()
    }

    /// This page's items, by reference.
    pub fn iter(&self) -> std::slice::Iter<'_, T> {
        self.items.iter()
    }
}

impl<T> IntoIterator for PageRead<T> {
    type Item = T;
    type IntoIter = std::vec::IntoIter<T>;

    fn into_iter(self) -> Self::IntoIter {
        self.items.into_iter()
    }
}

impl<'a, T> IntoIterator for &'a PageRead<T> {
    type Item = &'a T;
    type IntoIter = std::slice::Iter<'a, T>;

    fn into_iter(self) -> Self::IntoIter {
        self.items.iter()
    }
}

/// What one page read learned besides its body: the continuation and the total. Generated
/// page siblings of a wrapped read pair it with the envelope's collection member.
#[derive(Debug, Clone)]
pub(crate) struct PageCursor {
    next: Option<String>,
    total_count: Option<u64>,
}

impl PageCursor {
    /// The page read of `items` under this cursor.
    pub(crate) fn with_items<T>(self, items: Vec<T>) -> PageRead<T> {
        PageRead {
            items,
            next: self.next,
            total_count: self.total_count,
        }
    }
}

impl AccountClient {
    /// SPEC §8's `readPage`: one request, never followed. With no continuation (or an empty
    /// one) it sends `operation` — the same first request the walking method sends; with
    /// one, it sends a GET to the continuation verbatim instead, under `operation`'s route
    /// and hooks identity. A continuation that is not an absolute URL on the configured
    /// `base_url`'s origin is refused with a `usage` error before anything is sent, and so
    /// is a `Link` that names a next page off the request's origin.
    pub async fn read_page<P: PageItems + DeserializeOwned>(
        &self,
        operation: Operation,
        continuation: Option<&str>,
    ) -> Result<PageRead<P::Item>, Error> {
        let (value, cursor) = self.read_page_value::<P>(operation, continuation).await?;
        Ok(cursor.with_items(value.into_items()))
    }

    /// [`AccountClient::read_page`], answering the whole decoded body and the cursor apart,
    /// for a wrapped read whose envelope members the sibling hands back too.
    pub(crate) async fn read_page_value<T: DeserializeOwned>(
        &self,
        operation: Operation,
        continuation: Option<&str>,
    ) -> Result<(T, PageCursor), Error> {
        let operation = self.continue_at(operation, continuation)?;
        // Every request a page read sends is on the configured origin: the first page is
        // built from `base_url`, and a continuation is refused off it above.
        let requested = self.base_url().clone();
        self.run(operation, |response| {
            // SPEC §8 Single-Page Reads step 5: `next` resolves against the URL that
            // answered — under an app executor, the final URL it reports, which may be on
            // another origin with no redirect behind it — and must share the origin of the
            // URL the SDK requested, never that final URL's (SPEC §8, §13).
            let next = match next_link(&response) {
                None => None,
                Some(Err(_)) => return Err(unresolvable_next()),
                Some(Ok(next)) => {
                    require_same_origin_next(&next, &requested)?;
                    Some(next.to_string())
                }
            };
            let total_count = page_total_count(response.header("x-total-count"));
            Ok((response.json()?, PageCursor { next, total_count }))
        })
        .await
    }

    /// The request a page read sends: `operation` itself for the first page (a `page` that is
    /// not positive dropped, as the walk drops it), or a GET to the continuation once it has
    /// been checked as an absolute URL on the configured origin whose path is the one
    /// `operation`'s path parameters build (SPEC §8 step 2c) — the continuation wins, and
    /// `operation`'s filters and `page` are not sent.
    fn continue_at(
        &self,
        operation: Operation,
        continuation: Option<&str>,
    ) -> Result<Operation, Error> {
        let Some(continuation) = continuation.filter(|continuation| !continuation.is_empty())
        else {
            let mut operation = operation;
            operation.drop_unpinned_page();
            return Ok(operation);
        };
        let url = Url::parse(continuation)
            .ok()
            .filter(Url::has_host)
            .ok_or_else(|| Error::usage("page continuation is not an absolute URL"))?;
        if !is_same_origin(&url, self.base_url()) {
            return Err(Error::usage(format!(
                "page continuation points to a different origin than base_url: {}",
                redact_url(&url)
            )));
        }
        // The first request this call would send, built as it would be sent: a continuation
        // saved from another list, operation or account names another path.
        let first = self.url_for(&operation)?;
        if url.path() != first.path() {
            return Err(Error::usage(format!(
                "page continuation is for another list: its path {} is not this call's {}",
                url.path(),
                first.path()
            )));
        }
        // The continuation is the same call's next request: it keeps any request options the
        // first page's operation carried (SPEC §13).
        Ok(Operation::at(
            operation.route,
            operation.info,
            url,
            operation.options.0,
        ))
    }
}

/// SPEC §8's `parseNextLink`: split on commas, take the first `rel="next"` part with an
/// extractable target, and never let a `rel="next"` part without one suppress a later one.
pub fn parse_next_link(header: &str) -> Option<String> {
    if header.is_empty() {
        return None;
    }
    header
        .split(',')
        .map(str::trim)
        .filter(|part| part.contains("rel=\"next\""))
        .find_map(extract_angle_bracketed)
}

/// SPEC §8's `extractAngleBracketed`: leftmost `<…>` with something inside, skipping an
/// empty `<>`, searching for `>` only after the `<`, in bytes, so it is linear.
fn extract_angle_bracketed(part: &str) -> Option<String> {
    let bytes = part.as_bytes();
    let mut cursor = 0;
    loop {
        let start = cursor + bytes[cursor..].iter().position(|b| *b == b'<')?;
        let end = start + 1 + bytes[start + 1..].iter().position(|b| *b == b'>')?;
        if end > start + 1 {
            return Some(part[start + 1..end].to_string());
        }
        cursor = start + 1;
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_page_reads_x_total_count_as_a_non_negative_decimal_integer_only() {
        assert_eq!(page_total_count(Some("75")), Some(75));
        assert_eq!(page_total_count(Some("0")), Some(0));
        assert_eq!(page_total_count(Some(" 12\t")), Some(12));
        assert_eq!(page_total_count(None), None);
        for refused in [
            "",
            "  ",
            "-3",
            "+3",
            "1_000",
            "1,000",
            "1.5",
            "abc",
            "12abc",
            "99999999999999999999999",
        ] {
            assert_eq!(page_total_count(Some(refused)), None, "{refused:?}");
        }
    }

    #[test]
    fn finds_the_next_link_among_others() {
        let header = r#"<https://3.basecampapi.com/999/projects.json?page=1>; rel="prev", <https://3.basecampapi.com/999/projects.json?page=3>; rel="next""#;
        assert_eq!(
            parse_next_link(header).as_deref(),
            Some("https://3.basecampapi.com/999/projects.json?page=3")
        );
        assert_eq!(parse_next_link(r#"</x?page=2>; rel="last""#), None);
        assert_eq!(parse_next_link(""), None);
    }

    #[test]
    fn an_unextractable_next_part_does_not_hide_a_later_one() {
        let header = r#"rel="next", </x?page=2>; rel="next""#;
        assert_eq!(parse_next_link(header).as_deref(), Some("/x?page=2"));
        assert_eq!(extract_angle_bracketed("<> <a>").as_deref(), Some("a"));
        assert_eq!(extract_angle_bracketed("> <a>").as_deref(), Some("a"));
        assert_eq!(extract_angle_bracketed("<<a>").as_deref(), Some("<a"));
        assert_eq!(extract_angle_bracketed("<a"), None);
        assert_eq!(extract_angle_bracketed("<é>").as_deref(), Some("é"));
    }
}
