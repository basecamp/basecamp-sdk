//! SPEC §25: URL resolution.
//!
//! Native apps get Basecamp URLs they did not ask for: a tapped deep link, a push
//! notification's target, an `app_url` in a response. [`AccountClient::resolve_url`] answers
//! one question about such a URL, offline and without guessing: which modeled read does it
//! address? Either a [`ResourceRef`] naming the kind, the generated operation and the ids it
//! takes, or the reason it addresses nothing this client can read.
//!
//! The paths it knows come from the generated route table (`resource_routes_gen.rs`, emitted
//! from the spec's `@basecampResourceRoute` traits by `scripts/generate-resource-routes`);
//! this module is only the matching algorithm. It sends nothing, reads nothing and calls no
//! hook.

use std::collections::HashSet;

use url::Url;

use crate::client::AccountClient;
use crate::error::Error;
use crate::resource_routes_gen::{RESOURCE_ORIGIN_FAMILIES, RESOURCE_ROUTES};
use crate::security::{ConfigRefusal, checked_development_host, is_development_host};

pub use crate::resource_routes_gen::ResourceKind;

/// What a URL turned out to be (SPEC §25 "Result"). Every outcome is a value; only a
/// malformed caller origin is an error, from [`AccountClient::resolve_url`] itself.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum ResolvedUrl {
    /// The URL addresses a modeled read.
    Resource(ResourceRef),
    /// An address in an account other than this client's. Hand it to that account's client;
    /// it is never resolved against this one.
    OtherAccount {
        /// The account the path names, as bc3 writes it in a path: its decimal id,
        /// zero-padded to seven digits (`0001234`).
        account_id: String,
    },
    /// This client's Basecamp, but no modeled read: a collection page, an `edit` page, a
    /// path whose read needs an id it lacks. Open it in a web view.
    Unrecognized {
        /// The account the path names, when it named this client's account.
        account_id: Option<String>,
    },
    /// Not on one of this client's Basecamp origins.
    Foreign,
    /// Not a URL the resolver will read.
    Invalid,
}

impl ResolvedUrl {
    /// The account the path names, as bc3 writes it in a path, for every outcome that has one.
    pub fn account_id(&self) -> Option<&str> {
        match self {
            ResolvedUrl::Resource(r) => Some(r.account_id()),
            ResolvedUrl::OtherAccount { account_id } => Some(account_id),
            ResolvedUrl::Unrecognized { account_id } => account_id.as_deref(),
            ResolvedUrl::Foreign | ResolvedUrl::Invalid => None,
        }
    }
}

/// A modeled read and the ids it takes. It is the address the URL spells, not a promise that
/// the record exists: the read finds out.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ResourceRef {
    kind: ResourceKind,
    account_id: String,
    bucket_id: Option<i64>,
    params: Vec<ResourceParam>,
    anchor: Option<i64>,
    has_unapplied_query: bool,
}

impl ResourceRef {
    /// The kind of resource addressed.
    pub fn kind(&self) -> ResourceKind {
        self.kind
    }

    /// The id of the generated operation that reads it (`"GetTodo"`).
    pub fn operation(&self) -> &'static str {
        self.kind.operation()
    }

    /// The account the path names, zero-padded to seven digits as bc3 writes it.
    pub fn account_id(&self) -> &str {
        &self.account_id
    }

    /// The project the URL is scoped by (its `{bucketId}`), or `None` when it names none. A
    /// project's own id is its `projectId` param.
    pub fn bucket_id(&self) -> Option<i64> {
        self.bucket_id
    }

    /// The operation's path labels other than `accountId`, in the operation's order, named
    /// as the operation names them (`todoId`).
    pub fn params(&self) -> &[ResourceParam] {
        &self.params
    }

    /// The integer label `name`, when the reference has one.
    pub fn id(&self, name: &str) -> Option<i64> {
        self.params
            .iter()
            .find(|p| p.name == name)
            .and_then(|p| match p.value {
                ResourceParamValue::Id(id) => Some(id),
                ResourceParamValue::Date(_) => None,
            })
    }

    /// The date label `name` as `YYYY-MM-DD` (only `GetScheduleEntryOccurrence`'s `date`),
    /// when the reference has one.
    pub fn date(&self, name: &str) -> Option<&str> {
        self.params
            .iter()
            .find(|p| p.name == name)
            .and_then(|p| match &p.value {
                ResourceParamValue::Date(date) => Some(date.as_str()),
                ResourceParamValue::Id(_) => None,
            })
    }

    /// The recording the page was opened scrolled to (`#__recording_<id>`): an unverified focus
    /// id of unknown kind, which `GetRecording` reads. `None` when the URL has none.
    pub fn anchor(&self) -> Option<i64> {
        self.anchor
    }

    /// True when the URL carried a non-empty query and the read is one a query may filter or
    /// page (an account page or a listing): the reference names the read unfiltered, so a
    /// caller that cannot apply the query itself should open the URL instead (SPEC.md §25
    /// "Unapplied queries"). The query itself is not carried.
    pub fn has_unapplied_query(&self) -> bool {
        self.has_unapplied_query
    }
}

