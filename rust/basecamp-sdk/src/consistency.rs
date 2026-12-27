//! SPEC §13 "Read-Your-Writes Tokens" and "Idempotency Keys": the per-client state a write
//! leaves for the calls after it.
//!
//! A write's response may carry `Fresh-After: <token>`; the client keeps it in its jar for
//! 15 s and sends the live tokens on every read it makes, so the server can answer the
//! read from a replica that has applied the write (or say it could not, with
//! `Freshness`). Against a server that sends no tokens nothing here changes a request.
//!
//! A create (a POST the model does not mark idempotent) carries an `Idempotency-Key`, and is
//! retried only while the client's API origin has said it honours keys. Against a server
//! that ignores the header, the header goes out, and a client that has seen no 2xx yet sends
//! one `GetMyProfile` after a create's lost response to find out.

use std::collections::VecDeque;
use std::fmt::{self, Write as _};
use std::sync::atomic::{AtomicU8, Ordering};
use std::sync::{Arc, Mutex, PoisonError};
use std::time::{Duration, Instant, SystemTime, UNIX_EPOCH};

use crate::error::Error;
use crate::http::{HeaderMap, HeaderValue, StatusCode};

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
    /// No answer: no `Freshness` header, a value the SDK does not know, a cache-only read,
    /// or a server from before tokens existed.
    Unknown,
}

