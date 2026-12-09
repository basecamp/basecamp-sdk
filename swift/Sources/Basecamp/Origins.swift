import Foundation

// MARK: - Origins (SPEC §24 step 2, SPEC §25 `acceptedOrigins`)

/// Which web origins are this client's Basecamp, for the two places that ask:
/// a server-provided link's check (`validateLink`) and the URL resolver
/// (`AccountClient.resolveURL`, in BasecampURLResolution).
package enum Origins {
    package struct Authority {
        package let scheme: String
        package let host: String
        package let port: String?
        package let rest: Substring
    }

    /// SPEC §25 acceptedOrigins: the base URL's origin, its origin family, and
    /// the listed origins, which the caller has checked with `refusal(of:)`.
    package static func accepted(baseURL: String, webOrigins: Set<String>) -> Set<String> {
        var accepted = Set<String>()
        if let base = baseAuthority(baseURL) {
            let origin = key(base)
            accepted.insert(origin)
            for family in resourceOriginFamilies {
                let members = family.compactMap(splitAuthority).map(key)
                if members.contains(origin) { accepted.formUnion(members) }
            }
        }
        accepted.formUnion(webOrigins.compactMap(splitAuthority).map(key))
        return accepted
    }

    /// Why `raw` is not a listed origin (SPEC §25 acceptedOrigins step 3), or
    /// nil when it is one: a scheme and an authority with no path, on https
    /// unless its host may use plain http.
    package static func refusal(of raw: String, developmentHosts: Set<String>) -> String? {
        guard !hasForbiddenByte(raw), let authority = splitAuthority(raw),
              authority.rest.isEmpty || authority.rest == "/"
        else { return "it is not a scheme and authority with no path" }
        guard authority.scheme == "https" || permitsCleartext(raw, developmentHosts: developmentHosts) else {
            return "plain http is allowed only for localhost and development hosts"
        }
        return nil
    }

    /// The configured base URL's origin, by SPEC §25 "Which configuration it
    /// reads": the authority with any userinfo dropped through the last `@`,
    /// the host by step 1b as written, and the port as a decimal number of any
    /// width. A step-1a byte in the authority, a host outside the grammar or a
    /// port out of range gives no origin. The path is not read.
    package static func baseAuthority(_ baseURL: String) -> Authority? {
        let lower = baseURL.lowercased()
        let prefix = lower.hasPrefix("https://") ? "https://" : lower.hasPrefix("http://") ? "http://" : nil
        guard let prefix else { return nil }
        let rest = baseURL.utf8.dropFirst(prefix.utf8.count)
        let end = rest.firstIndex { $0 == UInt8(ascii: "/") || $0 == UInt8(ascii: "?") || $0 == UInt8(ascii: "#") }
            ?? rest.endIndex
        let authorityBytes = rest[..<end]
        guard !authorityBytes.contains(where: { $0 <= 0x20 || $0 >= 0x7f || $0 == UInt8(ascii: "\\") }) else { return nil }
        var authority = String(decoding: authorityBytes, as: UTF8.self)
        if let at = authority.lastIndex(of: "@") { authority = String(authority[authority.index(after: at)...]) }
        if let colon = authority.firstIndex(of: ":") {
            let digits = authority[authority.index(after: colon)...]
            guard !digits.isEmpty, allDigits(digits) else { return nil }
            authority = String(authority[..<colon]) + ":" + String(digits.drop { $0 == "0" })
        }
        return splitAuthority(prefix + authority)
    }

    /// An origin with its scheme and host lowercased and its port always written.
    package static func key(_ a: Authority) -> String {
        let port = a.port.flatMap { Int($0) } ?? (a.scheme == "https" ? 443 : 80)
        return "\(a.scheme)://\(a.host.lowercased()):\(port)"
    }

    package static func hasForbiddenByte(_ s: String) -> Bool {
        s.utf8.contains { $0 <= 0x20 || $0 >= 0x7f || $0 == UInt8(ascii: "\\") }
    }

    /// Step 1b: the scheme, host and optional port of a string as written, and
    /// what follows the authority. Callers have refused non-ASCII bytes, so
    /// every index below is a byte.
    package static func splitAuthority(_ s: String) -> Authority? {
        let lower = s.lowercased()
        let scheme: String
        let afterScheme: Substring
        if lower.hasPrefix("https://") {
            scheme = "https"
            afterScheme = s.dropFirst("https://".count)
        } else if lower.hasPrefix("http://") {
            scheme = "http"
            afterScheme = s.dropFirst("http://".count)
        } else {
            return nil
        }
        let end = afterScheme.firstIndex { $0 == "/" || $0 == "?" || $0 == "#" } ?? afterScheme.endIndex
        let authority = afterScheme[..<end]
        var host = authority
        var port: String?
        if let colon = authority.firstIndex(of: ":") {
            host = authority[..<colon]
            let p = authority[authority.index(after: colon)...]
            guard validPort(p) else { return nil }
            port = String(p)
        }
        guard validHost(host) else { return nil }
        return Authority(scheme: scheme, host: String(host), port: port, rest: afterScheme[end...])
    }

    package static func validPort<S: StringProtocol>(_ p: S) -> Bool {
        guard (1...5).contains(p.utf8.count), allDigits(p), let n = Int(p) else { return false }
        return (1...65535).contains(n)
    }

    package static func validHost<S: StringProtocol>(_ h: S) -> Bool {
        guard !h.isEmpty else { return false }
        for label in h.split(separator: ".", omittingEmptySubsequences: false) {
            let bytes = Array(label.utf8)
            guard let first = bytes.first, let last = bytes.last,
                  first != UInt8(ascii: "-"), last != UInt8(ascii: "-"),
                  bytes.allSatisfy(isLDH)
            else { return false }
        }
        return true
    }

    /// An ASCII letter, digit or hyphen.
    package static func isLDH(_ c: UInt8) -> Bool {
        (c >= 0x61 && c <= 0x7a) || (c >= 0x41 && c <= 0x5a) || isDigit(c) || c == UInt8(ascii: "-")
    }

    package static func isDigit(_ c: UInt8) -> Bool { c >= 0x30 && c <= 0x39 }

    package static func allDigits<S: StringProtocol>(_ s: S) -> Bool { s.utf8.allSatisfy(isDigit) }
}