/// One label of a [`ResourceRef`].
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ResourceParam {
    name: &'static str,
    value: ResourceParamValue,
}

impl ResourceParam {
    /// The label's name, as the operation names it (`todoId`).
    pub fn name(&self) -> &'static str {
        self.name
    }

    /// The label's value.
    pub fn value(&self) -> &ResourceParamValue {
        &self.value
    }
}

/// A label's value: an id, or a calendar date.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum ResourceParamValue {
    /// An id from 1 to 2^53 − 1.
    Id(i64),
    /// A calendar date written `YYYY-MM-DD`, as the generated read takes it.
    Date(String),
}

/// One label of a route: its name, and whether it is a date rather than an id.
#[derive(Debug)]
pub(crate) struct ResourceLabel {
    pub(crate) name: &'static str,
    pub(crate) date: bool,
}

/// One kind's row of the generated route table.
#[derive(Debug)]
pub(crate) struct ResourceRoute {
    pub(crate) kind: ResourceKind,
    pub(crate) labels: &'static [ResourceLabel],
    pub(crate) paths: &'static [&'static str],
    /// A query on the URL may change what the read returns.
    pub(crate) query_filters: bool,
}

/// 2^53 − 1, the largest id every SDK's generated reads take without rounding.
const MAX_RESOLVED_ID: u64 = (1 << 53) - 1;

/// An origin with its scheme and host lowercased and its port always written.
pub(crate) type Origin = (String, String, u16);

impl AccountClient {
    /// Resolves `url` to the modeled read it addresses, by SPEC §25's algorithm.
    ///
    /// URLs on the base URL's origin resolve, and on every origin of its family: a client on
    /// any production host (`https://3.basecampapi.com`, `https://api.basecamp.com`,
    /// `https://3.basecamp.com`, `https://app.basecamp.com`, each on the default port)
    /// accepts all four. Hosts are names or dotted IPv4 literals, read as written: a base URL
    /// on an IPv6 literal contributes no origin of its own (only a listed one can). So do the client's
    /// [web origins](crate::ClientBuilder::web_origins), which is where a staging or local
    /// bc3's app origin belongs. `origins` adds others for this call; each must be a scheme
    /// and an authority with no path, and use HTTPS unless its host may use plain HTTP under
    /// this client's configuration (localhost, or a
    /// [development host](crate::ClientBuilder::development_http_hosts)).
    ///
    /// Pure and synchronous: it sends nothing, reads nothing and calls no hook.
    ///
    /// # Errors
    ///
    /// A `usage` error, before `url` is read, for a malformed entry of `origins`. Every
    /// outcome for `url` itself is a [`ResolvedUrl`].
    pub fn resolve_url(&self, url: &str, origins: &[&str]) -> Result<ResolvedUrl, Error> {
        let mut accepted = accepted_origins(&self.config().base_url, &self.shared().web_origins);
        for raw in origins {
            accepted.insert(listed_origin(
                raw,
                &self.shared().development_http_hosts,
                "resolver origin refused",
            )?);
        }
        Ok(resolve(url, &accepted, self.account_id()))
    }
}

/// SPEC §25 `acceptedOrigins`: the base URL's origin, its origin family, and the client's web
/// origins. SPEC §24's links are checked against the same set.
pub(crate) fn accepted_origins(base_url: &str, web_origins: &[Origin]) -> HashSet<Origin> {
    let mut accepted: HashSet<Origin> = web_origins.iter().cloned().collect();
    if let Some(origin) = base_origin(base_url) {
        for family in RESOURCE_ORIGIN_FAMILIES {
            let members: Vec<Origin> = family.iter().filter_map(|m| origin_of(m)).collect();
            if members.contains(&origin) {
                accepted.extend(members);
            }
        }
        accepted.insert(origin);
    }
    accepted
}