impl Freshness {
    /// The value as the wire and every SDK spell it: `fresh`, `stale`, `unknown`.
    pub fn as_str(&self) -> &'static str {
        match self {
            Freshness::Fresh => "fresh",
            Freshness::Stale => "stale",
            Freshness::Unknown => "unknown",
        }
    }

    /// A response's `Freshness`, compared case-sensitively; anything but exactly one of
    /// the two known values is unknown.
    pub(crate) fn of(headers: &HeaderMap) -> Freshness {
        let mut values = headers.get_all(FRESHNESS).iter();
        match (values.next(), values.next()) {
            (Some(value), None) => match value.as_bytes() {
                b"fresh" => Freshness::Fresh,
                b"stale" => Freshness::Stale,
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
    /// Held entries, in the order they arrived.
    entries: VecDeque<Entry>,
}

struct Entry {
    token: String,
    received_at: Instant,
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
    /// process) as if it arrived now. A value outside the token grammar (1 to 512 characters of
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

    /// The request `Fresh-After` for the live entries, oldest first, joined by `", "`, the
    /// oldest left off until it fits in [`FRESH_AFTER_MAX_HEADER_BYTES`]; `None` when no
    /// entry is live.
    pub(crate) fn attach(&self) -> Option<HeaderValue> {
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
        (!kept.is_empty()).then_some(header)
    }

    /// SPEC §13 "Capture": any equal entry goes, then `token` joins as the newest. A newer
    /// token never replaces an older one: a token names only the writes its minting
    /// primary had made, so after a failover it need not cover a write an older token
    /// names.
    pub(crate) fn capture(&self, token: &str) {
        let now = (self.clock)();
        let mut state = self.state();
        state.expire(now);
        state.add(token.to_string(), now);
    }

    /// A response from the API origin: the token it earned, if any, is captured. Its
    /// `Freshness` drops nothing; tokens leave only by expiring.
    pub(crate) fn record(&self, headers: &HeaderMap) {
        if let Some(token) = response_token(headers) {
            self.capture(token);
        }
    }

    /// The request headers a read carries (SPEC §13 "Attach"): `Fresh-After` and
    /// `Cache-Control: no-cache` when a token is live, set only where the request has no
    /// `Cache-Control` of its own.
    pub(crate) fn attach_to(&self, headers: &mut HeaderMap) {
        if let Some(header) = self.attach() {
            headers.insert(FRESH_AFTER, header);
            headers
                .entry(crate::http::header::CACHE_CONTROL)
                .or_insert(HeaderValue::from_static("no-cache"));
        }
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
        });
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

/// What a client knows about its API origin's handling of `Idempotency-Key` (SPEC §13
/// "Support, per origin"): unknown until a response says, for the client's lifetime, shared
/// by every [`AccountClient`](crate::AccountClient) derived from it, never persisted.
#[derive(Default)]
pub(crate) struct IdempotencySupport(AtomicU8);

const SUPPORT_UNKNOWN: u8 = 0;
const SUPPORT_HONOURED: u8 = 1;
const SUPPORT_NOT_HONOURED: u8 = 2;

impl IdempotencySupport {
    pub(crate) fn honoured(&self) -> bool {
        self.0.load(Ordering::SeqCst) == SUPPORT_HONOURED
    }

    pub(crate) fn unknown(&self) -> bool {
        self.0.load(Ordering::SeqCst) == SUPPORT_UNKNOWN
    }

    /// Reads one API-origin response: `Idempotency-Key-Honored: ?1`, at any status, makes the
    /// origin honoured; a 2xx without it makes it not honoured. Nothing else changes it. A
    /// `revalidated` 2xx (an executor's stored 200 for a 304) is read as the 304 it was: it
    /// replays an old response's headers, so it can advertise but never withdraw.
    pub(crate) fn observe(&self, status: StatusCode, headers: &HeaderMap, revalidated: bool) {
        if advertises_keys(headers) {
            self.0.store(SUPPORT_HONOURED, Ordering::SeqCst);
        } else if status.is_success() && !revalidated {
            self.0.store(SUPPORT_NOT_HONOURED, Ordering::SeqCst);
        }
    }
}

/// Whether a response carries `Idempotency-Key-Honored: ?1`, the structured-field true,
/// exactly once.
pub(crate) fn advertises_keys(headers: &HeaderMap) -> bool {
    let mut values = headers.get_all(IDEMPOTENCY_KEY_HONORED).iter();
    match (values.next(), values.next()) {
        (Some(value), None) => value.as_bytes().trim_ascii() == b"?1",
        _ => false,
    }
}

/// Refusal codes a server that honours keys answers with (SPEC §13 "Refusals"), read from
/// the error body's top-level `code`.
pub(crate) const REFUSAL_IN_PROGRESS: &str = "idempotency_in_progress";
pub(crate) const REFUSAL_OUTCOME_UNKNOWN: &str = "idempotency_outcome_unknown";
pub(crate) const REFUSAL_UNREPLAYABLE: &str = "idempotency_unreplayable";
pub(crate) const REFUSAL_KEY_EXPIRED: &str = "idempotency_key_expired";
pub(crate) const REFUSAL_UNSUPPORTED: &str = "idempotency_unsupported";

/// The top-level `code` string of an error body (SPEC §6), when it has one.
pub(crate) fn error_body_code(body: &[u8]) -> Option<String> {
    serde_json::from_slice::<serde_json::Value>(body)
        .ok()?
        .get("code")?
        .as_str()
        .map(str::to_string)
}

/// Whether a keyed create's refusal says the create may or may not have happened: a 409
/// `idempotency_outcome_unknown` or `idempotency_unreplayable`, or a 410
/// `idempotency_key_expired`.
pub(crate) fn refuses_outcome_unknown(status: u16, code: Option<&str>) -> bool {
    matches!(
        (status, code),
        (409, Some(REFUSAL_OUTCOME_UNKNOWN | REFUSAL_UNREPLAYABLE))
            | (410, Some(REFUSAL_KEY_EXPIRED))
    )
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

/// A new key, minted now: see [`mint_idempotency_key_at`].
pub(crate) fn mint_idempotency_key() -> HeaderValue {
    let now = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default();
    mint_idempotency_key_at(now, rand::random())
}

/// A lowercase version 7 UUID (RFC 9562) as a structured-field string, the UUID between
/// double quotes: the first 48 bits are `since_epoch` in Unix milliseconds, then the version,
/// 12 random bits, the variant and 62 more random bits, all taken from `random`.
pub(crate) fn mint_idempotency_key_at(since_epoch: Duration, random: [u8; 10]) -> HeaderValue {
    let mut bytes = [0u8; 16];
    let millis = u64::try_from(since_epoch.as_millis()).unwrap_or(u64::MAX);
    bytes[..6].copy_from_slice(&millis.to_be_bytes()[2..]);
    bytes[6..].copy_from_slice(&random);
    bytes[6] = (bytes[6] & 0x0F) | 0x70;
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
            .map(|attached| attached.to_str().unwrap().to_string())
    }

    #[test]
    fn a_token_expires_fifteen_seconds_after_it_arrived() {
        let (jar, clock) = jar();
        jar.capture("v1.a");
        clock.advance(Duration::from_millis(14_999));
        assert_eq!(header(&jar).as_deref(), Some("v1.a"));
        assert_eq!(jar.tokens(), ["v1.a"]);
        clock.advance(Duration::from_millis(1));
        assert_eq!(header(&jar), None);
        assert!(jar.tokens().is_empty());
    }

    #[test]
    fn serial_writes_keep_each_token() {
        let (jar, _) = jar();
        jar.capture("v1.a");
        jar.capture("v1.b");
        assert_eq!(jar.tokens(), ["v1.a", "v1.b"]);
    }

    #[test]
    fn overlapping_writes_answered_in_reverse_order_keep_both() {
        let (jar, _) = jar();
        // Both writes start before either answers.
        jar.capture("v1.b");
        jar.capture("v1.a");
        assert_eq!(jar.tokens(), ["v1.b", "v1.a"]);
        // A write that started after both arrived replaces neither.
        jar.capture("v1.c");
        assert_eq!(jar.tokens(), ["v1.b", "v1.a", "v1.c"]);
    }

    #[test]
    fn the_jar_holds_four_tokens_dropping_the_oldest() {
        let (jar, _) = jar();
        for token in ["v1.a", "v1.b", "v1.c", "v1.d", "v1.e"] {
            jar.capture(token);
        }
        assert_eq!(jar.tokens(), ["v1.b", "v1.c", "v1.d", "v1.e"]);
        assert_eq!(header(&jar).as_deref(), Some("v1.b, v1.c, v1.d, v1.e"));
    }

    #[test]
    fn a_repeated_token_moves_to_the_newest() {
        let (jar, _) = jar();
        jar.capture("v1.a");
        jar.capture("v1.b");
        jar.capture("v1.a");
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
        let sent = attached.to_str().unwrap();
        assert_eq!(sent, [long('b'), long('c'), long('d')].join(", "));
        assert!(sent.len() <= FRESH_AFTER_MAX_HEADER_BYTES);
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
    fn absorb_replaces_nothing_and_refuses_a_bad_token() {
        let (jar, clock) = jar();
        jar.capture("v1.a");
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
            ("invalid", Freshness::Unknown),
            ("Fresh", Freshness::Unknown),
            ("fresh ", Freshness::Unknown),
        ] {
            headers.insert(FRESHNESS, HeaderValue::from_str(value).unwrap());
            assert_eq!(Freshness::of(&headers), read, "{value:?}");
        }
    }

    #[test]
    fn a_minted_key_is_a_quoted_lowercase_version_7_uuid_of_its_mint_time() {
        // 0x0190f3c27b1e ms after the epoch: 2024-07-22T18:37:47.166Z.
        let at = Duration::from_millis(0x0190_f3c2_7b1e);
        let ones = mint_idempotency_key_at(at, [0xFF; 10]);
        assert_eq!(
            ones.to_str().unwrap(),
            "\"0190f3c2-7b1e-7fff-bfff-ffffffffffff\""
        );
        let zeros = mint_idempotency_key_at(at, [0; 10]);
        assert_eq!(
            zeros.to_str().unwrap(),
            "\"0190f3c2-7b1e-7000-8000-000000000000\""
        );
        // The random bits land where RFC 9562 puts them, around the version and variant.
        let mixed = mint_idempotency_key_at(at, [0xAB, 0xCD, 0x12, 0x34, 5, 6, 7, 8, 9, 10]);
        assert_eq!(
            mixed.to_str().unwrap(),
            "\"0190f3c2-7b1e-7bcd-9234-05060708090a\""
        );
        assert!(is_idempotency_key(mixed.as_bytes()));
        // The epoch and the last millisecond 48 bits hold.
        assert_eq!(
            mint_idempotency_key_at(Duration::ZERO, [0; 10])
                .to_str()
                .unwrap(),
            "\"00000000-0000-7000-8000-000000000000\""
        );
        assert_eq!(
            mint_idempotency_key_at(Duration::from_millis((1 << 48) - 1), [0; 10])
                .to_str()
                .unwrap(),
            "\"ffffffff-ffff-7000-8000-000000000000\""
        );
    }

    #[test]
    fn a_key_minted_now_carries_now_and_differs_each_time() {
        let millis = |key: &HeaderValue| {
            let hex: String = key.to_str().unwrap()[1..14].replace('-', "");
            u64::from_str_radix(&hex, 16).unwrap()
        };
        let now = || {
            u64::try_from(
                SystemTime::now()
                    .duration_since(UNIX_EPOCH)
                    .unwrap()
                    .as_millis(),
            )
            .unwrap()
        };
        let before = now();
        let key = mint_idempotency_key();
        let after = now();
        assert!((before..=after).contains(&millis(&key)), "{key:?}");
        assert_ne!(mint_idempotency_key(), key);
    }

    #[test]
    fn support_is_set_by_an_advertisement_and_withdrawn_only_by_a_2xx() {
        let support = IdempotencySupport::default();
        let honored = |value: &'static str| {
            let mut headers = HeaderMap::new();
            headers.insert(IDEMPOTENCY_KEY_HONORED, HeaderValue::from_static(value));
            headers
        };
        let none = HeaderMap::new();
        assert!(support.unknown());
        // An error without the header, a 304 and a revalidated 2xx say nothing.
        support.observe(StatusCode::INTERNAL_SERVER_ERROR, &none, false);
        support.observe(StatusCode::NOT_MODIFIED, &none, false);
        support.observe(StatusCode::OK, &none, true);
        assert!(support.unknown());
        // Any status advertising, a failure or a 304 included.
        support.observe(StatusCode::CONFLICT, &honored("?1"), false);
        assert!(support.honoured());
        support.observe(StatusCode::NOT_MODIFIED, &none, false);
        support.observe(StatusCode::OK, &none, true);
        support.observe(StatusCode::SERVICE_UNAVAILABLE, &none, false);
        assert!(support.honoured());
        support.observe(StatusCode::CREATED, &none, false);
        assert!(!support.honoured() && !support.unknown());
        support.observe(StatusCode::NOT_MODIFIED, &honored("?1"), false);
        assert!(support.honoured());
        // Anything but exactly one `?1` is not an advertisement.
        for other in ["?0", "1", "true"] {
            support.observe(StatusCode::OK, &honored(other), false);
            assert!(!support.honoured(), "{other}");
        }
        let mut twice = honored("?1");
        twice.append(IDEMPOTENCY_KEY_HONORED, HeaderValue::from_static("?1"));
        assert!(!advertises_keys(&twice));
        assert!(advertises_keys(&honored(" ?1 ")));
    }

    #[test]
    fn refusal_codes_are_read_from_the_top_level_code_string() {
        assert_eq!(
            error_body_code(br#"{"error": "x", "code": "idempotency_in_progress"}"#).as_deref(),
            Some(REFUSAL_IN_PROGRESS)
        );
        for body in [
            &br#"{"error": {"code": "idempotency_in_progress"}}"#[..],
            br#"{"code": 409}"#,
            br#"["idempotency_in_progress"]"#,
            b"not json",
            b"",
        ] {
            assert_eq!(
                error_body_code(body),
                None,
                "{}",
                String::from_utf8_lossy(body)
            );
        }
        assert!(refuses_outcome_unknown(409, Some(REFUSAL_OUTCOME_UNKNOWN)));
        assert!(refuses_outcome_unknown(409, Some(REFUSAL_UNREPLAYABLE)));
        assert!(refuses_outcome_unknown(410, Some(REFUSAL_KEY_EXPIRED)));
        assert!(!refuses_outcome_unknown(410, Some(REFUSAL_OUTCOME_UNKNOWN)));
        assert!(!refuses_outcome_unknown(409, Some(REFUSAL_KEY_EXPIRED)));
        assert!(!refuses_outcome_unknown(409, Some(REFUSAL_IN_PROGRESS)));
        assert!(!refuses_outcome_unknown(409, None));
    }

    #[test]
    fn a_key_is_refused_only_when_no_header_can_carry_it() {
        for good in [
            "k",
            "key-4",
            "00000000-0000-4000-8000-000000000002",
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
}

/// The jar and idempotency support as a client uses them: what goes on the wire, and what a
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

    const PROJECT: &str = r#"{"id": 1, "name": "P", "status": "active", "created_at": "2025-01-01T00:00:00Z", "updated_at": "2025-01-01T00:00:00Z", "url": "https://3.basecampapi.com/999/projects/1.json", "app_url": "https://3.basecamp.com/999/projects/1", "people": {"team": {"count": 0, "sample": []}}}"#;

    type Answer = (u16, Vec<(&'static str, &'static str)>, &'static str);

    /// What one request carried.
    struct Sent {
        method: Method,
        path: String,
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

    /// Answers each request with the next scripted answer, a 500 past the end; status 0 is
    /// a response lost after the request went out, and status 1 an attempt that timed out.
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
                path: request.uri().path().to_string(),
                headers: request.headers().clone(),
            });
            let next = self.answers.lock().unwrap().pop_front();
            match next.unwrap_or((500, vec![], "{}")) {
                (0, _, _) => Err(Error::network(std::io::Error::other("connection reset"))),
                (1, _, _) => Err(Error::network_timeout(std::io::Error::other("timed out"))),
                next => Ok(answer(next)),
            }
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
        // Captured beside v1.a: a newer token replaces no older one.
        assert_eq!(account.fresh_after().tokens(), ["v1.a", "v1.b"]);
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

    type Headers = Vec<(&'static str, &'static str)>;

    /// An app executor: records what it is handed, answers from a script; status 0 is the
    /// app's own networking failure, a response lost after it was sent.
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
            if status == 0 {
                return Err(ExecutorError::other(std::io::Error::other(
                    "connection reset",
                )));
            }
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
    async fn through_an_app_executor_tokens_and_support_travel_in_headers() {
        let app = Arc::new(App {
            answers: Mutex::new(
                vec![
                    (201, vec![("Fresh-After", "v1.x")]),
                    (0, vec![]),
                    (200, vec![("Idempotency-Key-Honored", "?1")]),
                    (201, vec![]),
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
        // Support is unknown and the response was lost, but no probe goes out under an app
        // executor: its retries are its own. The lost create carries its key, not retryable.
        let lost = create_todo(&account).await.unwrap_err();
        assert_eq!(lost.code(), ErrorCode::Network);
        assert!(!lost.is_retryable());
        assert!(lost.idempotency_key().is_some());
        get(&account, 1).await.unwrap();
        create_todo(&account).await.unwrap();
        let seen = app.seen.lock().unwrap();
        assert_eq!(seen.len(), 4);
        assert_eq!(seen[2].method, Method::GET);
        assert!(
            !seen[0].idempotent,
            "a create on an origin not known to honour keys is sent once"
        );
        assert_eq!(seen[0].retry_policy().max_attempts, 1);
        assert!(!seen[1].idempotent);
        assert!(
            seen[3].idempotent,
            "a create built while the origin honours keys may be resent"
        );
        assert_eq!(
            seen[3].retry_policy().max_attempts,
            routes::CREATE_TODO.metadata.retry.max_attempts
        );
        assert!(seen[3].headers.contains_key(IDEMPOTENCY_KEY));
        assert_eq!(seen[2].headers.get(FRESH_AFTER).unwrap(), "v1.x");
        assert_eq!(
            seen[2]
                .headers
                .get(crate::http::header::CACHE_CONTROL)
                .unwrap(),
            "no-cache"
        );
    }

    /// SPEC §13 "Attach": a caller's `Cache-Control: only-if-cached` makes a read cache-only,
    /// so the request the app executor is handed carries neither `Fresh-After` nor the SDK's
    /// `no-cache`, though the jar holds a live token a write just captured.
    #[tokio::test]
    async fn through_an_app_executor_a_callers_only_if_cached_read_carries_no_token() {
        let app = Arc::new(App {
            answers: Mutex::new(
                vec![
                    (200, vec![("Fresh-After", "v1.w")]),
                    (200, vec![]),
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
        update(&account, 1).await.unwrap();
        assert_eq!(account.fresh_after().tokens(), ["v1.w"]);
        let cache_only = account.with_request_options(
            RequestOptions::new().header("CACHE-CONTROL", "max-age=0, Only-If-Cached"),
        );
        get(&cache_only, 1).await.unwrap();
        get(&account, 1).await.unwrap();
        let seen = app.seen.lock().unwrap();
        assert_eq!(seen.len(), 3);
        assert_eq!(seen[1].method, Method::GET);
        assert!(
            !seen[1].headers.contains_key(FRESH_AFTER),
            "a cache-only read carried {:?}",
            seen[1].headers.get(FRESH_AFTER)
        );
        let cache_control: Vec<_> = seen[1]
            .headers
            .get_all(crate::http::header::CACHE_CONTROL)
            .iter()
            .collect();
        assert_eq!(cache_control, ["max-age=0, Only-If-Cached"]);
        // The jar was live: the next plain read carries it.
        assert_eq!(seen[2].headers.get(FRESH_AFTER).unwrap(), "v1.w");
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
    async fn a_response_from_another_origin_is_neither_captured_nor_advertising() {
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
        assert!(
            !seen[1].idempotent,
            "a foreign answer says nothing about support"
        );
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
    async fn a_wrapped_default_executor_retries_a_409_in_progress_with_one_key() {
        let script = Script::new(vec![
            (200, vec![("Idempotency-Key-Honored", "?1")], "{}"),
            (
                409,
                vec![("Idempotency-Key-Honored", "?1")],
                r#"{"error": "busy", "code": "idempotency_in_progress"}"#,
            ),
            (201, vec![("Idempotency-Key-Honored", "?1")], "{}"),
            // A 409 with any other code is final, advertising or not.
            (
                409,
                vec![("Idempotency-Key-Honored", "?1")],
                r#"{"error": "taken"}"#,
            ),
        ]);
        let clock = ManualClock::new();
        let network = client(script.clone(), &clock).default_executor().unwrap();
        let account = Client::builder(config())
            .executor(network)
            .build()
            .unwrap()
            .for_account("999");
        get(&account, 1).await.unwrap();
        create_todo(&account).await.unwrap();
        let error = create_todo(&account).await.unwrap_err();
        assert_eq!(error.http_status(), Some(409));
        assert_eq!(error.code(), ErrorCode::ApiError);
        let sent = script.sent();
        assert_eq!(sent.len(), 4);
        let keys: Vec<_> = sent[1..]
            .iter()
            .map(|request| request.header("idempotency-key").unwrap())
            .collect();
        assert_eq!(keys[0], keys[1], "the retry carries the call's key");
        assert_ne!(keys[1], keys[2]);
        assert_eq!(error.idempotency_key(), Some(keys[2].as_str()));
    }

    /// An app executor reading the default stack's error before the client does, as one
    /// with its own resend rule would.
    struct ReadsErrors {
        inner: crate::executor::DefaultExecutor,
        seen: Mutex<Vec<(bool, Option<String>)>>,
    }

    #[async_trait]
    impl RequestExecutor for ReadsErrors {
        async fn execute(
            &self,
            request: ExecutorRequest,
        ) -> Result<ExecutorResponse, ExecutorError> {
            let answered = self.inner.execute(request).await;
            if let Err(ExecutorError::Other(error)) = &answered {
                let error = error.downcast_ref::<Error>().unwrap();
                self.seen.lock().unwrap().push((
                    error.is_retryable(),
                    error.idempotency_key().map(str::to_owned),
                ));
            }
            answered
        }
    }

    #[tokio::test(start_paused = true)]
    async fn a_wrapper_over_the_default_executor_sees_a_lost_create_unretryable_with_its_key() {
        let script = Script::new(vec![(0, vec![], "")]);
        let clock = ManualClock::new();
        let wrapper = Arc::new(ReadsErrors {
            inner: client(script.clone(), &clock).default_executor().unwrap(),
            seen: Mutex::default(),
        });
        let account = Client::builder(config())
            .executor(wrapper.clone())
            .build()
            .unwrap()
            .for_account("999");
        let error = create_todo(&account).await.unwrap_err();
        let key = script.sent()[0].header("idempotency-key");
        assert!(key.is_some());
        assert_eq!(script.sent().len(), 1);
        assert_eq!(*wrapper.seen.lock().unwrap(), [(false, key.clone())]);
        assert_eq!(error.idempotency_key(), key.as_deref());
    }

    /// Answers the create with a 409 `idempotency_in_progress` whose body, as it is read,
    /// finds the origin's support withdrawn by another call.
    struct WithdrawnMidBody {
        caller: Mutex<Option<AccountClient>>,
        sent: std::sync::atomic::AtomicUsize,
    }

    #[async_trait]
    impl HttpClient for WithdrawnMidBody {
        async fn send(&self, _request: Request<Bytes>) -> Result<HttpResponse<Body>, Error> {
            self.sent.fetch_add(1, std::sync::atomic::Ordering::SeqCst);
            let caller = self.caller.lock().unwrap().clone().unwrap();
            let body = futures_util::stream::once(async move {
                caller.shared().idempotency.observe(
                    crate::http::StatusCode::OK,
                    &crate::http::HeaderMap::new(),
                    false,
                );
                Ok(Bytes::from_static(
                    br#"{"error": "busy", "code": "idempotency_in_progress"}"#,
                ))
            });
            let mut response = HttpResponse::new(Body::from_stream(body, None));
            *response.status_mut() = crate::http::StatusCode::CONFLICT;
            response
                .headers_mut()
                .insert("idempotency-key-honored", HeaderValue::from_static("?1"));
            Ok(response)
        }
    }

    #[tokio::test(start_paused = true)]
    async fn support_withdrawn_while_a_409s_body_arrives_stops_the_resend() {
        let transport = Arc::new(WithdrawnMidBody {
            caller: Mutex::new(None),
            sent: Default::default(),
        });
        let account = client(transport.clone(), &ManualClock::new()).for_account("999");
        *transport.caller.lock().unwrap() = Some(account.clone());
        let error = create_todo(&account).await.unwrap_err();
        assert_eq!(error.http_status(), Some(409));
        assert_eq!(transport.sent.load(std::sync::atomic::Ordering::SeqCst), 1);
    }

    fn keys(sent: &[Sent]) -> Vec<Option<String>> {
        sent.iter()
            .map(|request| request.header("idempotency-key"))
            .collect()
    }

    async fn advertise(account: &AccountClient, script: &Script) {
        script.answers.lock().unwrap().push_front((
            200,
            vec![("Idempotency-Key-Honored", "?1")],
            "{}",
        ));
        get(account, 1).await.unwrap();
    }

    #[tokio::test(start_paused = true)]
    async fn one_key_rides_every_retry_and_the_401_replay() {
        let script = Script::new(vec![
            (200, vec![("Idempotency-Key-Honored", "?1")], "{}"),
            // The replay spends an attempt (SPEC §4): 401, replay lost, retry answered.
            (401, vec![], "{}"),
            (0, vec![], ""),
            (201, vec![], "{}"),
        ]);
        let account = Client::builder(config())
            .token_provider(Refreshing(AtomicBool::new(false)))
            .http_client(script.clone())
            .build()
            .unwrap()
            .for_account("999");
        get(&account, 1).await.unwrap();
        create_todo(&account).await.unwrap();
        let sent = script.sent();
        assert_eq!(sent.len(), 4);
        let keys = keys(&sent[1..]);
        assert!(keys[0].is_some());
        assert!(keys.iter().all(|key| *key == keys[0]), "{keys:?}");
    }

    #[tokio::test(start_paused = true)]
    async fn support_is_shared_by_account_clients_and_withdrawn_by_a_plain_2xx() {
        let script = Script::new(vec![(503, vec![], "{}"), (201, vec![], "{}")]);
        let clock = ManualClock::new();
        let client = client(script.clone(), &clock);
        let first = client.for_account("1");
        let second = client.for_account("2");
        // Unknown: a create's 503 is final.
        assert_eq!(
            create_todo(&first).await.unwrap_err().http_status(),
            Some(503)
        );
        // A 201 without the header leaves the origin not honouring keys: no probe, ever.
        create_todo(&first).await.unwrap();
        script.sent().clear();
        // One account client hears the advertisement; the other's create retries on it.
        advertise(&first, &script).await;
        script
            .answers
            .lock()
            .unwrap()
            .extend([(503, vec![], "{}"), (201, vec![], "{}")]);
        create_todo(&second).await.unwrap();
        // A 2xx without the header, to any request, withdraws it.
        script.answers.lock().unwrap().extend([
            (200, vec![], "{}"),
            (503, vec![], "{}"),
            (201, vec![], "{}"),
        ]);
        get(&second, 1).await.unwrap();
        assert_eq!(
            create_todo(&first).await.unwrap_err().http_status(),
            Some(503)
        );
        let sent = script.sent();
        let paths: Vec<_> = sent.iter().map(|request| request.path.as_str()).collect();
        assert_eq!(
            paths,
            [
                "/1/projects/1.json",
                "/2/todolists/7/todos.json",
                "/2/todolists/7/todos.json",
                "/2/projects/1.json",
                "/1/todolists/7/todos.json",
            ]
        );
        assert_eq!(
            sent[1].header("idempotency-key"),
            sent[2].header("idempotency-key")
        );
    }

    #[tokio::test]
    async fn the_probe_carries_no_key_token_or_caller_header_and_keeps_only_support() {
        let script = Script::new(vec![
            (0, vec![], ""),
            (
                200,
                vec![
                    ("Fresh-After", "v1.probe"),
                    ("Idempotency-Key-Honored", "?1"),
                ],
                "{}",
            ),
            (201, vec![], "{}"),
        ]);
        let clock = ManualClock::new();
        let account = client(script.clone(), &clock).for_account("999");
        account.fresh_after().absorb("v1.a").unwrap();
        let tagged = account.with_request_options(RequestOptions::new().header("X-Tag", "mine"));
        create_todo(&tagged).await.unwrap();
        let sent = script.sent();
        assert_eq!(sent.len(), 3);
        let probe = &sent[1];
        assert_eq!(probe.method, Method::GET);
        assert_eq!(probe.path, "/999/my/profile.json");
        assert_eq!(probe.header("fresh-after"), None);
        assert_eq!(probe.header("cache-control"), None);
        assert_eq!(probe.header("idempotency-key"), None);
        assert_eq!(probe.header("x-tag"), None);
        assert_eq!(sent[2].header("x-tag").as_deref(), Some("mine"));
        assert_eq!(
            sent[0].header("idempotency-key"),
            sent[2].header("idempotency-key")
        );
        // Its token is not the create's to keep.
        assert_eq!(account.fresh_after().tokens(), ["v1.a"]);
    }

    #[tokio::test]
    async fn the_probe_goes_out_once_per_call_on_the_creates_account_and_only_while_unknown() {
        let script = Script::new(vec![
            (0, vec![], ""),
            // The probe fails too: its failure is discarded, and support stays unknown.
            (0, vec![], ""),
            (0, vec![], ""),
            (200, vec![], "{}"),
            (0, vec![], ""),
        ]);
        let clock = ManualClock::new();
        let client = client(script.clone(), &clock);
        for _ in 0..3 {
            let error = create_todo(&client.for_account("1234")).await.unwrap_err();
            assert_eq!(error.code(), ErrorCode::Network);
            assert!(!error.is_retryable());
        }
        // The second probe's 200 left the origin not honouring keys: the third lost
        // response probes nothing.
        let sent = script.sent();
        let paths: Vec<_> = sent.iter().map(|request| request.path.as_str()).collect();
        assert_eq!(
            paths,
            [
                "/1234/todolists/7/todos.json",
                "/1234/my/profile.json",
                "/1234/todolists/7/todos.json",
                "/1234/my/profile.json",
                "/1234/todolists/7/todos.json",
            ]
        );
    }

    #[tokio::test]
    async fn the_probe_goes_out_only_while_the_call_could_still_resend() {
        let clock = ManualClock::new();
        // A client capped at one attempt can never resend: its lost response surfaces
        // unprobed.
        let script = Script::new(vec![(0, vec![], "")]);
        let single = Client::builder(Config {
            max_retries: 1,
            ..config()
        })
        .access_token("token")
        .http_client(script.clone())
        .fresh_after_clock(clock.clock())
        .build()
        .unwrap();
        let error = create_todo(&single.for_account("1234")).await.unwrap_err();
        assert_eq!(error.code(), ErrorCode::Network);
        assert_eq!(script.sent().len(), 1);
        // A timed-out attempt is never retried (SPEC §7's carve-out), so it probes nothing
        // either; a lost response, which a retry could follow, does.
        let script = Script::new(vec![(1, vec![], ""), (0, vec![], ""), (200, vec![], "{}")]);
        let account = client(script.clone(), &clock).for_account("1234");
        let error = create_todo(&account).await.unwrap_err();
        assert!(error.is_timeout());
        assert_eq!(error.idempotency_key().map(str::len), Some(38));
        assert_eq!(script.sent().len(), 1);
        let error = create_todo(&account).await.unwrap_err();
        assert_eq!(error.code(), ErrorCode::Network);
        let sent = script.sent();
        let paths: Vec<_> = sent.iter().map(|request| request.path.as_str()).collect();
        assert_eq!(
            paths,
            [
                "/1234/todolists/7/todos.json",
                "/1234/todolists/7/todos.json",
                "/1234/my/profile.json",
            ]
        );
    }

    /// SPEC §13 "Probe on ambiguity": the probe is one request. A 401 answering it is
    /// discarded with the rest of its answer, never refreshed and replayed as a second
    /// `GetMyProfile`, though the provider could refresh.
    #[tokio::test]
    async fn a_401_on_the_probe_sends_no_second_probe() {
        let script = Script::new(vec![(0, vec![], ""), (401, vec![], "{}")]);
        let account = Client::builder(config())
            .token_provider(Refreshing(AtomicBool::new(false)))
            .http_client(script.clone())
            .build()
            .unwrap()
            .for_account("1234");
        let error = create_todo(&account).await.unwrap_err();
        assert_eq!(error.code(), ErrorCode::Network);
        let sent = script.sent();
        let paths: Vec<_> = sent.iter().map(|request| request.path.as_str()).collect();
        assert_eq!(
            paths,
            ["/1234/todolists/7/todos.json", "/1234/my/profile.json"]
        );
    }

    #[tokio::test]
    async fn no_probe_for_any_status_or_a_request_never_sent() {
        struct Refused(Script);
        #[async_trait]
        impl HttpClient for Refused {
            async fn send(&self, request: Request<Bytes>) -> Result<HttpResponse<Body>, Error> {
                if request.method() == Method::POST && self.0.sent().is_empty() {
                    self.0.sent().push(Sent {
                        method: request.method().clone(),
                        path: request.uri().path().to_string(),
                        headers: request.headers().clone(),
                    });
                    return Err(
                        Error::network(std::io::Error::other("connection refused")).never_sent()
                    );
                }
                self.0.send(request).await
            }
        }
        let refused = Arc::new(Refused(Script::default()));
        let clock = ManualClock::new();
        let account = client(refused.clone(), &clock).for_account("999");
        let error = create_todo(&account).await.unwrap_err();
        assert_eq!(error.code(), ErrorCode::Network);
        assert_eq!(
            refused.0.sent().len(),
            1,
            "nothing was sent, so nothing is ambiguous"
        );
        // A status is an answer, a 5xx too: none of them probes.
        for status in [500, 502, 504, 429, 503, 422, 409] {
            let script = Script::new(vec![(status, vec![], "{}")]);
            let account = client(script.clone(), &clock).for_account("999");
            assert_eq!(
                create_todo(&account).await.unwrap_err().http_status(),
                Some(status)
            );
            assert_eq!(script.sent().len(), 1, "{status}");
        }
    }

    #[tokio::test]
    async fn a_refused_minted_key_is_resent_once_without_it_and_a_callers_never() {
        const UNSUPPORTED: &str = r#"{"error": "no keys here", "code": "idempotency_unsupported"}"#;
        let script = Script::new(vec![
            (400, vec![], UNSUPPORTED),
            (400, vec![], UNSUPPORTED),
            (400, vec![], UNSUPPORTED),
        ]);
        let clock = ManualClock::new();
        let account = client(script.clone(), &clock).for_account("999");
        // The resend is a new request, never itself resent: its own 400 is the answer, and
        // it sent no key to carry.
        let error = create_todo(&account).await.unwrap_err();
        assert_eq!(error.code(), ErrorCode::Validation);
        assert_eq!(error.idempotency_key(), None);
        assert_eq!(script.sent().len(), 2);
        assert!(script.sent()[0].header("idempotency-key").is_some());
        assert_eq!(script.sent()[1].header("idempotency-key"), None);
        let keyed =
            account.with_request_options(RequestOptions::new().header("Idempotency-Key", "mine-1"));
        let error = create_todo(&keyed).await.unwrap_err();
        assert_eq!(error.code(), ErrorCode::Validation);
        assert_eq!(error.idempotency_key(), Some("mine-1"));
        assert_eq!(script.sent().len(), 3);
    }

    #[tokio::test]
    async fn under_an_app_executor_a_refused_minted_key_is_resent_once_without_it() {
        // App answers bodies "{}"; give the 400 its code through a wrapping executor.
        struct Coded(Arc<App>);
        #[async_trait]
        impl RequestExecutor for Coded {
            async fn execute(
                &self,
                request: ExecutorRequest,
            ) -> Result<ExecutorResponse, ExecutorError> {
                let answered = self.0.execute(request).await?;
                Ok(if answered.status == crate::http::StatusCode::BAD_REQUEST {
                    ExecutorResponse::new(
                        answered.status,
                        answered.headers,
                        r#"{"error": "no", "code": "idempotency_unsupported"}"#,
                    )
                } else {
                    answered
                })
            }
        }
        let app = Arc::new(App {
            answers: Mutex::new(vec![(400, vec![]), (201, vec![])].into()),
            seen: Mutex::new(Vec::new()),
        });
        let account = Client::builder(config())
            .executor(Arc::new(Coded(app.clone())))
            .build()
            .unwrap()
            .for_account("999");
        create_todo(&account).await.unwrap();
        let seen = app.seen.lock().unwrap();
        assert_eq!(seen.len(), 2);
        assert!(seen[0].headers.contains_key(IDEMPOTENCY_KEY));
        assert!(!seen[1].headers.contains_key(IDEMPOTENCY_KEY));
        assert!(!seen[1].idempotent);
    }

    #[tokio::test]
    async fn a_keyed_creates_errors_carry_its_key_and_a_lost_answer_is_not_retryable() {
        let script = Script::new(vec![
            (503, vec![], "{}"),
            (0, vec![], ""),
            (200, vec![], "{}"),
            (404, vec![], "{}"),
        ]);
        let clock = ManualClock::new();
        let account = client(script.clone(), &clock).for_account("999");
        let error = create_todo(&account).await.unwrap_err();
        assert_eq!(error.code(), ErrorCode::ApiError);
        assert!(error.is_retryable(), "a 503 keeps its own classification");
        let sent_key = script.sent()[0].header("idempotency-key");
        assert_eq!(error.idempotency_key(), sent_key.as_deref());
        // The lost answer probes; the probe's plain 200 ends it.
        let error = create_todo(&account).await.unwrap_err();
        assert_eq!(error.code(), ErrorCode::Network);
        assert!(!error.is_retryable());
        assert_eq!(
            error.idempotency_key(),
            script.sent()[1].header("idempotency-key").as_deref()
        );
        // Any other request's error carries none.
        let error = update(&account, 1).await.unwrap_err();
        assert_eq!(error.code(), ErrorCode::NotFound);
        assert_eq!(error.idempotency_key(), None);
    }

    #[tokio::test]
    async fn an_outcome_unknown_refusal_names_the_key_and_status() {
        let clock = ManualClock::new();
        for (status, code) in [
            (409, "idempotency_outcome_unknown"),
            (409, "idempotency_unreplayable"),
            (410, "idempotency_key_expired"),
        ] {
            let body = Box::leak(
                format!(r#"{{"error": "may have happened", "code": "{code}"}}"#).into_boxed_str(),
            );
            let script = Script::new(vec![(
                status,
                vec![("Idempotency-Key-Honored", "?1"), ("X-Request-Id", "req-9")],
                body,
            )]);
            let account = client(script.clone(), &clock)
                .for_account("999")
                .with_request_options(RequestOptions::new().header("Idempotency-Key", "\"k-7\""));
            let error = create_todo(&account).await.unwrap_err();
            assert_eq!(error.code(), ErrorCode::OutcomeUnknown, "{code}");
            assert_eq!(error.code().as_str(), "outcome_unknown");
            assert_eq!(error.http_status(), Some(status));
            assert_eq!(error.idempotency_key(), Some("\"k-7\""));
            assert!(!error.is_retryable());
            assert_eq!(error.exit_code(), 7);
            assert_eq!(error.request_id(), Some("req-9"));
            assert_eq!(error.message(), "may have happened");
            assert_eq!(script.sent().len(), 1);
        }
        // The same code on another request maps as its status does.
        let script = Script::new(vec![(
            409,
            vec![],
            r#"{"error": "x", "code": "idempotency_outcome_unknown"}"#,
        )]);
        let account = client(script, &clock).for_account("999");
        let error = update(&account, 1).await.unwrap_err();
        assert_eq!(error.code(), ErrorCode::ApiError);
    }

    /// SPEC §13 "Idempotency Keys": the key is the SDK's, not `configure`'s. A hook that
    /// removes or replaces a create's key, minted or the caller's, is refused with `usage`
    /// before the create is sent: nothing reaches the wire, and nothing is probed.
    #[tokio::test]
    async fn configure_that_removes_or_replaces_a_creates_key_is_refused_and_nothing_is_sent() {
        let clock = ManualClock::new();
        for replaced in [Some("\"other\""), None] {
            for caller in [None, Some("mine-1")] {
                let script = Script::new(vec![(201, vec![], "{}")]);
                let account = client(script.clone(), &clock).for_account("999");
                let mut options = RequestOptions::new();
                if let Some(key) = caller {
                    options = options.header("Idempotency-Key", key);
                }
                let options = options.configure(move |request| match replaced {
                    Some(key) => {
                        request
                            .headers_mut()
                            .insert(IDEMPOTENCY_KEY, HeaderValue::from_static(key));
                    }
                    None => {
                        request.headers_mut().remove(IDEMPOTENCY_KEY);
                    }
                });
                let error = create_todo(&account.with_request_options(options))
                    .await
                    .unwrap_err();
                assert_eq!(error.code(), ErrorCode::Usage, "{replaced:?} {caller:?}");
                assert!(
                    error.message().contains("Idempotency-Key"),
                    "{}",
                    error.message()
                );
                assert!(script.sent().is_empty(), "{replaced:?} {caller:?}");
                assert_eq!(
                    error.idempotency_key(),
                    None,
                    "nothing went out, so no key: {replaced:?} {caller:?}"
                );
            }
        }
        // A hook that leaves the key alone, or writes the same value back, keeps the create
        // resendable under it.
        let script = Script::new(vec![
            (200, vec![("Idempotency-Key-Honored", "?1")], "{}"),
            (503, vec![("Idempotency-Key-Honored", "?1")], "{}"),
            (201, vec![("Idempotency-Key-Honored", "?1")], "{}"),
        ]);
        let account = client(script.clone(), &clock).for_account("999");
        get(&account, 1).await.unwrap();
        let options = RequestOptions::new().configure(|request| {
            request
                .headers_mut()
                .insert("x-tag", HeaderValue::from_static("mine"));
            if let Some(key) = request.headers().get(IDEMPOTENCY_KEY).cloned() {
                request.headers_mut().insert(IDEMPOTENCY_KEY, key);
            }
        });
        create_todo(&account.with_request_options(options))
            .await
            .unwrap();
        let sent = script.sent();
        assert_eq!(sent.len(), 3);
        let keys = keys(&sent[1..]);
        assert!(keys[0].is_some());
        assert_eq!(
            keys[0], keys[1],
            "the retry carried the first attempt's key"
        );
    }

    /// A hook may not add a key to a request that carried none: a read, or the keyless
    /// resend after a minted key was refused `idempotency_unsupported`.
    #[tokio::test]
    async fn configure_that_adds_a_key_is_refused_on_a_read_and_on_the_keyless_resend() {
        let adds = RequestOptions::new().configure(|request| {
            if !request.headers().contains_key(IDEMPOTENCY_KEY) {
                request
                    .headers_mut()
                    .insert(IDEMPOTENCY_KEY, HeaderValue::from_static("\"added\""));
            }
        });
        let clock = ManualClock::new();
        let script = Script::new(vec![(200, vec![], "{}")]);
        let account = client(script.clone(), &clock).for_account("999");
        let error = get(&account.with_request_options(adds.clone()), 1)
            .await
            .unwrap_err();
        assert_eq!(error.code(), ErrorCode::Usage);
        assert!(script.sent().is_empty(), "the read was sent");
        let script = Script::new(vec![
            (
                400,
                vec![],
                r#"{"error": "no keys here", "code": "idempotency_unsupported"}"#,
            ),
            (201, vec![], "{}"),
        ]);
        let account = client(script.clone(), &clock).for_account("999");
        let error = create_todo(&account.with_request_options(adds))
            .await
            .unwrap_err();
        assert_eq!(error.code(), ErrorCode::Usage);
        let sent = script.sent();
        assert_eq!(
            sent.len(),
            1,
            "the keyed create went out, its resend never did"
        );
        assert!(sent[0].header("idempotency-key").is_some());
        assert_eq!(
            error.idempotency_key(),
            sent[0].header("idempotency-key").as_deref(),
            "the refusal carries the key the keyed create sent"
        );
    }

    /// An app executor that answers each request with the next scripted status, headers and
    /// revalidation mark, and records what it was handed.
    struct Marks {
        answers: Mutex<VecDeque<(u16, Headers, bool)>>,
        seen: Mutex<Vec<ExecutorRequest>>,
    }

    #[async_trait]
    impl RequestExecutor for Marks {
        async fn execute(
            &self,
            request: ExecutorRequest,
        ) -> Result<ExecutorResponse, ExecutorError> {
            self.seen.lock().unwrap().push(request);
            let (status, headers, not_modified) = self.answers.lock().unwrap().pop_front().unwrap();
            let mut map = HeaderMap::new();
            for (name, value) in headers {
                map.append(name, HeaderValue::from_static(value));
            }
            let response = ExecutorResponse::new(
                crate::http::StatusCode::from_u16(status).unwrap(),
                map,
                "{}",
            );
            Ok(if not_modified {
                response.with_not_modified()
            } else {
                response
            })
        }
    }

    /// SPEC §13 "Support, per origin": a cache-only read's answer came from a store, so it
    /// neither advertises nor withdraws support; a store-resolved 304 (a GET's 2xx marked
    /// `not_modified`) replays old headers, so it can advertise but never withdraw. The mark
    /// is read only on a GET answered 2xx: on a create's 2xx it is ignored, and that 2xx
    /// withdraws as any other does.
    #[tokio::test]
    async fn a_cache_only_answer_leaves_support_and_a_resolved_304_never_withdraws_it() {
        let honoured: Headers = vec![("Idempotency-Key-Honored", "?1")];
        let app = Arc::new(Marks {
            answers: Mutex::new(
                vec![
                    // A cache-only answer advertising: support stays unknown.
                    (200, honoured.clone(), false),
                    (201, vec![], false),
                    // Advertised by a live answer.
                    (200, honoured.clone(), false),
                    // A cache-only plain 200, then a GET's resolved 304: neither withdraws.
                    (200, vec![], false),
                    (200, vec![], true),
                    (201, vec![], true),
                    // A create's 2xx marked not_modified is no revalidation: it withdraws.
                    (201, vec![], false),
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
        let cache_only = account
            .with_request_options(RequestOptions::new().header("Cache-Control", "only-if-cached"));
        get(&cache_only, 1).await.unwrap();
        create_todo(&account).await.unwrap();
        get(&account, 1).await.unwrap();
        get(&cache_only, 1).await.unwrap();
        get(&account, 1).await.unwrap();
        create_todo(&account).await.unwrap();
        create_todo(&account).await.unwrap();
        let seen = app.seen.lock().unwrap();
        assert_eq!(seen.len(), 7);
        assert!(
            !seen[1].idempotent,
            "a cache-only answer's advertisement is a store's, not the origin's"
        );
        assert!(
            seen[5].idempotent,
            "neither a cache-only 200 nor a resolved 304 withdrew support"
        );
        assert!(
            !seen[6].idempotent,
            "a create's 2xx withdrew it, its not_modified mark ignored"
        );
    }

    /// A configure hook that keeps a create's key on its first keyed attempt and does
    /// `retry` to it on every later one. A request without a key passes untouched.
    fn changes_the_key_on_a_retry(retry: Option<&'static str>) -> RequestOptions {
        let attempts = Arc::new(std::sync::atomic::AtomicUsize::new(0));
        RequestOptions::new().configure(move |request| {
            if request.headers().contains_key(IDEMPOTENCY_KEY)
                && attempts.fetch_add(1, Ordering::SeqCst) > 0
            {
                match retry {
                    Some(key) => {
                        request
                            .headers_mut()
                            .insert(IDEMPOTENCY_KEY, HeaderValue::from_static(key));
                    }
                    None => {
                        request.headers_mut().remove(IDEMPOTENCY_KEY);
                    }
                }
            }
        })
    }

    fn posts(sent: &[Sent]) -> Vec<&Sent> {
        sent.iter()
            .filter(|request| request.method == Method::POST)
            .collect()
    }

    fn busy_then_created() -> Arc<Script> {
        Script::new(vec![
            (200, vec![("Idempotency-Key-Honored", "?1")], "{}"),
            (503, vec![("Idempotency-Key-Honored", "?1")], "{}"),
            (201, vec![("Idempotency-Key-Honored", "?1")], "{}"),
        ])
    }

    /// SPEC §13 "Idempotency Keys": a hook that changes or removes the key only on a retry
    /// is refused there with `usage`: exactly one create reached the wire, and nothing more
    /// is sent, neither the retry nor a probe.
    #[tokio::test(start_paused = true)]
    async fn a_retry_whose_key_configure_changed_is_refused_and_never_sent() {
        let clock = ManualClock::new();
        for retry in [Some("\"other\""), None] {
            let script = busy_then_created();
            let account = client(script.clone(), &clock).for_account("999");
            get(&account, 1).await.unwrap();
            let error =
                create_todo(&account.with_request_options(changes_the_key_on_a_retry(retry)))
                    .await
                    .unwrap_err();
            assert_eq!(error.code(), ErrorCode::Usage, "{retry:?}");
            let sent = script.sent();
            assert_eq!(sent.len(), 2, "{retry:?}");
            assert_eq!(
                posts(&sent).len(),
                1,
                "the changed retry was sent: {retry:?}"
            );
            assert_eq!(
                error.idempotency_key(),
                posts(&sent)[0].header("idempotency-key").as_deref(),
                "the refusal carries the key attempt 1 sent: {retry:?}"
            );
        }
    }

    /// The replay after a refreshed 401 runs `configure` too: a hook that changes the key on
    /// it is refused, and the replay is never sent.
    #[tokio::test]
    async fn a_401_replay_whose_key_configure_changed_is_refused_and_never_sent() {
        let script = Script::new(vec![(401, vec![], "{}"), (201, vec![], "{}")]);
        let account = Client::builder(config())
            .token_provider(Refreshing(AtomicBool::new(false)))
            .http_client(script.clone())
            .build()
            .unwrap()
            .for_account("999");
        let error = create_todo(
            &account.with_request_options(changes_the_key_on_a_retry(Some("\"other\""))),
        )
        .await
        .unwrap_err();
        assert_eq!(error.code(), ErrorCode::Usage);
        let sent = script.sent();
        assert_eq!(posts(&sent).len(), 1, "the changed replay was sent");
        assert_eq!(
            error.idempotency_key(),
            posts(&sent)[0].header("idempotency-key").as_deref(),
            "the refusal carries the key the 401'd attempt sent"
        );
    }

    /// An app executor over a [`DefaultExecutor`](crate::executor::DefaultExecutor) that
    /// sends every request with its own options, `configure` included: the default stack
    /// holds the same limit.
    struct Configuring {
        inner: crate::executor::DefaultExecutor,
        options: RequestOptions,
    }

    #[async_trait]
    impl RequestExecutor for Configuring {
        async fn execute(
            &self,
            mut request: ExecutorRequest,
        ) -> Result<ExecutorResponse, ExecutorError> {
            request.request_options = self.options.clone();
            self.inner.execute(request).await
        }
    }

    fn configuring(script: Arc<Script>, options: RequestOptions) -> AccountClient {
        let clock = ManualClock::new();
        let inner = client(script, &clock).default_executor().unwrap();
        Client::builder(config())
            .executor(Arc::new(Configuring { inner, options }))
            .build()
            .unwrap()
            .for_account("999")
    }

    #[tokio::test(start_paused = true)]
    async fn a_wrapped_default_executor_refuses_a_configure_that_changes_the_key() {
        // Removed on the first attempt: nothing is sent.
        let script = Script::new(vec![(201, vec![], "{}")]);
        let removes = RequestOptions::new().configure(|request| {
            request.headers_mut().remove(IDEMPOTENCY_KEY);
        });
        let error = create_todo(&configuring(script.clone(), removes))
            .await
            .unwrap_err();
        assert_eq!(error.code(), ErrorCode::Usage);
        assert!(script.sent().is_empty(), "the keyless create was sent");
        // Changed on the retry of an honoured create: one create on the wire.
        let script = busy_then_created();
        let account = configuring(
            script.clone(),
            changes_the_key_on_a_retry(Some("\"other\"")),
        );
        get(&account, 1).await.unwrap();
        let error = create_todo(&account).await.unwrap_err();
        assert_eq!(error.code(), ErrorCode::Usage);
        let sent = script.sent();
        assert_eq!(sent.len(), 2);
        assert_eq!(posts(&sent).len(), 1, "the changed retry was sent");
    }

    /// SPEC §13 "Cache Policy and Reactive Reads": a read is cache-only by the request as
    /// configured, not only by the caller's headers. A hook adding `only-if-cached` makes the
    /// answer a store's (here a transport stub stands in for one): it captures no token,
    /// leaves support as it was, and never confirms `require`.
    #[tokio::test]
    async fn a_read_configure_made_cache_only_captures_changes_and_confirms_nothing() {
        let stored: Answer = (
            200,
            vec![
                ("Fresh-After", "v1.cached"),
                ("Freshness", "fresh"),
                ("Idempotency-Key-Honored", "?1"),
            ],
            "{}",
        );
        let script = Script::new(vec![(201, vec![], "{}"), stored.clone(), stored]);
        let clock = ManualClock::new();
        let account = client(script.clone(), &clock).for_account("999");
        // A live 2xx without the header: support withdrawn.
        create_todo(&account).await.unwrap();
        let support = &account.shared().idempotency;
        assert!(!support.honoured() && !support.unknown());
        account.fresh_after().absorb("v1.a").unwrap();
        let cache_only = RequestOptions::new().configure(|request| {
            request.headers_mut().insert(
                crate::http::header::CACHE_CONTROL,
                HeaderValue::from_static("only-if-cached"),
            );
        });
        get(&account.with_request_options(cache_only.clone()), 1)
            .await
            .unwrap();
        assert_eq!(account.fresh_after().tokens(), ["v1.a"]);
        assert!(!support.honoured() && !support.unknown());
        let error = get(
            &account.with_request_options(cache_only.freshness(FreshnessMode::Require)),
            1,
        )
        .await
        .unwrap_err();
        assert_eq!(error.code(), ErrorCode::NotConfirmed);
        assert_eq!(error.freshness(), Some(Freshness::Unknown));
        assert_eq!(account.fresh_after().tokens(), ["v1.a"]);
        assert!(!support.honoured() && !support.unknown());
        assert_eq!(script.sent().len(), 3);
    }

    /// SPEC §13: only a GET or HEAD can be cache-only. A write sent with a caller's
    /// `only-if-cached` reached the origin, so its answer's `Fresh-After` is captured and
    /// its support observation counts; the caller's header still goes out unchanged.
    fn only_if_cached(account: &AccountClient) -> AccountClient {
        account
            .with_request_options(RequestOptions::new().header("Cache-Control", "only-if-cached"))
    }

    fn sent_only_if_cached(script: &Script, count: usize) {
        let sent = script.sent();
        assert_eq!(sent.len(), count);
        for request in sent.iter() {
            assert_eq!(
                request.header("cache-control").as_deref(),
                Some("only-if-cached")
            );
        }
    }

    #[tokio::test]
    async fn a_put_carrying_only_if_cached_captures_its_token() {
        let script = Script::new(vec![(200, vec![("Fresh-After", "v1.put")], "{}")]);
        let clock = ManualClock::new();
        let account = client(script.clone(), &clock).for_account("999");
        update(&only_if_cached(&account), 1).await.unwrap();
        assert_eq!(account.fresh_after().tokens(), ["v1.put"]);
        let support = &account.shared().idempotency;
        assert!(
            !support.honoured() && !support.unknown(),
            "a PUT's plain 2xx withdraws"
        );
        sent_only_if_cached(&script, 1);
    }

    #[tokio::test]
    async fn a_post_carrying_only_if_cached_captures_its_token_and_grants_support() {
        let script = Script::new(vec![(
            201,
            vec![
                ("Fresh-After", "v1.post"),
                ("Idempotency-Key-Honored", "?1"),
            ],
            "{}",
        )]);
        let clock = ManualClock::new();
        let account = client(script.clone(), &clock).for_account("999");
        create_todo(&only_if_cached(&account)).await.unwrap();
        assert_eq!(account.fresh_after().tokens(), ["v1.post"]);
        assert!(account.shared().idempotency.honoured());
        sent_only_if_cached(&script, 1);
    }

    #[tokio::test]
    async fn a_posts_plain_2xx_carrying_only_if_cached_withdraws_support() {
        let script = Script::new(vec![(201, vec![], "{}")]);
        let clock = ManualClock::new();
        let account = client(script.clone(), &clock).for_account("999");
        let support = &account.shared().idempotency;
        support.observe(
            crate::http::StatusCode::OK,
            &{
                let mut headers = HeaderMap::new();
                headers.insert("Idempotency-Key-Honored", HeaderValue::from_static("?1"));
                headers
            },
            false,
        );
        assert!(support.honoured());
        create_todo(&only_if_cached(&account)).await.unwrap();
        assert!(!support.honoured() && !support.unknown());
        sent_only_if_cached(&script, 1);
    }

    /// The same through an app executor, which classifies from the request it is handed.
    #[tokio::test]
    async fn through_an_app_executor_a_write_carrying_only_if_cached_still_captures() {
        let app = Arc::new(App {
            answers: Mutex::new(
                vec![
                    (200, vec![("Fresh-After", "v1.put")]),
                    (
                        201,
                        vec![
                            ("Fresh-After", "v1.post"),
                            ("Idempotency-Key-Honored", "?1"),
                        ],
                    ),
                    (201, vec![]),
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
        let support = &account.shared().idempotency;
        let cached = account
            .with_request_options(RequestOptions::new().header("Cache-Control", "only-if-cached"));
        update(&cached, 1).await.unwrap();
        assert_eq!(account.fresh_after().tokens(), ["v1.put"]);
        assert!(!support.honoured() && !support.unknown());
        create_todo(&cached).await.unwrap();
        assert_eq!(account.fresh_after().tokens(), ["v1.put", "v1.post"]);
        assert!(support.honoured());
        create_todo(&cached).await.unwrap();
        assert!(!support.honoured() && !support.unknown());
        let seen = app.seen.lock().unwrap();
        assert_eq!(seen.len(), 3);
        for request in seen.iter() {
            assert_eq!(
                request
                    .headers
                    .get(crate::http::header::CACHE_CONTROL)
                    .unwrap(),
                "only-if-cached"
            );
        }
    }

    /// Decodes a create's answer as the generated services do.
    async fn create_todo_decoded(account: &AccountClient) -> Result<serde_json::Value, Error> {
        account
            .send(account.operation(&routes::CREATE_TODO, &[&7]))
            .await
    }

    /// SPEC §13: a keyed create's 2xx whose body does not decode is a lost answer, so its
    /// error carries the key the answering request sent. The keyless resend's own answer
    /// carries none, and neither does a PUT's or an idempotent POST's.
    #[tokio::test]
    async fn a_keyed_creates_undecodable_answer_carries_the_key_it_sent() {
        const UNSUPPORTED: &str = r#"{"error": "no keys here", "code": "idempotency_unsupported"}"#;
        let script = Script::new(vec![
            (201, vec![], "<html>"),
            (400, vec![], UNSUPPORTED),
            (201, vec![], "<html>"),
            (200, vec![], "<html>"),
            (200, vec![], "<html>"),
        ]);
        let clock = ManualClock::new();
        let account = client(script.clone(), &clock).for_account("999");
        let error = create_todo_decoded(&account).await.unwrap_err();
        assert!(error.message().contains("malformed response"), "{error:?}");
        let sent_key = script.sent()[0].header("idempotency-key");
        assert!(sent_key.is_some());
        assert_eq!(error.idempotency_key(), sent_key.as_deref());
        // The keyless resend's own answer: no key went out on it.
        let error = create_todo_decoded(&account).await.unwrap_err();
        assert!(error.message().contains("malformed response"), "{error:?}");
        assert_eq!(script.sent()[2].header("idempotency-key"), None);
        assert_eq!(error.idempotency_key(), None);
        let error = account
            .send::<serde_json::Value>(account.operation(&routes::UPDATE_PROJECT, &[&1]))
            .await
            .unwrap_err();
        assert!(error.message().contains("malformed response"), "{error:?}");
        assert_eq!(error.idempotency_key(), None);
        let error = account
            .send::<serde_json::Value>(account.operation(&routes::CREATE_BOOKMARK, &[&1]))
            .await
            .unwrap_err();
        assert!(error.message().contains("malformed response"), "{error:?}");
        assert_eq!(error.idempotency_key(), None);
        let sent = script.sent();
        assert_eq!(sent.len(), 5);
        assert_eq!(sent[4].header("idempotency-key"), None);
    }

    /// The same under an app executor, whose answer is decoded after `execute` returns.
    #[tokio::test]
    async fn under_an_app_executor_a_keyed_creates_undecodable_answer_carries_its_key() {
        struct Garbled(Arc<App>);
        #[async_trait]
        impl RequestExecutor for Garbled {
            async fn execute(
                &self,
                request: ExecutorRequest,
            ) -> Result<ExecutorResponse, ExecutorError> {
                let answered = self.0.execute(request).await?;
                Ok(ExecutorResponse::new(
                    answered.status,
                    answered.headers,
                    "<html>",
                ))
            }
        }
        let app = Arc::new(App {
            answers: Mutex::new(vec![(201, vec![])].into()),
            seen: Mutex::new(Vec::new()),
        });
        let account = Client::builder(config())
            .executor(Arc::new(Garbled(app.clone())))
            .build()
            .unwrap()
            .for_account("999");
        let error = create_todo_decoded(&account).await.unwrap_err();
        assert!(error.message().contains("malformed response"), "{error:?}");
        let seen = app.seen.lock().unwrap();
        let sent_key = seen[0]
            .headers
            .get(IDEMPOTENCY_KEY)
            .unwrap()
            .to_str()
            .unwrap();
        assert_eq!(error.idempotency_key(), Some(sent_key));
    }

    /// A 201 whose body breaks while it is read, or arrives empty, fails inside the send,
    /// where every keyed create's error already gains the key it sent.
    #[tokio::test]
    async fn a_keyed_creates_body_that_fails_to_read_carries_the_key_it_sent() {
        struct Broken(Script);
        #[async_trait]
        impl HttpClient for Broken {
            async fn send(&self, request: Request<Bytes>) -> Result<HttpResponse<Body>, Error> {
                let answered = self.0.send(request).await?;
                let (parts, _) = answered.into_parts();
                let stream = futures_util::stream::once(async {
                    Err(Error::network(std::io::Error::other("reset mid-body")))
                });
                Ok(HttpResponse::from_parts(
                    parts,
                    Body::from_stream(stream, None),
                ))
            }
        }
        let transport = Arc::new(Broken(Script::default()));
        transport
            .0
            .answers
            .lock()
            .unwrap()
            .extend([(201, vec![], "{}"), (201, vec![], "{}")]);
        let clock = ManualClock::new();
        let account = client(transport.clone(), &clock).for_account("999");
        let error = create_todo_decoded(&account).await.unwrap_err();
        let sent_key = transport.0.sent()[0].header("idempotency-key");
        assert!(sent_key.is_some());
        assert_eq!(error.idempotency_key(), sent_key.as_deref(), "{error:?}");
        let script = Script::new(vec![(201, vec![], "")]);
        let account = client(script.clone(), &clock).for_account("999");
        let error = create_todo_decoded(&account).await.unwrap_err();
        assert!(error.message().contains("empty body"), "{error:?}");
        assert_eq!(
            error.idempotency_key(),
            script.sent()[0].header("idempotency-key").as_deref()
        );
    }

    const BLOB: &str = "https://3.basecampapi.com/999/blobs/abcd/download/logo.png";

    /// SPEC §13 "Support, per origin": a download's hop 1 is an API-origin response like any
    /// other. `?1` at any status grants support; a 2xx without it withdraws it.
    #[tokio::test]
    async fn a_download_hop_one_answer_updates_support() {
        let script = Script::new(vec![
            (404, vec![("Idempotency-Key-Honored", "?1")], "{}"),
            (200, vec![("Content-Type", "image/png")], "pixels"),
        ]);
        let clock = ManualClock::new();
        let account = client(script, &clock).for_account("999");
        let support = &account.shared().idempotency;
        assert!(support.unknown());
        let error = account.download_url(BLOB).await.unwrap_err();
        assert_eq!(error.http_status(), Some(404));
        assert!(support.honoured(), "an error status advertising grants");
        account.download_url(BLOB).await.unwrap();
        assert!(
            !support.honoured() && !support.unknown(),
            "a 2xx without the header withdraws"
        );
    }

    /// The same through an app executor, whose resolved 304 (a 2xx marked `not_modified`)
    /// replays old headers and so never withdraws.
    #[tokio::test]
    async fn a_download_hop_one_answer_updates_support_through_an_executor() {
        let app = Arc::new(Marks {
            answers: Mutex::new(
                vec![
                    (404, vec![("Idempotency-Key-Honored", "?1")], false),
                    (200, vec![], true),
                    (200, vec![], false),
                ]
                .into(),
            ),
            seen: Mutex::new(Vec::new()),
        });
        let account = Client::builder(config())
            .executor(app)
            .build()
            .unwrap()
            .for_account("999");
        let support = &account.shared().idempotency;
        account.download_url(BLOB).await.unwrap_err();
        assert!(support.honoured(), "an error status advertising grants");
        account.download_url(BLOB).await.unwrap();
        assert!(support.honoured(), "a resolved 304 never withdraws");
        account.download_url(BLOB).await.unwrap();
        assert!(
            !support.honoured() && !support.unknown(),
            "a live 2xx without the header withdraws"
        );
    }
}
