//! SPEC §13 "Read-Your-Writes Tokens" and "Idempotency Keys": the per-client state a write
//! leaves for the calls after it.
//!
//! A write's response may carry `Fresh-After: <token>`; the client keeps it in its jar for
//! 15 s and sends the live tokens on every read it makes, so the server can answer the
//! read from a replica that has applied the write (or say it could not, with
//! `Freshness`). Against a server that sends no tokens nothing here changes a request.
//!
//! A create (a POST the model does not mark idempotent) carries an `Idempotency-Key`, and
//! is retried only once a response has confirmed that the server honours the key for that
//! operation. Against a server that ignores the header, the header is the only change.

use std::collections::{HashSet, VecDeque};
use std::fmt::{self, Write as _};
use std::sync::{Arc, Mutex, PoisonError};
use std::time::{Duration, Instant};

use crate::error::Error;
use crate::http::{HeaderMap, HeaderValue};

/// How long a captured token stays live in the jar (`FRESH_AFTER_TTL`).
pub const FRESH_AFTER_TTL: Duration = Duration::from_secs(15);
/// The jar's capacity, and the most tokens a read's `Fresh-After` carries
/// (`FRESH_AFTER_MAX_TOKENS`).
pub const FRESH_AFTER_MAX_TOKENS: usize = 4;
/// The longest token the SDK captures or absorbs, in characters
/// (`FRESH_AFTER_MAX_TOKEN_LENGTH`).
pub const FRESH_AFTER_MAX_TOKEN_LENGTH: usize = 512;
/// The longest request `Fresh-After` the SDK sends, in bytes; the oldest tokens are left
/// off until it fits (`FRESH_AFTER_MAX_HEADER_BYTES`).
pub const FRESH_AFTER_MAX_HEADER_BYTES: usize = 2048;

pub(crate) const FRESH_AFTER: &str = "fresh-after";
pub(crate) const FRESHNESS: &str = "freshness";
pub(crate) const IDEMPOTENCY_KEY: &str = "idempotency-key";
pub(crate) const IDEMPOTENCY_KEY_HONORED: &str = "idempotency-key-honored";

/// A call's freshness mode (SPEC §13 "Read-Your-Writes Tokens"), set with
/// [`RequestOptions::freshness`](crate::RequestOptions::freshness).
#[derive(Debug, Clone, Copy, Default, PartialEq, Eq, Hash)]
#[non_exhaustive]
pub enum FreshnessMode {
    /// The default: the jar's live tokens are attached to every read, and the response's
    /// `Freshness` changes nothing about the call.
    #[default]
    Automatic,
    /// Tokens are attached, and a GET or HEAD whose response maps to success fails with
    /// [`ErrorCode::NotConfirmed`](crate::ErrorCode::NotConfirmed) unless the response
    /// carries `Freshness: fresh`. For a walk, every page must be fresh. A cache-only read
    /// (a caller `Cache-Control: only-if-cached`) always fails, since a store cannot
    /// confirm anything. Ignored on any other method. Against a server that sends no
    /// tokens it always fails: it is opt-in for that reason.
    Require,
    /// No tokens are attached; tokens a response carries are still captured. For a
    /// background poller that does not need its reads confirmed.
    Omit,
}

/// What a response's `Freshness` said about the tokens its request carried: what a
/// [`ErrorCode::NotConfirmed`](crate::ErrorCode::NotConfirmed) error reports.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
#[non_exhaustive]
pub enum Freshness {
    /// What the server read reflects every write the tokens it could read name.
    Fresh,
    /// It does not.
    Stale,
    /// The server could read none of the tokens (expired, unreadable, another app's).
    Invalid,
    /// No answer: no `Freshness` header, a value the SDK does not know, a cache-only read,
    /// or a server from before tokens existed.
    Unknown,
}

impl Freshness {
    /// The value as the wire and every SDK spell it: `fresh`, `stale`, `invalid`,
    /// `unknown`.
    pub fn as_str(&self) -> &'static str {
        match self {
            Freshness::Fresh => "fresh",
            Freshness::Stale => "stale",
            Freshness::Invalid => "invalid",
            Freshness::Unknown => "unknown",
        }
    }

    /// A response's `Freshness`, compared case-sensitively; anything but exactly one of
    /// the three known values is unknown.
    pub(crate) fn of(headers: &HeaderMap) -> Freshness {
        let mut values = headers.get_all(FRESHNESS).iter();
        match (values.next(), values.next()) {
            (Some(value), None) => match value.as_bytes() {
                b"fresh" => Freshness::Fresh,
                b"stale" => Freshness::Stale,
                b"invalid" => Freshness::Invalid,
                _ => Freshness::Unknown,
            },
            _ => Freshness::Unknown,
        }
    }
}

impl fmt::Display for Freshness {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(self.as_str())
    }
}

/// The clock the jar ages its entries by: monotonic, and replaceable in this crate's own
/// tests.
pub(crate) type Clock = Arc<dyn Fn() -> Instant + Send + Sync>;

/// One client's read-your-writes tokens (SPEC §13 "The jar"), shared by every
/// [`AccountClient`](crate::AccountClient) derived from it. Reach it with
/// [`Client::fresh_after`](crate::Client::fresh_after), to carry a token to or from
/// traffic the SDK does not send.
///
/// It holds at most [`FRESH_AFTER_MAX_TOKENS`] tokens, each live for [`FRESH_AFTER_TTL`]
/// after it arrived, in memory only. It is safe to use from concurrent calls.
pub struct FreshAfterJar {
    state: Mutex<JarState>,
    clock: Clock,
}

#[derive(Default)]
struct JarState {
    /// Held entries, lowest `index` first: the order they arrived in.
    entries: VecDeque<Entry>,
    /// How many tokens the jar has ever received: the next entry's `index`.
    received: u64,
}

struct Entry {
    token: String,
    received_at: Instant,
    index: u64,
}

/// What a read carried: the request's `Fresh-After` and the entries it named.
pub(crate) struct Attached {
    pub(crate) header: HeaderValue,
    pub(crate) indices: Vec<u64>,
}