/// Checks one [`ClientBuilder::web_origins`](crate::ClientBuilder::web_origins) entry
/// (SPEC.md §24 "Web Origins", §25 `acceptedOrigins`): `None` when it is accepted, or the
/// refusal.
///
/// This is exactly the check [`ClientBuilder::build`](crate::ClientBuilder::build) applies to
/// each web origin, refusing the first one this refuses with a `usage` error, so an app that
/// builds its list at run time can drop what the client would refuse, and cannot drift from
/// it. An origin is a scheme and an authority with no path, on HTTPS unless its host is
/// localhost or one of the development hosts.
///
/// `development_http_hosts` stands for
/// [`ClientBuilder::development_http_hosts`](crate::ClientBuilder::development_http_hosts),
/// and may be empty. Only its entries [`development_http_host_refusal`](crate::development_http_host_refusal)
/// accepts count, compared case-insensitively; the rest are ignored. So an app can pass its
/// unfiltered candidates and get the answer for the client it builds once it has dropped the
/// refused ones.
pub fn web_origin_refusal<S: AsRef<str>>(
    origin: &str,
    development_http_hosts: &[S],
) -> Option<ConfigRefusal> {
    let hosts: Vec<String> = development_http_hosts
        .iter()
        .filter_map(|entry| checked_development_host(entry.as_ref()).ok())
        .collect();
    checked_listed_origin(origin, &hosts)
        .err()
        .map(|fault| fault.refusal(origin))
}

/// Why a listed origin is refused.
enum OriginFault {
    /// Not a scheme and an authority with no path.
    Malformed,
    /// Plain `http` on a host that may not use it.
    Cleartext,
}

impl OriginFault {
    fn refusal(&self, raw: &str) -> ConfigRefusal {
        let reason = match self {
            Self::Malformed => "is not a scheme and authority with no path",
            Self::Cleartext => {
                "uses plain http, which is allowed only for localhost and development hosts"
            }
        };
        ConfigRefusal::new(raw, reason)
    }

    fn error(&self, refused: &str) -> Error {
        Error::usage(match self {
            Self::Malformed => {
                format!("{refused}: it is not a scheme and authority with no path")
            }
            Self::Cleartext => {
                format!("{refused}: plain http is allowed only for localhost and development hosts")
            }
        })
    }
}

/// One listed origin (SPEC §25 `acceptedOrigins` step 3): a scheme and an authority with no
/// path, on HTTPS unless its host may use plain HTTP. `refused` opens the error for any other.
pub(crate) fn listed_origin(
    raw: &str,
    development_hosts: &[String],
    refused: &str,
) -> Result<Origin, Error> {
    checked_listed_origin(raw, development_hosts).map_err(|fault| fault.error(refused))
}

/// The rule behind [`listed_origin`] and [`web_origin_refusal`]; `development_hosts` are
/// already normalized by [`checked_development_host`].
fn checked_listed_origin(raw: &str, development_hosts: &[String]) -> Result<Origin, OriginFault> {
    if has_forbidden_byte(raw) {
        return Err(OriginFault::Malformed);
    }
    let split = split_authority(raw).ok_or(OriginFault::Malformed)?;
    if !(split.rest.is_empty() || split.rest == "/") {
        return Err(OriginFault::Malformed);
    }
    if split.origin.0 != "https" && !permits_cleartext(raw, &split.origin.1, development_hosts) {
        return Err(OriginFault::Cleartext);
    }
    Ok(split.origin)
}

/// A URL's origin, read from the string as written.
pub(crate) fn origin_of(s: &str) -> Option<Origin> {
    split_authority(s).map(|split| split.origin)
}

/// A string as written, split at its authority (step 1b).
struct Split<'a> {
    origin: Origin,
    rest: &'a str,
}

