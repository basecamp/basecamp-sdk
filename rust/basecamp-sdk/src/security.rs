//! SPEC §9: HTTPS enforcement, origin comparison and redaction.

use url::Url;

use crate::error::Error;
use crate::http::{HeaderMap, HeaderValue};

/// The headers that are replaced with `[REDACTED]` before anything is logged or formatted.
pub const SENSITIVE_HEADERS: &[&str] = &["authorization", "cookie", "set-cookie", "x-csrf-token"];

/// Refuses a URL that would carry credentials over plain HTTP, unless it is on this machine.
pub fn require_secure_endpoint(url: &Url) -> Result<(), Error> {
    require_secure_endpoint_allowing(url, &[])
}

/// [`require_secure_endpoint`] for a client that lists development hosts: plain HTTP is
/// also accepted on one of those, which must already be normalized by
/// [`development_host`].
pub(crate) fn require_secure_endpoint_allowing(
    url: &Url,
    development_hosts: &[String],
) -> Result<(), Error> {
    if url.scheme() == "https" || permits_cleartext(url, development_hosts) {
        Ok(())
    } else {
        Err(Error::usage(format!(
            "{} must use HTTPS or be a localhost URL",
            redact_url(url)
        )))
    }
}

/// Whether `url` may be spoken to over plain `http`: it is `http`, and its host is on this
/// machine ([`is_localhost`]) or is exactly one of `development_hosts` — the hosts a client
/// was built with through
/// [`ClientBuilder::development_http_hosts`](crate::ClientBuilder::development_http_hosts),
/// already normalized. The match is exact and case-insensitive, on the host the URL parser
/// (the one the transport dials with) reads, at any port: no wildcard, no suffix rule.
///
/// This is an exemption from HTTPS only. It says nothing about origin: every same-origin
/// check still applies to a listed host as to any other.
pub(crate) fn permits_cleartext(url: &Url, development_hosts: &[String]) -> bool {
    url.scheme() == "http" && (is_localhost(url) || is_development_host(url, development_hosts))
}

/// Whether the URL's host is exactly one of the (normalized) development hosts.
pub(crate) fn is_development_host(url: &Url, development_hosts: &[String]) -> bool {
    match url.host() {
        Some(url::Host::Domain(_) | url::Host::Ipv4(_)) => url.host_str().is_some_and(|host| {
            let host = host.to_ascii_lowercase();
            development_hosts.contains(&host)
        }),
        _ => false,
    }
}

/// A configuration entry [`ClientBuilder::build`](crate::ClientBuilder::build) refuses: the
/// entry as given and why, as [`development_http_host_refusal`] and
/// [`web_origin_refusal`](crate::web_origin_refusal) report it.
///
/// Displays as `"<entry>": <reason>`.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ConfigRefusal {
    /// The entry exactly as it was given.
    pub entry: String,
    /// Why it is refused, for a person to read.
    pub reason: String,
}

impl ConfigRefusal {
    pub(crate) fn new(entry: &str, reason: &str) -> Self {
        Self {
            entry: entry.to_string(),
            reason: reason.to_string(),
        }
    }
}

impl std::fmt::Display for ConfigRefusal {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        write!(f, "{:?}: {}", self.entry, self.reason)
    }
}

impl std::error::Error for ConfigRefusal {}

/// Why a development-host entry is refused: the one reason every malformed entry gets.
const DEVELOPMENT_HOST_REASON: &str =
    "must be a bare host name or IPv4 address: no scheme, port, path, userinfo or wildcard";

/// Checks one [`ClientBuilder::development_http_hosts`](crate::ClientBuilder::development_http_hosts)
/// entry (SPEC.md §9 "Development Hosts"): `None` when it is accepted, or the refusal.
///
/// This is exactly the check [`ClientBuilder::build`](crate::ClientBuilder::build) applies to
/// each entry, refusing the first one this refuses with a `usage` error, so an app that
/// builds its list at run time can drop what the client would refuse, and cannot drift from
/// it. An entry is a bare host, a name or an IPv4 literal, with no scheme, port, path,
/// userinfo or wildcard, and not empty. Case does not matter: the client keeps the host
/// lowercased.
pub fn development_http_host_refusal(entry: &str) -> Option<ConfigRefusal> {
    checked_development_host(entry).err()
}

/// One development-host entry as the client keeps it, or a `usage` error naming it, by
/// [`checked_development_host`].
pub(crate) fn development_host(entry: &str) -> Result<String, Error> {
    checked_development_host(entry).map_err(|refusal| {
        Error::usage(format!(
            "development HTTP host {:?} {}",
            refusal.entry, refusal.reason
        ))
    })
}