impl FreshAfterJar {
    pub(crate) fn new() -> FreshAfterJar {
        FreshAfterJar::with_clock(Arc::new(Instant::now))
    }

    pub(crate) fn with_clock(clock: Clock) -> FreshAfterJar {
        FreshAfterJar {
            state: Mutex::new(JarState::default()),
            clock,
        }
    }

    fn state(&self) -> std::sync::MutexGuard<'_, JarState> {
        // Nothing under the lock can panic halfway through a change that matters: a
        // poisoned jar is still a jar.
        self.state.lock().unwrap_or_else(PoisonError::into_inner)
    }

    /// The live tokens, oldest first.
    pub fn tokens(&self) -> Vec<String> {
        let now = (self.clock)();
        let mut state = self.state();
        state.expire(now);
        state
            .entries
            .iter()
            .map(|entry| entry.token.clone())
            .collect()
    }

    /// Adds a token received elsewhere (an app's own networking, a `WebView`, another
    /// process) as if it arrived now. It supersedes nothing, since nothing says what it
    /// covers. A value outside the token grammar (1 to 512 characters of
    /// `[A-Za-z0-9._-]`) is refused with `usage`.
    pub fn absorb(&self, token: impl AsRef<str>) -> Result<(), Error> {
        let token = token.as_ref();
        if !is_token(token.as_bytes()) {
            return Err(Error::usage(
                "a Fresh-After token is 1 to 512 characters of A-Z, a-z, 0-9, '.', '_' and '-'",
            ));
        }
        let now = (self.clock)();
        let mut state = self.state();
        state.expire(now);
        state.add(token.to_string(), now);
        Ok(())
    }

    /// Drops every entry.
    pub fn clear(&self) {
        self.state().entries.clear();
    }

    /// How many tokens the jar has received: what a request remembers from when it was
    /// built, for the supersession rule.
    pub(crate) fn received(&self) -> u64 {
        self.state().received
    }

    /// The request `Fresh-After` for the live entries, oldest first, joined by `", "`, the
    /// oldest left off until it fits in [`FRESH_AFTER_MAX_HEADER_BYTES`]; `None` when no
    /// entry is live.
    pub(crate) fn attach(&self) -> Option<Attached> {
        let now = (self.clock)();
        let mut state = self.state();
        state.expire(now);
        let mut kept: Vec<&Entry> = Vec::new();
        let mut length = 0;
        for entry in state.entries.iter().rev() {
            let added = entry.token.len() + if kept.is_empty() { 0 } else { 2 };
            if length + added > FRESH_AFTER_MAX_HEADER_BYTES {
                break;
            }
            length += added;
            kept.push(entry);
        }
        kept.reverse();
        let joined = kept
            .iter()
            .map(|entry| entry.token.as_str())
            .collect::<Vec<_>>()
            .join(", ");
        let header = HeaderValue::from_str(&joined).ok()?;
        (!kept.is_empty()).then(|| Attached {
            header,
            indices: kept.iter().map(|entry| entry.index).collect(),
        })
    }

    /// SPEC §13 "Capture": `token` answered a request built when the jar had received
    /// `started_with` tokens.
    pub(crate) fn capture(&self, token: &str, started_with: u64) {
        let now = (self.clock)();
        let mut state = self.state();
        state.expire(now);
        state
            .entries
            .retain(|entry| entry.index >= started_with && entry.token != token);
        state.add(token.to_string(), now);
    }

    /// A response to a request built when the jar had received `started_with` tokens and
    /// carrying the entries `carried`: an `invalid` answer drops those, and the token it
    /// earned, if any, is captured.
    pub(crate) fn record(&self, started_with: u64, carried: &[u64], headers: &HeaderMap) {
        if !carried.is_empty() && Freshness::of(headers) == Freshness::Invalid {
            self.drop_carried(carried);
        }
        if let Some(token) = response_token(headers) {
            self.capture(token, started_with);
        }
    }

    /// The request headers a read carries (SPEC §13 "Attach"): `Fresh-After` and
    /// `Cache-Control: no-cache` when a token is live, set only where the request has no
    /// `Cache-Control` of its own. Answers the entries carried.
    pub(crate) fn attach_to(&self, headers: &mut HeaderMap) -> Vec<u64> {
        match self.attach() {
            Some(attached) => {
                headers.insert(FRESH_AFTER, attached.header);
                headers
                    .entry(crate::http::header::CACHE_CONTROL)
                    .or_insert(HeaderValue::from_static("no-cache"));
                attached.indices
            }
            None => Vec::new(),
        }
    }

    /// `Freshness: invalid`: the server could use none of the tokens the request carried.
    pub(crate) fn drop_carried(&self, indices: &[u64]) {
        self.state()
            .entries
            .retain(|entry| !indices.contains(&entry.index));
    }
}

impl JarState {
    fn expire(&mut self, now: Instant) {
        self.entries
            .retain(|entry| now.saturating_duration_since(entry.received_at) < FRESH_AFTER_TTL);
    }

    fn add(&mut self, token: String, now: Instant) {
        self.entries.retain(|entry| entry.token != token);
        self.entries.push_back(Entry {
            token,
            received_at: now,
            index: self.received,
        });
        self.received += 1;
        while self.entries.len() > FRESH_AFTER_MAX_TOKENS {
            self.entries.pop_front();
        }
    }
}

/// Names how many tokens it holds, never the tokens.
impl fmt::Debug for FreshAfterJar {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.debug_struct("FreshAfterJar")
            .field("entries", &self.state().entries.len())
            .finish_non_exhaustive()
    }
}

/// The token grammar: 1 to [`FRESH_AFTER_MAX_TOKEN_LENGTH`] characters of
/// `[A-Za-z0-9._-]`.
fn is_token(value: &[u8]) -> bool {
    !value.is_empty()
        && value.len() <= FRESH_AFTER_MAX_TOKEN_LENGTH
        && value
            .iter()
            .all(|byte| byte.is_ascii_alphanumeric() || matches!(byte, b'.' | b'_' | b'-'))
}