/// Step 1b: the scheme, host and port of a string as written, and what follows the
/// authority; `None` when it is not `http(s)://` and a valid authority.
fn split_authority(s: &str) -> Option<Split<'_>> {
    let prefixed = |prefix: &str| {
        s.get(..prefix.len())
            .filter(|head| head.eq_ignore_ascii_case(prefix))
            .map(|_| &s[prefix.len()..])
    };
    let (scheme, after) = if let Some(after) = prefixed("https://") {
        ("https", after)
    } else {
        ("http", prefixed("http://")?)
    };
    let end = after.find(['/', '?', '#']).unwrap_or(after.len());
    let (authority, rest) = after.split_at(end);
    let (host, port) = match authority.split_once(':') {
        Some((host, port)) => (host, Some(port)),
        None => (authority, None),
    };
    let port = match port {
        Some(port) => parse_port(port)?,
        None if scheme == "https" => 443,
        None => 80,
    };
    valid_host(host).then(|| Split {
        origin: (scheme.to_owned(), host.to_ascii_lowercase(), port),
        rest,
    })
}

/// A port: 1 to 5 ASCII digits naming 1 to 65535.
fn parse_port(p: &str) -> Option<u16> {
    if p.is_empty() || p.len() > 5 || !all_digits(p) {
        return None;
    }
    p.parse::<u16>().ok().filter(|&n| n >= 1)
}

/// One or more dot-separated labels of ASCII letters, digits and `-`, none empty and none
/// starting or ending with `-`.
fn valid_host(h: &str) -> bool {
    !h.is_empty()
        && h.split('.').all(|label| {
            !label.is_empty()
                && !label.starts_with('-')
                && !label.ends_with('-')
                && label
                    .bytes()
                    .all(|c| c.is_ascii_alphanumeric() || c == b'-')
        })
}

fn all_digits(s: &str) -> bool {
    s.bytes().all(|c| c.is_ascii_digit())
}

/// Step 1a: a character at or below U+0020, U+007F, anything non-ASCII, or a backslash.
fn has_forbidden_byte(s: &str) -> bool {
    s.bytes().any(|b| b <= 0x20 || b >= 0x7f || b == b'\\')
}

/// SPEC §25 steps 1 to 8.
fn resolve(raw: &str, accepted: &HashSet<Origin>, account_id: &str) -> ResolvedUrl {
    // Step 1.
    if has_forbidden_byte(raw) {
        return ResolvedUrl::Invalid;
    }
    let Some(split) = split_authority(raw) else {
        return ResolvedUrl::Invalid;
    };
    let (path, fragment) = split.rest.split_once('#').unwrap_or((split.rest, ""));
    let (path, query) = path.split_once('?').unwrap_or((path, ""));
    let bytes = path.as_bytes();
    for (i, &b) in bytes.iter().enumerate() {
        if b == b'%'
            && !(i + 2 < bytes.len()
                && bytes[i + 1].is_ascii_hexdigit()
                && bytes[i + 2].is_ascii_hexdigit())
        {
            return ResolvedUrl::Invalid;
        }
    }

    // Step 2.
    if !accepted.contains(&split.origin) {
        return ResolvedUrl::Foreign;
    }

    // Step 3.
    if path.is_empty() || path == "/" {
        return ResolvedUrl::Unrecognized { account_id: None };
    }
    let path = path.strip_suffix('/').unwrap_or(path);
    let segments: Vec<&str> = path[1..].split('/').collect();
    for seg in &segments {
        let lower = seg.to_ascii_lowercase();
        let dots = lower.replace("%2e", ".");
        if seg.is_empty()
            || dots == "."
            || dots == ".."
            || lower.contains("%2f")
            || lower.contains("%5c")
        {
            return ResolvedUrl::Invalid;
        }
    }

    // Step 4.
    let slug = segments[0];
    if slug.len() < 7 || !all_digits(slug) {
        return ResolvedUrl::Unrecognized { account_id: None };
    }
    let value = slug.trim_start_matches('0');
    if value.is_empty() {
        return ResolvedUrl::Unrecognized { account_id: None };
    }
    let same = value == account_id.trim_start_matches('0');
    // The id as bc3 writes it in a path, padded to seven digits (AccountSlug's "%07d"), so a
    // client built from it addresses the same account.
    let account = format!("{value:0>7}");
    if !same {
        return ResolvedUrl::OtherAccount {
            account_id: account,
        };
    }

    // Step 5.
    let mut rest: Vec<&str> = segments[1..].to_vec();
    let mut has_json = false;
    if let Some(last) = rest.last_mut()
        && let Some(stripped) = last.strip_suffix(".json")
    {
        *last = stripped;
        has_json = true;
    }

    // Step 6.
    for route in RESOURCE_ROUTES {
        for pattern in route.paths {
            let Some(values) = match_path(pattern, &rest, has_json, route.labels) else {
                continue;
            };
            let bucket_id = values.iter().find_map(|(name, value)| match value {
                ResourceParamValue::Id(id) if *name == "bucketId" => Some(*id),
                _ => None,
            });
            let params = route
                .labels
                .iter()
                .filter_map(|label| {
                    values
                        .iter()
                        .find(|(name, _)| *name == label.name)
                        .map(|(_, value)| ResourceParam {
                            name: label.name,
                            value: value.clone(),
                        })
                })
                .collect();
            // Step 7. A fragment directive (":~:text=…") is not part of the
            // anchor; browsers append it and strip it again.
            let focus = fragment.split(":~:").next().unwrap_or("");
            let anchor = focus.strip_prefix("__recording_").and_then(parse_id);
            return ResolvedUrl::Resource(ResourceRef {
                kind: route.kind,
                account_id: account,
                bucket_id,
                params,
                anchor,
                // Step 8. The query is never applied; say so where it may have filtered the read.
                has_unapplied_query: route.query_filters && !query.is_empty(),
            });
        }
    }
    ResolvedUrl::Unrecognized {
        account_id: Some(account),
    }
}

