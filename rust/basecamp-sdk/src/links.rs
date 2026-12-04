//! SPEC §24: server-provided links.
//!
//! Basecamp hands out URLs for acting on a resource — a recording's `bookmark_url`, a
//! notification's `unread_url`, a to-do's `completion_url`. Each kind of link has a typed
//! value ([`BookmarkLink`], [`UnreadLink`], …), read off a model with its accessor
//! (`recording.bookmark_link()`) or built from a string you stored
//! (`BookmarkLink::new(stored)`), and a closed set of generated link siblings — the
//! operation's method with `_by_link` appended — that send that operation to the link.
//!
//! ```rust,no_run
//! # async fn example(account: &basecamp_sdk::AccountClient, stored: String) -> Result<(), basecamp_sdk::Error> {
//! use basecamp_sdk::links::UnreadLink;
//!
//! account.my_notifications().mark_readable_read_by_link(&UnreadLink::new(stored)).await?;
//! # Ok(())
//! # }
//! ```
//!
//! A link of one kind is not accepted where another is expected: the kinds are distinct types.
//!
//! ```rust,compile_fail,E0308
//! # async fn example(account: &basecamp_sdk::AccountClient, stored: String) -> Result<(), basecamp_sdk::Error> {
//! use basecamp_sdk::links::BookmarkLink;
//!
//! account.my_notifications().mark_readable_read_by_link(&BookmarkLink::new(stored)).await?;
//! # Ok(())
//! # }
//! ```
//!
//! Every sibling checks its link first (SPEC §24 Link Validation) and refuses one that is not
//! absolute, not on the client's API origin, not in the client's account, or not ending in its
//! kind's path suffix, with a `usage` error before anything is sent and before any hook
//! fires. A link Basecamp wrote on the app host (`https://3.basecamp.com/…` for an API at
//! `https://3.basecampapi.com`) is sent to the API origin, path kept. A link with userinfo, a
//! query, a fragment, or an empty or dot path segment is refused too.

use url::Url;

use crate::error::Error;
pub use crate::generated::links::*;
use crate::security::{is_same_origin, redact_url};

/// A server-provided link of one kind: what every `<Kind>Link` value is.
pub trait Link {
    /// The link's kind, which fixes the path suffix it must end with.
    const KIND: LinkKind;

    /// The URL, exactly as received.
    fn as_str(&self) -> &str;
}

/// SPEC §24's `validateLink`: the URL a link sibling sends to, or a `usage` error. No message
/// repeats the link's userinfo, query or fragment: at most its origin and path (SPEC §9).
pub(crate) fn validate_link(
    link: &str,
    base_url: &Url,
    account_id: &str,
    path_suffix: &str,
) -> Result<Url, Error> {
    // 1. The string as written, before any parser repairs it.
    let written = written_link(link)?;
    let parsed = Url::parse(link)
        .ok()
        .filter(|url| !url.cannot_be_a_base() && url.host_str().is_some_and(|h| !h.is_empty()))
        .ok_or_else(|| Error::usage("link is not an absolute URL"))?;
    // 2. The one other origin Basecamp itself writes links on: the app host.
    let on_app_host = app_origin(base_url).is_some_and(|app| is_same_origin(&parsed, &app));
    // 3. The API origin; the request goes to it as configured, with the path as written.
    if !on_app_host && !is_same_origin(&parsed, base_url) {
        return Err(Error::usage(format!(
            "link is not on the client's API origin: {}",
            redact_url(&parsed)
        )));
    }
    let mut url = base_url.clone();
    url.set_path(written.path);
    url.set_query(None);
    url.set_fragment(None);
    let shown = redact_url(&url);
    // 4. No empty or dot segment, and no backslash, literal or encoded.
    let segments: Vec<&str> = written.path.split('/').skip(1).collect();
    if segments.iter().any(|segment| !plain_segment(segment)) {
        return Err(Error::usage(format!(
            "link has an empty or dot path segment, or a backslash: {shown}"
        )));
    }
    // 5. The client's account, which never carries an encoded slash.
    let account = crate::client::account_segment(account_id)?;
    let Some((first, rest)) = segments.split_first() else {
        return Err(Error::usage("link names no account"));
    };
    if *first != account || has_encoded_slash(first) {
        return Err(Error::usage(format!(
            "link is for another account than the client's ({account}): {shown}"
        )));
    }
    // 6. The kind's path suffix, after the account segment.
    if !ends_with_suffix(rest, path_suffix) {
        return Err(Error::usage(format!(
            "link does not end in {path_suffix}, so it is not a link of this kind: {shown}"
        )));
    }
    // 7.
    Ok(url)
}