/// One development-host entry as the client keeps it, or its refusal. An entry is a bare
/// host — a name or an IPv4 literal — with no scheme, port, path, userinfo or wildcard, and
/// not empty. It is kept as the URL parser reads it, lowercased, so it compares like with
/// like against a parsed URL's host.
pub(crate) fn checked_development_host(entry: &str) -> Result<String, ConfigRefusal> {
    let refuse = || ConfigRefusal::new(entry, DEVELOPMENT_HOST_REASON);
    // Textually first: a parse alone would fold `a.test:80` (the default port) away.
    if entry.is_empty()
        || entry.chars().any(|c| {
            c.is_whitespace()
                || c.is_control()
                || matches!(
                    c,
                    ':' | '/' | '\\' | '@' | '*' | '?' | '#' | '[' | ']' | '%'
                )
        })
    {
        return Err(refuse());
    }
    let parsed = Url::parse(&format!("http://{entry}/")).map_err(|_| refuse())?;
    match (parsed.host(), parsed.host_str()) {
        (Some(url::Host::Domain(_) | url::Host::Ipv4(_)), Some(host))
            if !host.is_empty()
                && parsed.port().is_none()
                && parsed.username().is_empty()
                && parsed.password().is_none()
                && parsed.path() == "/" =>
        {
            Ok(host.to_ascii_lowercase())
        }
        _ => Err(refuse()),
    }
}

/// `localhost`, `127.0.0.1`, `::1` (bracketed or bare) and any `*.localhost` subdomain.
pub fn is_localhost(url: &Url) -> bool {
    match url.host_str() {
        Some(host) => {
            let host = host
                .trim_start_matches('[')
                .trim_end_matches(']')
                .to_ascii_lowercase();
            host == "localhost"
                || host == "127.0.0.1"
                || host == "::1"
                || host.ends_with(".localhost")
        }
        None => false,
    }
}

/// SPEC §8's `isSameOrigin`: scheme and host compared case-insensitively, with a default
/// port stripped so `https://x` and `https://x:443` are one origin.
pub fn is_same_origin(a: &Url, b: &Url) -> bool {
    a.scheme().eq_ignore_ascii_case(b.scheme())
        && a.host_str()
            .unwrap_or_default()
            .eq_ignore_ascii_case(b.host_str().unwrap_or_default())
        && a.port_or_known_default() == b.port_or_known_default()
}

/// A copy of the headers with credentials replaced, for logging.
pub fn redact_headers(headers: &HeaderMap) -> HeaderMap {
    let mut redacted = headers.clone();
    for name in SENSITIVE_HEADERS {
        if redacted.contains_key(*name) {
            redacted.insert(*name, HeaderValue::from_static("[REDACTED]"));
        }
    }
    redacted
}

/// A URL projected to its origin and path — no userinfo, query or fragment — which is all
/// an error or a hook needs from a request that may carry a signature in its query.
pub fn redact_url(url: &Url) -> String {
    // `Url::host` renders an IPv6 literal with its brackets; `host_str` drops them.
    match (url.host(), url.scheme()) {
        (Some(host), scheme) if !scheme.is_empty() => {
            let port = url
                .port()
                .map(|port| format!(":{port}"))
                .unwrap_or_default();
            format!("{scheme}://{host}{port}{}", url.path())
        }
        _ => "unparsable".to_string(),
    }
}