/// Matches segments against one table path (step 6), giving each label's value by name.
fn match_path<'p>(
    pattern: &'p str,
    segments: &[&str],
    has_json: bool,
    labels: &[ResourceLabel],
) -> Option<Vec<(&'p str, ResourceParamValue)>> {
    let parts: Vec<&str> = pattern.split('/').collect();
    if parts.len() != segments.len() || (has_json && pattern.contains('@')) {
        return None;
    }
    let mut values = Vec::new();
    for (part, seg) in parts.iter().zip(segments) {
        if !part.starts_with('{') {
            if part != seg {
                return None;
            }
        } else if let Some((left, right)) = part.split_once('@') {
            let (a, b) = seg.split_once('@')?;
            if b.contains('@') {
                return None;
            }
            values.push(bind_label(left, a, labels)?);
            values.push(bind_label(right, b, labels)?);
        } else {
            values.push(bind_label(part, seg, labels)?);
        }
    }
    Some(values)
}

/// One `{label}` of a table path bound to a segment, when the segment spells its type.
fn bind_label<'p>(
    label: &'p str,
    seg: &str,
    labels: &[ResourceLabel],
) -> Option<(&'p str, ResourceParamValue)> {
    let name = label.strip_prefix('{')?.strip_suffix('}')?;
    let date = labels.iter().any(|l| l.name == name && l.date);
    let value = if date {
        ResourceParamValue::Date(parse_date(seg)?)
    } else {
        ResourceParamValue::Id(parse_id(seg)?)
    };
    Some((name, value))
}

/// The configured base URL's origin, by SPEC §25 "Which configuration it reads": the
/// authority with any userinfo dropped through the last `@`, the host by step 1b's grammar as
/// written (the parsed host would fold `127.1` into `127.0.0.1`, which no URL as written
/// spells), and the port as a decimal number of any width (`000443` is 443). A step-1a byte in
/// the authority, a host outside the grammar (an IPv6 literal) or a port out of range gives
/// none. The path is not read.
fn base_origin(configured: &str) -> Option<Origin> {
    let lower = configured
        .get(..8)
        .unwrap_or(configured)
        .to_ascii_lowercase();
    let prefix = if lower.starts_with("https://") {
        "https://"
    } else if lower.starts_with("http://") {
        "http://"
    } else {
        return None;
    };
    let rest = &configured[prefix.len()..];
    let authority = &rest[..rest.find(['/', '?', '#']).unwrap_or(rest.len())];
    if has_forbidden_byte(authority) {
        return None;
    }
    let authority = authority
        .rsplit_once('@')
        .map_or(authority, |(_, host)| host);
    let rebuilt = match authority.split_once(':') {
        Some((host, digits)) if !digits.is_empty() && all_digits(digits) => {
            format!("{prefix}{host}:{}", digits.trim_start_matches('0'))
        }
        Some(_) => return None,
        None => format!("{prefix}{authority}"),
    };
    split_authority(&rebuilt).map(|split| split.origin)
}