/// What step 1 reads off a link as written.
struct Written<'a> {
    /// Everything from the first `/` after the authority, exactly as written.
    path: &'a str,
}

/// SPEC §24 step 1 on the string, before the parser trims, encodes or reinterprets anything:
/// no character at or below U+0020, U+007F or non-ASCII; a scheme followed by `//`; no `\`,
/// userinfo or non-digit port in the authority; a path that starts with `/`; no query or
/// fragment, empty or not; every `%` followed by two hex digits. Messages name the rule only.
fn written_link(link: &str) -> Result<Written<'_>, Error> {
    if link
        .chars()
        .any(|c| c <= ' ' || c == '\u{7f}' || !c.is_ascii())
    {
        return Err(Error::usage(
            "link holds a space, a control character or a non-ASCII character",
        ));
    }
    let not_absolute = || Error::usage("link is not an absolute URL");
    let (scheme, rest) = link.split_once(':').ok_or_else(not_absolute)?;
    if scheme.is_empty() || !scheme.starts_with(|c: char| c.is_ascii_alphabetic()) {
        return Err(not_absolute());
    }
    let rest = rest.strip_prefix("//").ok_or_else(not_absolute)?;
    let end = rest.find(['/', '?', '#']).unwrap_or(rest.len());
    let (authority, rest) = rest.split_at(end);
    if authority.contains('\\') {
        return Err(Error::usage("link has a backslash before its path"));
    }
    if authority.contains('@') {
        return Err(Error::usage("link carries userinfo"));
    }
    let host_end = if authority.starts_with('[') {
        authority.find(']').map_or(authority.len(), |at| at + 1)
    } else {
        0
    };
    if let Some(port) = authority[host_end..].split_once(':').map(|(_, port)| port)
        && (port.is_empty() || !port.bytes().all(|b| b.is_ascii_digit()))
    {
        return Err(Error::usage("link names a port that is not plain digits"));
    }
    match rest.find(['?', '#']) {
        Some(at) if rest.as_bytes()[at] == b'?' => {
            return Err(Error::usage("link carries a query"));
        }
        Some(_) => return Err(Error::usage("link carries a fragment")),
        None => {}
    }
    if !rest.starts_with('/') {
        return Err(Error::usage("link names no account"));
    }
    let bytes = rest.as_bytes();
    let bad_escape = bytes.iter().enumerate().any(|(at, b)| {
        *b == b'%'
            && !(bytes.get(at + 1).is_some_and(u8::is_ascii_hexdigit)
                && bytes.get(at + 2).is_some_and(u8::is_ascii_hexdigit))
    });
    if bad_escape {
        return Err(Error::usage("link has a % not followed by two hex digits"));
    }
    Ok(Written { path: rest })
}

/// SPEC §24 step 4 for one segment: not empty, not `.` or `..` in any case or
/// percent-encoding, and no `\`, literal or encoded. An encoded `/` is judged in step 6.
fn plain_segment(segment: &str) -> bool {
    let lower = segment.to_ascii_lowercase();
    !segment.is_empty() && !is_dot(&lower) && !segment.contains('\\') && !lower.contains("%5c")
}

/// Whether a lower-cased segment or part is `.` or `..`, written or as `%2e`.
fn is_dot(lower: &str) -> bool {
    let decoded = lower.replace("%2e", ".");
    decoded == "." || decoded == ".."
}

/// SPEC §24's `appOrigin`: `https://<label>.basecamp.com` for an API at
/// `<label>.basecampapi.com`, and nothing for any other base URL.
pub(crate) fn app_origin(base_url: &Url) -> Option<Url> {
    let host = base_url.host_str()?;
    let label = host.strip_suffix(".basecampapi.com")?;
    if label.is_empty() || label.contains('.') {
        return None;
    }
    Url::parse(&format!("https://{label}.basecamp.com")).ok()
}

/// Whether a segment carries an encoded `/`, which only a last-segment `*` may (SPEC §24 step 6).
fn has_encoded_slash(segment: &str) -> bool {
    segment.to_ascii_lowercase().contains("%2f")
}