/// A response's `Fresh-After`, when it is exactly one value in the token grammar; anything
/// else (a list, a parameter, an empty or over-long value, two lines) is ignored.
pub(crate) fn response_token(headers: &HeaderMap) -> Option<&str> {
    let mut values = headers.get_all(FRESH_AFTER).iter();
    match (values.next(), values.next()) {
        (Some(value), None) if is_token(value.as_bytes()) => value.to_str().ok(),
        _ => None,
    }
}

/// The operations a response confirmed honour `Idempotency-Key` (SPEC §13
/// "Confirmation"), for one client's lifetime.
#[derive(Default)]
pub(crate) struct Confirmed(Mutex<HashSet<&'static str>>);

impl Confirmed {
    pub(crate) fn contains(&self, operation: &str) -> bool {
        self.0
            .lock()
            .unwrap_or_else(PoisonError::into_inner)
            .contains(operation)
    }

    pub(crate) fn insert(&self, operation: &'static str) {
        self.0
            .lock()
            .unwrap_or_else(PoisonError::into_inner)
            .insert(operation);
    }
}

/// Whether a response to a request keyed with `sent` confirms the key: it echoes the
/// value verbatim, or carries `Idempotency-Key-Honored: ?1`. Any other value of either,
/// or neither, confirms nothing.
pub(crate) fn confirms(sent: &HeaderValue, headers: &HeaderMap) -> bool {
    let exactly_one = |name: &str| {
        let mut values = headers.get_all(name).iter();
        match (values.next(), values.next()) {
            (Some(value), None) => Some(value),
            _ => None,
        }
    };
    exactly_one(IDEMPOTENCY_KEY).is_some_and(|echo| echo.as_bytes() == sent.as_bytes())
        || exactly_one(IDEMPOTENCY_KEY_HONORED).is_some_and(|honored| honored.as_bytes() == b"?1")
}

/// The longest caller key a header carries: 255 characters between a pair of quotes.
pub(crate) const MAX_IDEMPOTENCY_KEY_LENGTH: usize = 257;

/// Whether a header can carry a caller's `Idempotency-Key` as a key (SPEC §13 "The key."):
/// 1 to 257 characters, all from `0x20`–`0x7E`. Bare or quoted, it is sent as given; the
/// SDK neither quotes nor unquotes it.
pub(crate) fn is_idempotency_key(value: &[u8]) -> bool {
    (1..=MAX_IDEMPOTENCY_KEY_LENGTH).contains(&value.len())
        && value.iter().all(|byte| (0x20..=0x7E).contains(byte))
}

/// A new key: a lowercase random (version 4) UUID as a structured-field string, between
/// double quotes.
pub(crate) fn mint_idempotency_key() -> HeaderValue {
    let mut bytes: [u8; 16] = rand::random();
    bytes[6] = (bytes[6] & 0x0F) | 0x40;
    bytes[8] = (bytes[8] & 0x3F) | 0x80;
    let hex = bytes
        .iter()
        .fold(String::with_capacity(32), |mut hex, byte| {
            let _ = write!(hex, "{byte:02x}");
            hex
        });
    let key = format!(
        "\"{}-{}-{}-{}-{}\"",
        &hex[0..8],
        &hex[8..12],
        &hex[12..16],
        &hex[16..20],
        &hex[20..32]
    );
    HeaderValue::from_str(&key).unwrap_or_else(|_| HeaderValue::from_static("\"\""))
}

#[cfg(test)]
pub(crate) mod tests_support {
    #![allow(clippy::unwrap_used)]

    use super::*;

    /// A clock a test moves by hand.
    #[derive(Clone)]
    pub(crate) struct ManualClock {
        start: Instant,
        offset: Arc<Mutex<Duration>>,
    }

    impl ManualClock {
        pub(crate) fn new() -> ManualClock {
            ManualClock {
                start: Instant::now(),
                offset: Arc::new(Mutex::new(Duration::ZERO)),
            }
        }

        pub(crate) fn advance(&self, by: Duration) {
            *self.offset.lock().unwrap() += by;
        }

        pub(crate) fn clock(&self) -> Clock {
            let this = self.clone();
            Arc::new(move || this.start + *this.offset.lock().unwrap())
        }
    }
}

#[cfg(test)]
mod tests {
    #![allow(clippy::unwrap_used)]

    use super::tests_support::ManualClock;
    use super::*;

    fn jar() -> (FreshAfterJar, ManualClock) {
        let clock = ManualClock::new();
        (FreshAfterJar::with_clock(clock.clock()), clock)
    }

    fn header(jar: &FreshAfterJar) -> Option<String> {
        jar.attach()
            .map(|attached| attached.header.to_str().unwrap().to_string())
    }

    #[test]
    fn a_token_expires_fifteen_seconds_after_it_arrived() {
        let (jar, clock) = jar();
        jar.capture("v1.a", 0);
        clock.advance(Duration::from_millis(14_999));
        assert_eq!(header(&jar).as_deref(), Some("v1.a"));
        assert_eq!(jar.tokens(), ["v1.a"]);
        clock.advance(Duration::from_millis(1));
        assert_eq!(header(&jar), None);
        assert!(jar.tokens().is_empty());
    }

    #[test]
    fn serial_writes_keep_the_newest_token() {
        let (jar, _) = jar();
        let first = jar.received();
        jar.capture("v1.a", first);
        let second = jar.received();
        jar.capture("v1.b", second);
        assert_eq!(jar.tokens(), ["v1.b"]);
    }

    #[test]
    fn overlapping_writes_answered_in_reverse_order_keep_both() {
        let (jar, _) = jar();
        // Both writes start before either answers.
        let a = jar.received();
        let b = jar.received();
        jar.capture("v1.b", b);
        jar.capture("v1.a", a);
        assert_eq!(jar.tokens(), ["v1.b", "v1.a"]);
        // A write that started after both arrived covers them.
        let c = jar.received();
        jar.capture("v1.c", c);
        assert_eq!(jar.tokens(), ["v1.c"]);
    }

    #[test]
    fn the_jar_holds_four_tokens_dropping_the_oldest() {
        let (jar, _) = jar();
        for token in ["v1.a", "v1.b", "v1.c", "v1.d", "v1.e"] {
            jar.capture(token, 0);
        }
        assert_eq!(jar.tokens(), ["v1.b", "v1.c", "v1.d", "v1.e"]);
        assert_eq!(header(&jar).as_deref(), Some("v1.b, v1.c, v1.d, v1.e"));
    }

    #[test]
    fn a_repeated_token_moves_to_the_newest() {
        let (jar, _) = jar();
        jar.capture("v1.a", 0);
        jar.capture("v1.b", 0);
        jar.capture("v1.a", 0);
        assert_eq!(jar.tokens(), ["v1.b", "v1.a"]);
    }

    #[test]
    fn the_header_is_capped_at_2048_bytes_dropping_the_oldest() {
        let (jar, _) = jar();
        let long = |c: char| c.to_string().repeat(FRESH_AFTER_MAX_TOKEN_LENGTH);
        for c in ['a', 'b', 'c', 'd'] {
            jar.absorb(long(c)).unwrap();
        }
        // Four 512-character tokens and three separators are 2,054 bytes: the oldest
        // goes.
        let attached = jar.attach().unwrap();
        let sent = attached.header.to_str().unwrap();
        assert_eq!(sent, [long('b'), long('c'), long('d')].join(", "));
        assert!(sent.len() <= FRESH_AFTER_MAX_HEADER_BYTES);
        assert_eq!(attached.indices, [1, 2, 3]);
        // The jar still holds all four: only the header leaves one off.
        assert_eq!(jar.tokens().len(), 4);
    }

    #[test]
    fn exactly_2048_bytes_fits() {
        let (jar, _) = jar();
        // 512 + 512 + 510 + 510 and three separators is 2,050 bytes: the oldest goes.
        jar.absorb("a".repeat(512)).unwrap();
        jar.absorb("b".repeat(512)).unwrap();
        jar.absorb("c".repeat(510)).unwrap();
        jar.absorb("d".repeat(510)).unwrap();
        let sent = header(&jar).unwrap();
        assert_eq!(sent.len(), 512 + 510 + 510 + 4);
        jar.clear();
        jar.absorb("a".repeat(512)).unwrap();
        jar.absorb("b".repeat(512)).unwrap();
        jar.absorb("c".repeat(512)).unwrap();
        jar.absorb("d".repeat(506)).unwrap();
        assert_eq!(header(&jar).unwrap().len(), 2048);
    }

    #[test]
    fn absorb_supersedes_nothing_and_refuses_a_bad_token() {
        let (jar, clock) = jar();
        jar.capture("v1.a", 0);
        clock.advance(Duration::from_secs(10));
        jar.absorb("v1.b").unwrap();
        assert_eq!(jar.tokens(), ["v1.a", "v1.b"]);
        clock.advance(Duration::from_secs(5));
        // The absorbed token arrived later, and lives its own 15 s.
        assert_eq!(jar.tokens(), ["v1.b"]);
        for bad in ["", "v1.a, v1.b", "v1 a", "v1;a", "ü", &"a".repeat(513)] {
            let error = jar.absorb(bad).unwrap_err();
            assert_eq!(error.code(), crate::ErrorCode::Usage, "{bad:?}");
        }
        assert_eq!(jar.tokens(), ["v1.b"]);
        jar.clear();
        assert!(jar.tokens().is_empty());
        assert!(jar.attach().is_none());
    }

    #[test]
    fn an_invalid_answer_drops_only_what_the_read_carried() {
        let (jar, _) = jar();
        jar.capture("v1.a", 0);
        let carried = jar.attach().unwrap().indices;
        jar.capture("v1.b", 0);
        jar.drop_carried(&carried);
        assert_eq!(jar.tokens(), ["v1.b"]);
    }

    #[test]
    fn only_a_single_token_value_is_read_from_a_response() {
        let mut headers = HeaderMap::new();
        assert_eq!(response_token(&headers), None);
        headers.insert(FRESH_AFTER, HeaderValue::from_static("v1.tok-a"));
        assert_eq!(response_token(&headers), Some("v1.tok-a"));
        for bad in ["v1.a, v1.b", "v1.a;p=1", "", "a b"] {
            headers.insert(FRESH_AFTER, HeaderValue::from_str(bad).unwrap());
            assert_eq!(response_token(&headers), None, "{bad:?}");
        }
        headers.insert(FRESH_AFTER, HeaderValue::from_static("v1.a"));
        headers.append(FRESH_AFTER, HeaderValue::from_static("v1.b"));
        assert_eq!(response_token(&headers), None);
    }

    #[test]
    fn freshness_is_read_case_sensitively() {
        let mut headers = HeaderMap::new();
        assert_eq!(Freshness::of(&headers), Freshness::Unknown);
        for (value, read) in [
            ("fresh", Freshness::Fresh),
            ("stale", Freshness::Stale),
            ("invalid", Freshness::Invalid),
            ("Fresh", Freshness::Unknown),
            ("fresh ", Freshness::Unknown),
        ] {
            headers.insert(FRESHNESS, HeaderValue::from_str(value).unwrap());
            assert_eq!(Freshness::of(&headers), read, "{value:?}");
        }
    }

    #[test]
    fn a_minted_key_is_a_quoted_lowercase_version_4_uuid() {
        let key = mint_idempotency_key();
        let text = key.to_str().unwrap();
        assert!(is_idempotency_key(key.as_bytes()), "{text}");
        let uuid = &text[1..text.len() - 1];
        assert_eq!(uuid.len(), 36);
        let groups: Vec<&str> = uuid.split('-').collect();
        assert_eq!(
            groups.iter().map(|group| group.len()).collect::<Vec<_>>(),
            [8, 4, 4, 4, 12]
        );
        assert!(
            uuid.chars()
                .all(|c| c == '-' || c.is_ascii_digit() || ('a'..='f').contains(&c))
        );
        assert_eq!(&groups[2][..1], "4");
        assert!(matches!(&groups[3][..1], "8" | "9" | "a" | "b"));
        assert_ne!(mint_idempotency_key(), key);
    }

    #[test]
    fn a_key_is_refused_only_when_no_header_can_carry_it() {
        for good in [
            "k",
            "key-4",
            "8c1f2a4e-1b2c-4d5e-8f90-123456789abc",
            "\"k\"",
            "\"\"",
            "\"a\"b\\c ~",
            &"x".repeat(257),
            &format!("\"{}\"", "x".repeat(255)),
        ] {
            assert!(is_idempotency_key(good.as_bytes()), "{good}");
        }
        for bad in [
            &b""[..],
            b"a\tb",
            b"a\x7fb",
            "caf\u{e9}".as_bytes(),
            "x".repeat(258).as_bytes(),
        ] {
            assert!(!is_idempotency_key(bad), "{}", String::from_utf8_lossy(bad));
        }
    }

    #[test]
    fn confirmation_is_an_exact_echo_or_honored() {
        let sent = HeaderValue::from_static("\"k-1\"");
        let mut headers = HeaderMap::new();
        assert!(!confirms(&sent, &headers));
        headers.insert(IDEMPOTENCY_KEY, HeaderValue::from_static("\"k-other\""));
        assert!(!confirms(&sent, &headers));
        headers.insert(IDEMPOTENCY_KEY, HeaderValue::from_static("k-1"));
        assert!(!confirms(&sent, &headers));
        headers.insert(IDEMPOTENCY_KEY, HeaderValue::from_static("\"k-1\""));
        assert!(confirms(&sent, &headers));
        let mut honored = HeaderMap::new();
        honored.insert(IDEMPOTENCY_KEY_HONORED, HeaderValue::from_static("?0"));
        assert!(!confirms(&sent, &honored));
        honored.insert(IDEMPOTENCY_KEY_HONORED, HeaderValue::from_static("?1"));
        assert!(confirms(&sent, &honored));
    }
}

/// The jar and the confirmed set as a client uses them: what goes on the wire, and what a
/// response leaves for the next call.
#[cfg(test)]
mod client_tests {
    #![allow(clippy::unwrap_used, clippy::expect_used)]

    use std::collections::VecDeque;
    use std::sync::atomic::{AtomicBool, Ordering};

    use async_trait::async_trait;
    use bytes::Bytes;

    use super::tests_support::ManualClock;
    use super::*;
    use crate::executor::{ExecutorError, ExecutorRequest, ExecutorResponse, RequestExecutor};
    use crate::generated::routes;
    use crate::http::{Body, HttpClient, Method, Request, Response as HttpResponse};
    use crate::{AccountClient, Client, Config, ErrorCode, RequestOptions, TokenProvider};

    const PROJECT: &str = r#"{"id": 1, "name": "P", "status": "active", "created_at": "2025-01-01T00:00:00Z", "updated_at": "2025-01-01T00:00:00Z", "url": "https://3.basecampapi.com/999/projects/1.json", "app_url": "https://3.basecamp.com/999/projects/1"}"#;

    type Answer = (u16, Vec<(&'static str, &'static str)>, &'static str);

    /// What one request carried.
    struct Sent {
        method: Method,
        headers: HeaderMap,
    }

    impl Sent {
        fn header(&self, name: &str) -> Option<String> {
            let values: Vec<_> = self.headers.get_all(name).iter().collect();
            assert!(values.len() <= 1, "{name} sent {} times", values.len());
            values
                .first()
                .map(|value| value.to_str().unwrap().to_string())
        }
    }

    /// Answers each request with the next scripted answer, a 500 past the end.
    #[derive(Default)]
    struct Script {
        answers: Mutex<VecDeque<Answer>>,
        sent: Mutex<Vec<Sent>>,
    }

    impl Script {
        fn new(answers: Vec<Answer>) -> Arc<Script> {
            Arc::new(Script {
                answers: Mutex::new(answers.into()),
                sent: Mutex::new(Vec::new()),
            })
        }

        fn sent(&self) -> std::sync::MutexGuard<'_, Vec<Sent>> {
            self.sent.lock().unwrap()
        }
    }

    fn answer((status, headers, body): Answer) -> HttpResponse<Body> {
        let mut response = HttpResponse::new(Body::from(Bytes::from_static(body.as_bytes())));
        *response.status_mut() = crate::http::StatusCode::from_u16(status).unwrap();
        for (name, value) in headers {
            response
                .headers_mut()
                .append(name, HeaderValue::from_static(value));
        }
        response
    }

    #[async_trait]
    impl HttpClient for Script {
        async fn send(&self, request: Request<Bytes>) -> Result<HttpResponse<Body>, Error> {
            self.sent.lock().unwrap().push(Sent {
                method: request.method().clone(),
                headers: request.headers().clone(),
            });
            let next = self.answers.lock().unwrap().pop_front();
            Ok(answer(next.unwrap_or((500, vec![], "{}"))))
        }
    }

    fn config() -> Config {
        Config {
            max_jitter: Duration::ZERO,
            ..Config::default()
        }
        .with_base_url("https://3.basecampapi.com")
    }

    fn client(transport: Arc<dyn HttpClient>, clock: &ManualClock) -> Client {
        Client::builder(config())
            .access_token("token")
            .http_client(transport)
            .fresh_after_clock(clock.clock())
            .build()
            .unwrap()
    }

    async fn update(account: &AccountClient, project: i64) -> Result<crate::Response, Error> {
        account
            .execute(account.operation(&routes::UPDATE_PROJECT, &[&project]))
            .await
    }

    async fn get(account: &AccountClient, project: i64) -> Result<crate::Response, Error> {
        account
            .execute(account.operation(&routes::GET_PROJECT, &[&project]))
            .await
    }

    async fn create_todo(account: &AccountClient) -> Result<crate::Response, Error> {
        account
            .execute(account.operation(&routes::CREATE_TODO, &[&7]))
            .await
    }

    #[tokio::test]
    async fn a_written_token_rides_on_reads_until_it_expires() {
        let script = Script::new(vec![
            (200, vec![("Fresh-After", "v1.tok-a")], "{}"),
            (200, vec![], "{}"),
            (200, vec![], "{}"),
        ]);
        let clock = ManualClock::new();
        let account = client(script.clone(), &clock).for_account("999");
        update(&account, 1).await.unwrap();
        clock.advance(Duration::from_millis(14_999));
        get(&account, 1).await.unwrap();
        clock.advance(Duration::from_millis(1));
        get(&account, 1).await.unwrap();
        let sent = script.sent();
        assert_eq!(sent[0].header("fresh-after"), None);
        assert_eq!(sent[0].header("cache-control"), None);
        assert_eq!(sent[1].header("fresh-after").as_deref(), Some("v1.tok-a"));
        assert_eq!(sent[1].header("cache-control").as_deref(), Some("no-cache"));
        assert_eq!(sent[2].header("fresh-after"), None);
        assert_eq!(sent[2].header("cache-control"), None);
    }

    /// Two writes in flight at once, the second answered first: neither covers the other,
    /// so the read carries both.
    struct Overlapping {
        first_sent: tokio::sync::Notify,
        second_answered: tokio::sync::Notify,
        reads: Script,
    }

    #[async_trait]
    impl HttpClient for Overlapping {
        async fn send(&self, request: Request<Bytes>) -> Result<HttpResponse<Body>, Error> {
            match request.uri().path() {
                "/999/projects/1.json" if request.method() == Method::PUT => {
                    self.first_sent.notify_one();
                    self.second_answered.notified().await;
                    Ok(answer((200, vec![("Fresh-After", "v1.first")], "{}")))
                }
                "/999/projects/2.json" if request.method() == Method::PUT => {
                    self.second_answered.notify_one();
                    Ok(answer((200, vec![("Fresh-After", "v1.second")], "{}")))
                }
                _ => self.reads.send(request).await,
            }
        }
    }

    #[tokio::test]
    async fn overlapping_writes_answered_in_reverse_order_keep_both_tokens() {
        let transport = Arc::new(Overlapping {
            first_sent: tokio::sync::Notify::new(),
            second_answered: tokio::sync::Notify::new(),
            reads: Script::default(),
        });
        transport
            .reads
            .answers
            .lock()
            .unwrap()
            .push_back((200, vec![], "{}"));
        let clock = ManualClock::new();
        let account = client(transport.clone(), &clock).for_account("999");
        let first = update(&account, 1);
        let second = async {
            transport.first_sent.notified().await;
            update(&account, 2).await
        };
        let (first, second) = tokio::join!(first, second);
        first.unwrap();
        second.unwrap();
        assert_eq!(account.fresh_after().tokens(), ["v1.second", "v1.first"]);
        get(&account, 3).await.unwrap();
        let sent = transport.reads.sent();
        assert_eq!(
            sent[0].header("fresh-after").as_deref(),
            Some("v1.second, v1.first")
        );
    }

    #[tokio::test]
    async fn a_write_carries_no_token_and_a_caller_header_replaces_the_sdks() {
        let script = Script::new(vec![(200, vec![], "{}"), (200, vec![], "{}")]);
        let clock = ManualClock::new();
        let account = client(script.clone(), &clock).for_account("999");
        account.fresh_after().absorb("v1.a").unwrap();
        update(&account, 1).await.unwrap();
        let scoped = account.with_request_options(
            RequestOptions::new()
                .header("Fresh-After", "v1.mine")
                .header("Cache-Control", "max-age=0"),
        );
        get(&scoped, 1).await.unwrap();
        let sent = script.sent();
        assert_eq!(sent[0].method, Method::PUT);
        assert_eq!(sent[0].header("fresh-after"), None);
        assert_eq!(sent[0].header("cache-control"), None);
        assert_eq!(sent[1].header("fresh-after").as_deref(), Some("v1.mine"));
        assert_eq!(
            sent[1].header("cache-control").as_deref(),
            Some("max-age=0")
        );
    }

    #[tokio::test]
    async fn the_handle_is_shared_by_account_clients() {
        let script = Script::new(vec![(200, vec![], "{}")]);
        let clock = ManualClock::new();
        let client = client(script.clone(), &clock);
        client.fresh_after().absorb("v1.absorbed").unwrap();
        let other = client.for_account("1000");
        assert_eq!(other.fresh_after().tokens(), ["v1.absorbed"]);
        assert!(other.fresh_after().absorb("not a token").is_err());
        get(&client.for_account("999"), 1).await.unwrap();
        assert_eq!(
            script.sent()[0].header("fresh-after").as_deref(),
            Some("v1.absorbed")
        );
        other.fresh_after().clear();
        assert!(client.fresh_after().tokens().is_empty());
    }

    #[tokio::test]
    async fn a_cache_only_read_carries_and_captures_nothing() {
        let script = Script::new(vec![
            (
                200,
                vec![("Fresh-After", "v1.cached"), ("Freshness", "fresh")],
                "{}",
            ),
            (
                200,
                vec![("Fresh-After", "v1.cached"), ("Freshness", "fresh")],
                "{}",
            ),
        ]);
        let clock = ManualClock::new();
        let account = client(script.clone(), &clock).for_account("999");
        account.fresh_after().absorb("v1.a").unwrap();
        let cache_only = RequestOptions::new().header("Cache-Control", "only-if-cached");
        get(&account.with_request_options(cache_only.clone()), 1)
            .await
            .unwrap();
        assert_eq!(account.fresh_after().tokens(), ["v1.a"]);
        // A store cannot confirm anything, whatever it kept.
        let error = get(
            &account.with_request_options(cache_only.freshness(FreshnessMode::Require)),
            1,
        )
        .await
        .unwrap_err();
        assert_eq!(error.code(), ErrorCode::NotConfirmed);
        assert_eq!(error.freshness(), Some(Freshness::Unknown));
        let sent = script.sent();
        for request in sent.iter() {
            assert_eq!(request.header("fresh-after"), None);
            assert_eq!(
                request.header("cache-control").as_deref(),
                Some("only-if-cached")
            );
        }
        assert_eq!(account.fresh_after().tokens(), ["v1.a"]);
    }

    #[tokio::test]
    async fn the_omit_mode_sends_nothing_and_still_captures() {
        let script = Script::new(vec![(200, vec![("Fresh-After", "v1.b")], "{}")]);
        let clock = ManualClock::new();
        let account = client(script.clone(), &clock).for_account("999");
        account.fresh_after().absorb("v1.a").unwrap();
        let omit =
            account.with_request_options(RequestOptions::new().freshness(FreshnessMode::Omit));
        get(&omit, 1).await.unwrap();
        assert_eq!(script.sent()[0].header("fresh-after"), None);
        // Captured, and since the read started after v1.a arrived, its token covers it.
        assert_eq!(account.fresh_after().tokens(), ["v1.b"]);
    }

    #[tokio::test]
    async fn require_on_a_walk_fails_on_the_first_page_not_fresh() {
        let page = Box::leak(format!("[{PROJECT}]").into_boxed_str());
        let script = Script::new(vec![
            (
                200,
                vec![
                    ("Freshness", "fresh"),
                    (
                        "Link",
                        "<https://3.basecampapi.com/999/projects.json?page=2>; rel=\"next\"",
                    ),
                ],
                page,
            ),
            (
                200,
                vec![
                    ("Freshness", "stale"),
                    (
                        "Link",
                        "<https://3.basecampapi.com/999/projects.json?page=3>; rel=\"next\"",
                    ),
                ],
                page,
            ),
            (200, vec![("Freshness", "fresh")], page),
        ]);
        let clock = ManualClock::new();
        let account = client(script.clone(), &clock).for_account("999");
        account.fresh_after().absorb("v1.a").unwrap();
        let require =
            account.with_request_options(RequestOptions::new().freshness(FreshnessMode::Require));
        let first = require
            .projects()
            .list(&crate::services::projects::ListProjectsParams::default())
            .await
            .unwrap();
        let error = require.collect_all(first, None).await.unwrap_err();
        assert_eq!(error.code(), ErrorCode::NotConfirmed);
        assert_eq!(error.freshness(), Some(Freshness::Stale));
        assert_eq!(error.http_status(), Some(200));
        assert!(!error.is_retryable());
        let sent = script.sent();
        assert_eq!(sent.len(), 2, "the walk ends at the first page not fresh");
        for request in sent.iter() {
            assert_eq!(request.header("fresh-after").as_deref(), Some("v1.a"));
        }
    }

    #[tokio::test]
    async fn require_surfaces_an_error_status_as_itself() {
        let script = Script::new(vec![(404, vec![], "{}")]);
        let clock = ManualClock::new();
        let account = client(script, &clock).for_account("999");
        let require =
            account.with_request_options(RequestOptions::new().freshness(FreshnessMode::Require));
        let error = get(&require, 1).await.unwrap_err();
        assert_eq!(error.code(), ErrorCode::NotFound);
    }

    struct Refreshing(AtomicBool);

    #[async_trait]
    impl TokenProvider for Refreshing {
        async fn access_token(&self) -> Result<String, Error> {
            Ok(if self.0.load(Ordering::SeqCst) {
                "renewed"
            } else {
                "expired"
            }
            .to_string())
        }

        fn refreshable(&self) -> bool {
            true
        }

        async fn refresh(&self) -> Result<bool, Error> {
            self.0.store(true, Ordering::SeqCst);
            Ok(true)
        }
    }

    #[tokio::test]
    async fn the_key_is_minted_once_across_a_401_replay() {
        let script = Script::new(vec![(401, vec![], "{}"), (201, vec![], "{}")]);
        let account = Client::builder(config())
            .token_provider(Refreshing(AtomicBool::new(false)))
            .http_client(script.clone())
            .build()
            .unwrap()
            .for_account("999");
        create_todo(&account).await.unwrap();
        let sent = script.sent();
        assert_eq!(sent.len(), 2);
        let key = sent[0].header("idempotency-key").unwrap();
        assert!(is_idempotency_key(key.as_bytes()), "{key}");
        assert_eq!(sent[1].header("idempotency-key"), Some(key));
    }

    #[tokio::test(start_paused = true)]
    async fn confirmation_is_shared_by_account_clients_and_starts_retries() {
        let script = Script::new(vec![
            // An unconfirmed create's 503 is final.
            (503, vec![], "{}"),
            // Confirmation on a failure counts too.
            (422, vec![("Idempotency-Key-Honored", "?1")], "{}"),
            (503, vec![], "{}"),
            (201, vec![], "{}"),
        ]);
        let clock = ManualClock::new();
        let client = client(script.clone(), &clock);
        let first = client.for_account("1");
        assert_eq!(
            create_todo(&first).await.unwrap_err().http_status(),
            Some(503)
        );
        assert_eq!(
            create_todo(&first).await.unwrap_err().code(),
            ErrorCode::Validation
        );
        create_todo(&client.for_account("2")).await.unwrap();
        let sent = script.sent();
        assert_eq!(sent.len(), 4);
        let keys: Vec<_> = sent
            .iter()
            .map(|request| request.header("idempotency-key").unwrap())
            .collect();
        assert_ne!(keys[0], keys[1], "each call has its own key");
        assert_ne!(keys[1], keys[2]);
        assert_eq!(keys[2], keys[3], "every attempt of a call carries one key");
    }

    type Headers = Vec<(&'static str, &'static str)>;

    /// An app executor: records what it is handed, answers from a script.
    struct App {
        answers: Mutex<VecDeque<(u16, Headers)>>,
        seen: Mutex<Vec<ExecutorRequest>>,
    }

    #[async_trait]
    impl RequestExecutor for App {
        async fn execute(
            &self,
            request: ExecutorRequest,
        ) -> Result<ExecutorResponse, ExecutorError> {
            self.seen.lock().unwrap().push(request);
            let (status, headers) = self.answers.lock().unwrap().pop_front().unwrap();
            let mut map = HeaderMap::new();
            for (name, value) in headers {
                map.append(name, HeaderValue::from_static(value));
            }
            Ok(ExecutorResponse::new(
                crate::http::StatusCode::from_u16(status).unwrap(),
                map,
                "{}",
            ))
        }
    }

    #[tokio::test]
    async fn through_an_app_executor_tokens_and_confirmation_travel_in_headers() {
        let app = Arc::new(App {
            answers: Mutex::new(
                vec![
                    (
                        201,
                        vec![("Fresh-After", "v1.x"), ("Idempotency-Key-Honored", "?1")],
                    ),
                    (201, vec![]),
                    (200, vec![]),
                ]
                .into(),
            ),
            seen: Mutex::new(Vec::new()),
        });
        let account = Client::builder(config())
            .executor(app.clone())
            .build()
            .unwrap()
            .for_account("999");
        create_todo(&account).await.unwrap();
        create_todo(&account).await.unwrap();
        get(&account, 1).await.unwrap();
        let seen = app.seen.lock().unwrap();
        assert!(!seen[0].idempotent, "an unconfirmed create is sent once");
        assert_eq!(seen[0].retry_policy().max_attempts, 1);
        assert!(seen[1].idempotent, "a confirmed create may be resent");
        assert_eq!(
            seen[1].retry_policy().max_attempts,
            routes::CREATE_TODO.metadata.retry.max_attempts
        );
        assert!(seen[1].headers.contains_key(IDEMPOTENCY_KEY));
        assert_eq!(seen[2].headers.get(FRESH_AFTER).unwrap(), "v1.x");
        assert_eq!(
            seen[2]
                .headers
                .get(crate::http::header::CACHE_CONTROL)
                .unwrap(),
            "no-cache"
        );
    }

    /// An app executor that follows redirects and reports where its answer came from.
    struct Elsewhere {
        answers: Mutex<VecDeque<(&'static str, Headers)>>,
        seen: Mutex<Vec<ExecutorRequest>>,
    }

    #[async_trait]
    impl RequestExecutor for Elsewhere {
        async fn execute(
            &self,
            request: ExecutorRequest,
        ) -> Result<ExecutorResponse, ExecutorError> {
            self.seen.lock().unwrap().push(request);
            let (from, headers) = self.answers.lock().unwrap().pop_front().unwrap();
            let mut map = HeaderMap::new();
            for (name, value) in headers {
                map.append(name, HeaderValue::from_static(value));
            }
            Ok(
                ExecutorResponse::new(crate::http::StatusCode::CREATED, map, "{}")
                    .with_url(url::Url::parse(from).unwrap()),
            )
        }
    }

    #[tokio::test]
    async fn a_response_from_another_origin_is_neither_captured_nor_confirming() {
        let executor = Arc::new(Elsewhere {
            answers: Mutex::new(
                vec![
                    (
                        "https://storage.example.com/after/redirect",
                        vec![
                            ("Fresh-After", "v1.foreign"),
                            ("Idempotency-Key-Honored", "?1"),
                        ],
                    ),
                    (
                        "https://3.basecampapi.com/999/todolists/7/todos.json",
                        vec![],
                    ),
                ]
                .into(),
            ),
            seen: Mutex::new(Vec::new()),
        });
        let account = Client::builder(config())
            .executor(executor.clone())
            .build()
            .unwrap()
            .for_account("999");
        create_todo(&account).await.unwrap();
        assert!(account.fresh_after().tokens().is_empty());
        create_todo(&account).await.unwrap();
        let seen = executor.seen.lock().unwrap();
        assert!(!seen[1].idempotent, "a foreign answer confirmed nothing");
        assert_eq!(seen[1].retry_policy().max_attempts, 1);
    }

    #[tokio::test]
    async fn require_counts_an_answer_from_another_origin_as_unknown() {
        let executor = Arc::new(Elsewhere {
            answers: Mutex::new(
                vec![
                    (
                        "https://storage.example.com/after/redirect",
                        vec![("Freshness", "fresh")],
                    ),
                    (
                        "https://3.basecampapi.com/999/projects/1.json",
                        vec![("Freshness", "fresh")],
                    ),
                ]
                .into(),
            ),
            seen: Mutex::new(Vec::new()),
        });
        let account = Client::builder(config())
            .executor(executor)
            .build()
            .unwrap()
            .for_account("999");
        let require =
            account.with_request_options(RequestOptions::new().freshness(FreshnessMode::Require));
        let error = get(&require, 1).await.unwrap_err();
        assert_eq!(error.code(), ErrorCode::NotConfirmed);
        assert_eq!(error.freshness(), Some(Freshness::Unknown));
        get(&require, 1).await.unwrap();
    }

    #[tokio::test(start_paused = true)]
    async fn a_wrapped_default_executor_retries_a_confirming_409_with_one_key() {
        let script = Script::new(vec![
            (201, vec![("Idempotency-Key-Honored", "?1")], "{}"),
            (409, vec![("Idempotency-Key-Honored", "?1")], "{}"),
            (201, vec![], "{}"),
            // A plain 409 confirms nothing: final.
            (409, vec![], "{}"),
        ]);
        let clock = ManualClock::new();
        let network = client(script.clone(), &clock).default_executor().unwrap();
        let account = Client::builder(config())
            .executor(network)
            .build()
            .unwrap()
            .for_account("999");
        create_todo(&account).await.unwrap();
        create_todo(&account).await.unwrap();
        assert_eq!(
            create_todo(&account).await.unwrap_err().http_status(),
            Some(409)
        );
        let sent = script.sent();
        assert_eq!(sent.len(), 4);
        let keys: Vec<_> = sent
            .iter()
            .map(|request| request.header("idempotency-key").unwrap())
            .collect();
        assert_ne!(keys[0], keys[1]);
        assert_eq!(keys[1], keys[2], "the retry carries the call's key");
        assert_ne!(keys[2], keys[3]);
    }
}