/// Whether a caller origin may use plain `http`: its host, as written and lowercased, is this
/// machine (`localhost`, `*.localhost`, `127.0.0.1`), as Go reads it, so `127.1` is not
/// localhost here; or it is one of the client's development hosts, matched as the transport
/// matches them (on the parsed host, so a host listed as `10.1` is honored as written).
fn permits_cleartext(raw: &str, host: &str, development_hosts: &[String]) -> bool {
    host == "localhost"
        || host == "127.0.0.1"
        || host.ends_with(".localhost")
        || Url::parse(raw).is_ok_and(|url| is_development_host(&url, development_hosts))
}

/// An integer label: ASCII digits, no leading zero, 1 to 2^53 − 1.
fn parse_id(s: &str) -> Option<i64> {
    if s.is_empty() || s.len() > 16 || s.starts_with('0') || !all_digits(s) {
        return None;
    }
    let n: u64 = s.parse().ok()?;
    if n > MAX_RESOLVED_ID {
        return None;
    }
    i64::try_from(n).ok()
}

/// The date label: `YYYYMMDD` or `YYYY-MM-DD` naming a real proleptic Gregorian date in
/// years 0001 to 9999, written `YYYY-MM-DD`.
fn parse_date(text: &str) -> Option<String> {
    let bytes = text.as_bytes();
    let (yyyy, mm, dd) = if bytes.len() == 8 && all_digits(text) {
        (&text[0..4], &text[4..6], &text[6..8])
    } else if bytes.len() == 10 && bytes[4] == b'-' && bytes[7] == b'-' {
        (&text[0..4], &text[5..7], &text[8..10])
    } else {
        return None;
    };
    if !(all_digits(yyyy) && all_digits(mm) && all_digits(dd)) {
        return None;
    }
    let year = yyyy.parse::<i16>().ok()?;
    if year < 1 {
        return None;
    }
    jiff::civil::Date::new(year, mm.parse().ok()?, dd.parse().ok()?).ok()?;
    Some(format!("{yyyy}-{mm}-{dd}"))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ids_are_digits_with_no_leading_zero_up_to_2_53_minus_1() {
        assert_eq!(parse_id("1"), Some(1));
        assert_eq!(parse_id("9007199254740991"), Some(9_007_199_254_740_991));
        for refused in [
            "",
            "0",
            "01",
            "9007199254740992",
            "12345678901234567",
            "1a",
            "-1",
            "+1",
        ] {
            assert_eq!(parse_id(refused), None, "{refused}");
        }
    }

    #[test]
    fn dates_read_both_spellings_and_only_real_days() {
        assert_eq!(parse_date("20240229").as_deref(), Some("2024-02-29"));
        assert_eq!(parse_date("2024-02-29").as_deref(), Some("2024-02-29"));
        assert_eq!(parse_date("0001-01-01").as_deref(), Some("0001-01-01"));
        for refused in [
            "20230229",
            "2023-02-29",
            "00000101",
            "2024-13-01",
            "2024-1-01",
            "2024/02/29",
            "202402290",
            "2024-02-2x",
            "1900-02-29",
        ] {
            assert_eq!(parse_date(refused), None, "{refused}");
        }
    }

    #[test]
    fn an_authority_is_a_host_and_an_optional_port() {
        let split = split_authority("HTTPS://App.Basecamp.com:0443/x").unwrap();
        assert_eq!(
            split.origin,
            ("https".into(), "app.basecamp.com".into(), 443)
        );
        assert_eq!(split.rest, "/x");
        for refused in [
            "https://",
            "https://a..b",
            "https://-a.b",
            "https://a-.b",
            "https://a.b:0",
            "https://a.b:65536",
            "https://a.b:",
            "https://a.b:1:2",
            "https://u@a.b",
            "https://[::1]",
            "https://a%2eb",
            "ftp://a.b",
        ] {
            assert!(split_authority(refused).is_none(), "{refused}");
        }
    }

    #[test]
    fn every_kind_names_its_operation() {
        for route in RESOURCE_ROUTES {
            // A read: a record's Get, or a listing's (SPEC.md §25 "Listings").
            assert!(
                ["Get", "List"]
                    .iter()
                    .any(|verb| route.kind.operation().starts_with(verb)),
                "{}",
                route.kind.as_str()
            );
            assert!(!route.paths.is_empty());
        }
    }
}