/// SPEC §24 step 6: whether the path, after its account segment, ends with the suffix's
/// segments. The last segment loses at most one `.json`; `*` matches one segment whose stem is
/// neither empty nor `.json`. An encoded `/` is allowed only inside a `*` that is the suffix's
/// last segment (an sgid), and even there no part between encoded slashes is empty or a dot.
fn ends_with_suffix(segments: &[&str], path_suffix: &str) -> bool {
    let expected: Vec<&str> = path_suffix.split('/').collect();
    if segments.len() < expected.len() {
        return false;
    }
    let (before, tail) = segments.split_at(segments.len() - expected.len());
    if before.iter().any(|segment| has_encoded_slash(segment)) {
        return false;
    }
    let last = tail.len() - 1;
    tail.iter()
        .zip(&expected)
        .enumerate()
        .all(|(index, (segment, pattern))| {
            let stem = if index == last {
                segment.strip_suffix(".json").unwrap_or(segment)
            } else {
                segment
            };
            match *pattern {
                "*" if index == last && has_encoded_slash(stem) => sgid_parts_are_plain(stem),
                "*" => !has_encoded_slash(segment) && !stem.is_empty() && stem != ".json",
                literal => !has_encoded_slash(segment) && stem == literal,
            }
        })
}

/// The parts of an sgid between its encoded slashes: none empty, none a dot segment.
fn sgid_parts_are_plain(stem: &str) -> bool {
    let lower = stem.to_ascii_lowercase();
    lower
        .split("%2f")
        .all(|part| !part.is_empty() && !is_dot(part))
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::error::ErrorCode;

    const BOOKMARK: &str = "my/bookmarks/*";

    fn base() -> Url {
        Url::parse("https://3.basecampapi.com").unwrap()
    }

    fn check(link: &str, suffix: &str) -> Result<String, Error> {
        validate_link(link, &base(), "999", suffix).map(|url| url.to_string())
    }

    fn refused(link: &str, suffix: &str) {
        let error = check(link, suffix).expect_err(link);
        assert_eq!(error.code(), ErrorCode::Usage, "{link}: {error}");
    }

    #[test]
    fn a_link_on_the_api_origin_in_the_account_is_sent_as_given() {
        let link = "https://3.basecampapi.com/999/my/bookmarks/BAh7--0a1b.json";
        assert_eq!(check(link, BOOKMARK).unwrap(), link);
    }

    #[test]
    fn a_relative_or_hostless_link_is_refused() {
        refused("/999/my/bookmarks/x.json", BOOKMARK);
        refused("999/my/bookmarks/x.json", BOOKMARK);
        refused("", BOOKMARK);
        refused("mailto:someone@example.com", BOOKMARK);
        refused("https:///999/my/bookmarks/x.json", "x");
    }

    #[test]
    fn a_link_on_another_origin_is_refused() {
        refused("https://evil.example.com/999/my/bookmarks/x.json", BOOKMARK);
        refused(
            "https://3.basecampapi.com:8443/999/my/bookmarks/x.json",
            BOOKMARK,
        );
        refused(
            "https://4.basecampapi.com/999/my/bookmarks/x.json",
            BOOKMARK,
        );
    }

    #[test]
    fn an_http_downgrade_is_refused() {
        refused("http://3.basecampapi.com/999/my/bookmarks/x.json", BOOKMARK);
    }

    #[test]
    fn a_link_for_another_account_is_refused() {
        refused(
            "https://3.basecampapi.com/1234/my/bookmarks/x.json",
            BOOKMARK,
        );
        refused(
            "https://3.basecampapi.com/9990/my/bookmarks/x.json",
            BOOKMARK,
        );
        refused("https://3.basecampapi.com/my/bookmarks/x.json", BOOKMARK);
        refused("https://3.basecampapi.com/", BOOKMARK);
    }

    #[test]
    fn a_link_of_another_kind_is_refused() {
        refused(
            "https://3.basecampapi.com/999/my/bookmarks/x.json",
            "my/unreads/*",
        );
        refused(
            "https://3.basecampapi.com/999/todos/5/completion.json",
            "subtasks/*/completion",
        );
        refused(
            "https://3.basecampapi.com/999/recordings/5/subscription.json",
            "bubble_up",
        );
        refused(
            "https://3.basecampapi.com/999/recordings/5/subscriptions.json",
            "subscription",
        );
        refused(
            "https://3.basecampapi.com/999/recordings/5/subscription.xml",
            "subscription",
        );
    }

    #[test]
    fn a_star_matches_exactly_one_non_empty_segment() {
        let suffix = "todos/*/completion";
        check(
            "https://3.basecampapi.com/999/todos/5/completion.json",
            suffix,
        )
        .unwrap();
        check(
            "https://3.basecampapi.com/999/buckets/1/todos/5/completion",
            suffix,
        )
        .unwrap();
        refused(
            "https://3.basecampapi.com/999/todos/completion.json",
            suffix,
        );
        refused(
            "https://3.basecampapi.com/999/todos/5/6/completion.json",
            suffix,
        );
        refused(
            "https://3.basecampapi.com/999/todos//completion.json",
            suffix,
        );
        refused("https://3.basecampapi.com/999/my/bookmarks/", BOOKMARK);
        // The account segment is not part of the suffix: `*` cannot match it.
        refused("https://3.basecampapi.com/999/completion", "*/completion");
    }

    #[test]
    fn json_is_optional_on_the_last_segment_only() {
        check(
            "https://3.basecampapi.com/999/recordings/5/subscription",
            "subscription",
        )
        .unwrap();
        check(
            "https://3.basecampapi.com/999/recordings/5/subscription.json",
            "subscription",
        )
        .unwrap();
        check("https://3.basecampapi.com/999/my/bookmarks/x", BOOKMARK).unwrap();
        refused(
            "https://3.basecampapi.com/999/todos/5/completion.json.json",
            "todos/*/completion",
        );
        refused(
            "https://3.basecampapi.com/999/my.json/bookmarks/x",
            BOOKMARK,
        );
        // A last segment that is nothing but the extension leaves `*` nothing to match.
        refused("https://3.basecampapi.com/999/my/bookmarks/.json", BOOKMARK);
        // Nor anywhere else: `*` never matches a segment that is `.json` alone.
        refused(
            "https://3.basecampapi.com/999/todos/.json/completion.json",
            "todos/*/completion",
        );
        check(
            "https://3.basecampapi.com/999/todos/x.json/completion.json",
            "todos/*/completion",
        )
        .unwrap();
        refused(
            "https://3.basecampapi.com/999/recordings/5/subscription/",
            "subscription",
        );
    }

    #[test]
    fn userinfo_a_query_or_a_fragment_is_refused() {
        refused(
            "https://3.basecampapi.com/999/recordings/5/subscription.json?a=1",
            "subscription",
        );
        refused(
            "https://3.basecampapi.com/999/recordings/5/subscription.json?",
            "subscription",
        );
        refused(
            "https://3.basecampapi.com/999/recordings/5/subscription.json#top",
            "subscription",
        );
        refused(
            "https://3.basecampapi.com/999/recordings/5/subscription.json#",
            "subscription",
        );
        refused(
            "https://me@3.basecampapi.com/999/recordings/5/subscription.json",
            "subscription",
        );
        refused(
            "https://me:secret@3.basecampapi.com/999/recordings/5/subscription.json",
            "subscription",
        );
        refused(
            "https://3.basecamp.com/999/recordings/5/subscription?x=1",
            "subscription",
        );
        // Empty ones too, which the parser would drop: judged on the link as written.
        refused(
            "https://@3.basecampapi.com/999/recordings/5/subscription.json",
            "subscription",
        );
        refused(
            "https://:@3.basecampapi.com/999/recordings/5/subscription.json",
            "subscription",
        );
        refused(
            "https://3.basecampapi.com/999/recordings/5/subscription.json?#",
            "subscription",
        );
    }

    #[test]
    fn a_link_on_the_app_host_is_rewritten_to_the_api_origin() {
        assert_eq!(
            check(
                "https://3.basecamp.com/999/buckets/5/recordings/42/subscription",
                "subscription"
            )
            .unwrap(),
            "https://3.basecampapi.com/999/buckets/5/recordings/42/subscription"
        );
        assert_eq!(
            check(
                "https://3.BASECAMP.com:443/999/my/bookmarks/BAh7--0a1b",
                BOOKMARK
            )
            .unwrap(),
            "https://3.basecampapi.com/999/my/bookmarks/BAh7--0a1b"
        );
        // Only the app origin derived from the base URL is rewritten.
        refused("https://evil.basecamp.com/999/my/bookmarks/x", BOOKMARK);
        refused("https://4.basecamp.com/999/my/bookmarks/x", BOOKMARK);
        refused("http://3.basecamp.com/999/my/bookmarks/x", BOOKMARK);
        refused("https://3.basecamp.com:8443/999/my/bookmarks/x", BOOKMARK);
        // The rewrite does not excuse the account or the suffix.
        refused("https://3.basecamp.com/1234/my/bookmarks/x", BOOKMARK);
        refused("https://3.basecamp.com/999/my/unreads/x", BOOKMARK);
    }

    #[test]
    fn the_app_origin_follows_the_base_url() {
        assert_eq!(
            app_origin(&base()).map(|url| url.to_string()),
            Some("https://3.basecamp.com/".to_string())
        );
        assert_eq!(
            app_origin(&Url::parse("https://12.basecampapi.com:8443/api").unwrap())
                .map(|url| url.to_string()),
            Some("https://12.basecamp.com/".to_string())
        );
        assert_eq!(
            app_origin(&Url::parse("http://localhost:3000").unwrap()),
            None
        );
        assert_eq!(
            app_origin(&Url::parse("https://basecampapi.com").unwrap()),
            None
        );
        assert_eq!(
            app_origin(&Url::parse("https://a.b.basecampapi.com").unwrap()),
            None
        );
        assert_eq!(
            app_origin(&Url::parse("https://3.basecampapi.com.evil.com").unwrap()),
            None
        );
    }

    #[test]
    fn a_localhost_base_has_no_app_origin_to_rewrite() {
        let local = Url::parse("http://localhost:3000").unwrap();
        let link = "http://localhost:3000/999/my/bookmarks/x.json";
        assert_eq!(
            validate_link(link, &local, "999", BOOKMARK)
                .unwrap()
                .as_str(),
            link
        );
        let error = validate_link(
            "https://3.basecamp.com/999/my/bookmarks/x",
            &local,
            "999",
            BOOKMARK,
        )
        .unwrap_err();
        assert_eq!(error.code(), ErrorCode::Usage);
    }

    #[test]
    fn empty_dot_backslash_and_misplaced_slash_segments_are_refused_as_written() {
        // The parser would resolve these before the account check could see them, so they
        // are read off the link as written.
        for link in [
            "https://3.basecampapi.com/999/../1234/my/bookmarks/x.json",
            "https://3.basecampapi.com/1234/../999/my/bookmarks/x.json",
            "https://3.basecampapi.com/1234/%2e%2e/999/my/bookmarks/x.json",
            "https://3.basecampapi.com/1234/%2E%2E/999/my/bookmarks/x.json",
            "https://3.basecampapi.com/1234/.%2E/999/my/bookmarks/x.json",
            "https://3.basecampapi.com/999/./my/bookmarks/x.json",
            "https://3.basecampapi.com/999/%2e/my/bookmarks/x.json",
            "https://3.basecampapi.com/999/my//bookmarks/x.json",
            "https://3.basecampapi.com//999/my/bookmarks/x.json",
            "https://3.basecampapi.com/999/my/bookmarks/x.json/",
            "https://3.basecampapi.com/1234\\..\\999/my/bookmarks/x.json",
            "https://3.basecampapi.com/999/my/bookmarks/x\\y",
            "https://3.basecampapi.com/1234/.\t./999/my/bookmarks/x.json",
            "https://3.basecamp.com/1234/%2e%2e/999/my/bookmarks/x.json",
            "https://3.basecampapi.com/999/my/bookmarks/AB%5Ccd",
            "https://3.basecampapi.com/999/my/bookmarks/AB%5ccd--12.json",
        ] {
            refused(link, BOOKMARK);
        }
        // An encoded slash only inside the segment `*` matches: a Base64 sgid carries one.
        refused(
            "https://3.basecampapi.com/999/buckets/5%2F6/recordings/42/subscription",
            "subscription",
        );
        refused("https://3.basecampapi.com/999%2F1/my/bookmarks/x", BOOKMARK);
        refused("https://3.basecampapi.com/999/my%2fx/bookmarks/x", BOOKMARK);
        refused("https://3.basecampapi.com/999/my/bookmarks%2F/x", BOOKMARK);
        refused(
            "https://3.basecampapi.com/999/todos/1/completion%2F.json",
            "todos/*/completion",
        );
        // A mid-suffix `*` is an id, never an sgid: no encoded slash there.
        refused(
            "https://3.basecampapi.com/999/todos/1%2F2/completion.json",
            "todos/*/completion",
        );
        check(
            "https://3.basecampapi.com/999/my/bookmarks/AB%2Fcd--1.json",
            BOOKMARK,
        )
        .unwrap();
        for (link, suffix) in [
            (
                "https://3.basecampapi.com/999/my/unreads/AB%2Fcd%2Bef--12.json",
                "my/unreads/*",
            ),
            (
                "https://3.basecampapi.com/999/my/bookmarks/AB%2fcd--12",
                BOOKMARK,
            ),
        ] {
            assert_eq!(check(link, suffix).unwrap(), link, "{link}");
        }
        assert_eq!(
            check(
                "https://3.basecamp.com/999/my/unreads/AB%2Fcd%2Bef--12.json",
                "my/unreads/*"
            )
            .unwrap(),
            "https://3.basecampapi.com/999/my/unreads/AB%2Fcd%2Bef--12.json"
        );
        // A dot inside a segment is not a dot segment.
        check("https://3.basecampapi.com/999/my/bookmarks/..x", BOOKMARK).unwrap();
        check(
            "https://3.basecampapi.com/999/my/bookmarks/a.b.json",
            BOOKMARK,
        )
        .unwrap();
    }

    #[test]
    fn the_account_segment_is_compared_encoded() {
        let url = validate_link(
            "https://3.basecampapi.com/a%20b/stars.json",
            &base(),
            "a b",
            "stars",
        )
        .unwrap();
        assert_eq!(url.path(), "/a%20b/stars.json");
    }

    #[test]
    fn whitespace_controls_and_non_ascii_are_refused_not_repaired() {
        for link in [
            " https://3.basecampapi.com/999/my/bookmarks/x.json",
            "https://3.basecampapi.com/999/my/bookmarks/x.json ",
            "https://3.basecampapi.com/999/my/bookmarks/x.json\n",
            "\thttps://3.basecampapi.com/999/my/bookmarks/x.json",
            "https://3.basecampapi.com/999/my/book\tmarks/x.json",
            "https://3.basecampapi.com/999/my/bookmarks/x\r.json",
            "https://3.basecampapi.com/999/my/bookmarks/a b.json",
            "https://3.basecampapi.com/999/my/bookmarks/x\u{0}.json",
            "https://3.basecampapi.com/999/my/bookmarks/x\u{7f}.json",
            "https://3.basecampapi.com/999/my/bookmarks/caf\u{e9}.json",
            "https://3.basecampapi\u{2024}com/999/my/bookmarks/x.json",
        ] {
            refused(link, BOOKMARK);
        }
    }

    #[test]
    fn a_backslash_before_the_path_is_refused() {
        // The parser reads it as \`/\`, so "\\1234/999/…" would be sent to account 1234.
        for link in [
            "https://3.basecampapi.com\\1234/999/my/bookmarks/x.json",
            "https://3.basecamp.com\\1234/999/my/bookmarks/x.json",
            "https://3.basecampapi.com\\999/my/bookmarks/x.json",
            "https:\\\\3.basecampapi.com/999/my/bookmarks/x.json",
        ] {
            refused(link, BOOKMARK);
        }
    }

    #[test]
    fn a_malformed_percent_escape_is_refused() {
        for link in [
            "https://3.basecampapi.com/999/my/bookmarks/x%zz.json",
            "https://3.basecampapi.com/999/my/bookmarks/x%2.json",
            "https://3.basecampapi.com/999/my/bookmarks/x%",
            "https://3.basecampapi.com/999/my/bookmarks/%G1x",
        ] {
            refused(link, BOOKMARK);
        }
        check(
            "https://3.basecampapi.com/999/my/bookmarks/x%2Bb.json",
            BOOKMARK,
        )
        .unwrap();
    }

    #[test]
    fn a_port_must_be_plain_digits_naming_the_base_port() {
        for link in [
            "https://3.basecampapi.com:+443/999/my/bookmarks/x.json",
            "https://3.basecampapi.com:/999/my/bookmarks/x.json",
            "https://3.basecampapi.com:0/999/my/bookmarks/x.json",
            "https://3.basecampapi.com:44a/999/my/bookmarks/x.json",
            "https://3.basecamp.com:/999/my/bookmarks/x.json",
        ] {
            refused(link, BOOKMARK);
        }
        assert_eq!(
            check(
                "https://3.basecampapi.com:443/999/my/bookmarks/x.json",
                BOOKMARK
            )
            .unwrap(),
            "https://3.basecampapi.com/999/my/bookmarks/x.json"
        );
    }

    #[test]
    fn the_request_goes_to_the_configured_origin_with_the_path_as_written() {
        assert_eq!(
            check(
                "HTTPS://3.BasecampAPI.com/999/my/bookmarks/AB%2fcd.json",
                BOOKMARK
            )
            .unwrap(),
            "https://3.basecampapi.com/999/my/bookmarks/AB%2fcd.json"
        );
    }

    #[test]
    fn parts_of_an_sgid_between_encoded_slashes_are_neither_empty_nor_dots() {
        for link in [
            "https://3.basecampapi.com/999/my/bookmarks/AB%2F%2Fcd",
            "https://3.basecampapi.com/999/my/bookmarks/%2Fcd",
            "https://3.basecampapi.com/999/my/bookmarks/AB%2F",
            "https://3.basecampapi.com/999/my/bookmarks/AB%2F.json",
            "https://3.basecampapi.com/999/my/bookmarks/AB%2F..%2Fcd",
            "https://3.basecampapi.com/999/my/bookmarks/AB%2f%2e%2Fcd",
            "https://3.basecampapi.com/999/my/bookmarks/..%2F..%2F1234",
            "https://3.basecampapi.com/999/my/bookmarks/AB%2F.%2E",
        ] {
            refused(link, BOOKMARK);
        }
        check(
            "https://3.basecampapi.com/999/my/bookmarks/A%2FB%2fC--1.json",
            BOOKMARK,
        )
        .unwrap();
    }

    #[test]
    fn a_doubled_extension_leaves_the_wildcard_nothing() {
        refused(
            "https://3.basecampapi.com/999/my/bookmarks/.json.json",
            BOOKMARK,
        );
        refused(
            "https://3.basecampapi.com/999/todos/.json/completion.json",
            "todos/*/completion",
        );
        check(
            "https://3.basecampapi.com/999/my/bookmarks/x.json.json",
            BOOKMARK,
        )
        .unwrap();
    }

    #[test]
    fn an_account_id_holding_a_slash_cannot_match_an_encoded_account_segment() {
        let error = validate_link(
            "https://3.basecampapi.com/999%2F1/my/bookmarks/x",
            &base(),
            "999/1",
            BOOKMARK,
        )
        .unwrap_err();
        assert_eq!(error.code(), ErrorCode::Usage);
    }

    #[test]
    fn a_fragment_is_reported_as_a_fragment() {
        let error = check(
            "https://3.basecampapi.com/999/my/bookmarks/x.json#top",
            BOOKMARK,
        )
        .unwrap_err();
        assert!(error.message().contains("fragment"), "{error}");
        let error = check(
            "https://3.basecampapi.com/999/my/bookmarks/x.json?a",
            BOOKMARK,
        )
        .unwrap_err();
        assert!(error.message().contains("query"), "{error}");
    }

    #[test]
    fn a_refusal_never_repeats_userinfo_a_query_or_a_fragment() {
        for link in [
            "https://user:s3cr3t@3.basecampapi.com/999/my/bookmarks/x.json",
            "https://s3cr3t@3.basecampapi.com/999/my/bookmarks/x.json",
            "https://3.basecampapi.com/999/my/bookmarks/x.json?token=s3cr3t",
            "https://3.basecampapi.com/999/my/bookmarks/x.json#s3cr3t",
            "https://evil.example.com/999/my/bookmarks/x.json?token=s3cr3t",
            "https://user:s3cr3t@evil.example.com/1234/x?s3cr3t#s3cr3t",
            " https://user:s3cr3t@3.basecampapi.com/999/my/bookmarks/x.json",
            "https://user:s3cr3t@3.basecampapi.com\\1234/999/my/bookmarks/x.json",
            "https://3.basecampapi.com/999/my/bookmarks/x%zz.json?token=s3cr3t",
        ] {
            let error = check(link, BOOKMARK).expect_err(link);
            assert_eq!(error.code(), ErrorCode::Usage, "{link}");
            assert!(
                !format!("{error} {error:?}").contains("s3cr3t"),
                "{link}: {error:?}"
            );
        }
    }
}
