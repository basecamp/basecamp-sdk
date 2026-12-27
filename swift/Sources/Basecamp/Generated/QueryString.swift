// @generated from OpenAPI spec — do not edit directly
import Foundation

/// Builds a URL query string from an array of URLQueryItem, led by `separator`:
/// `&` after a path whose URI already carries a literal query.
///
/// Percent-encoded, `+` included: URLComponents leaves `+` as it is, and the
/// server reads that as a space.
package func queryString(_ items: [URLQueryItem], separator: String = "?") -> String {
    guard !items.isEmpty else { return "" }
    var components = URLComponents()
    components.queryItems = items
    return separator + (components.percentEncodedQuery ?? "").replacingOccurrences(of: "+", with: "%2B")
}