/// The origin alone — `https://host:port` — or the fixed token `unparsable`.
pub fn origin_of(raw: &str) -> String {
    match Url::parse(raw) {
        Ok(url) => match url.host() {
            Some(host) => {
                let port = url
                    .port()
                    .map(|port| format!(":{port}"))
                    .unwrap_or_default();
                format!("{}://{host}{port}", url.scheme())
            }
            None => "unparsable".to_string(),
        },
        _ => "unparsable".to_string(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn localhost_may_use_plain_http() {
        assert!(require_secure_endpoint(&Url::parse("http://localhost:3000").unwrap()).is_ok());
        assert!(require_secure_endpoint(&Url::parse("http://127.0.0.1:8080/x").unwrap()).is_ok());
        assert!(require_secure_endpoint(&Url::parse("http://[::1]:3000").unwrap()).is_ok());
        assert!(require_secure_endpoint(&Url::parse("http://app.localhost").unwrap()).is_ok());
        assert!(require_secure_endpoint(&Url::parse("https://3.basecampapi.com").unwrap()).is_ok());
        assert!(require_secure_endpoint(&Url::parse("http://evil.example.com").unwrap()).is_err());
    }

    fn hosts(entries: &[&str]) -> Vec<String> {
        entries
            .iter()
            .map(|e| development_host(e).unwrap())
            .collect()
    }

    #[test]
    fn a_listed_development_host_may_use_plain_http_at_any_port() {
        let listed = hosts(&["3.basecamp.10.0.1.1.nip.io", "192.168.1.5", "Dev.TEST"]);
        for url in [
            "http://3.basecamp.10.0.1.1.nip.io:3001",
            "http://3.basecamp.10.0.1.1.nip.io",
            "http://3.BASECAMP.10.0.1.1.nip.io:8080/x",
            "http://192.168.1.5:3000",
            "http://dev.test",
        ] {
            let url = Url::parse(url).unwrap();
            assert!(permits_cleartext(&url, &listed), "{url}");
            assert!(
                require_secure_endpoint_allowing(&url, &listed).is_ok(),
                "{url}"
            );
        }
        // Localhost keeps its own exemption with or without a list.
        assert!(permits_cleartext(
            &Url::parse("http://localhost:3000").unwrap(),
            &listed
        ));
    }

    #[test]
    fn only_the_exact_listed_host_is_exempt() {
        let listed = hosts(&["a.test"]);
        for url in [
            "http://x.a.test",
            "http://b.test",
            "http://a.test.evil.example",
            "http://a.test@evil.example/",
            "http://evil.example.com",
        ] {
            let url = Url::parse(url).unwrap();
            assert!(!permits_cleartext(&url, &listed), "{url}");
            assert!(
                require_secure_endpoint_allowing(&url, &listed).is_err(),
                "{url}"
            );
        }
        // HTTPS needs no exemption, and the exemption is for http alone.
        assert!(!permits_cleartext(
            &Url::parse("https://a.test").unwrap(),
            &listed
        ));
        assert!(!permits_cleartext(
            &Url::parse("ftp://a.test").unwrap(),
            &listed
        ));
        // No list, no exemption.
        assert!(require_secure_endpoint(&Url::parse("http://a.test").unwrap()).is_err());
    }

    #[test]
    fn a_development_host_entry_is_a_bare_host() {
        assert_eq!(development_host("Dev.Test").unwrap(), "dev.test");
        assert_eq!(development_host("10.0.1.1").unwrap(), "10.0.1.1");
        for entry in [
            "",
            " ",
            "http://a.test",
            "a.test:3001",
            "a.test:80",
            "a.test/path",
            "a.test/",
            "user@a.test",
            "*",
            "*.a.test",
            "a.test?x",
            "a.test#x",
            "[::1]",
            "::1",
            "a test",
        ] {
            let error = development_host(entry).unwrap_err();
            assert_eq!(error.code(), crate::ErrorCode::Usage, "{entry:?}");
        }
    }

    #[test]
    fn same_origin_ignores_default_ports_and_case() {
        let a = Url::parse("https://3.Basecampapi.com/999/projects.json").unwrap();
        assert!(is_same_origin(
            &a,
            &Url::parse("HTTPS://3.basecampapi.com:443/other").unwrap()
        ));
        assert!(!is_same_origin(
            &a,
            &Url::parse("http://3.basecampapi.com/other").unwrap()
        ));
        assert!(!is_same_origin(
            &a,
            &Url::parse("https://evil.example.com/x").unwrap()
        ));
        assert!(!is_same_origin(
            &a,
            &Url::parse("https://3.basecampapi.com:8443/x").unwrap()
        ));
    }

    #[test]
    fn credentials_are_redacted() {
        let mut headers = HeaderMap::new();
        headers.insert("Authorization", HeaderValue::from_static("Bearer secret"));
        headers.insert("Accept", HeaderValue::from_static("application/json"));
        let redacted = redact_headers(&headers);
        assert_eq!(redacted["authorization"], "[REDACTED]");
        assert_eq!(redacted["accept"], "application/json");
    }

    #[test]
    fn urls_are_projected_to_origin_and_path() {
        let url = Url::parse("https://storage.example.com/blobs/1?signature=secret#x").unwrap();
        assert_eq!(redact_url(&url), "https://storage.example.com/blobs/1");
        assert_eq!(
            origin_of("https://storage.example.com:8443/blobs/1?s=1"),
            "https://storage.example.com:8443"
        );
        assert_eq!(origin_of("not a url"), "unparsable");
    }

    #[test]
    fn ipv6_hosts_keep_their_brackets() {
        let url = Url::parse("https://[::1]:8443/x?s=1").unwrap();
        assert_eq!(redact_url(&url), "https://[::1]:8443/x");
        assert_eq!(origin_of("https://[::1]:8443/x"), "https://[::1]:8443");
    }
}
