// @generated from OpenAPI spec — do not edit directly
import Foundation

/// Builds a URL query string from an array of URLQueryItem, led by `separator`:
/// `&` after a path whose URI already carries a literal query.
package func queryString(_ items: [URLQueryItem], separator: String = "?") -> String {
    guard !items.isEmpty else { return "" }
    var components = URLComponents()
    components.queryItems = items
    return separator + (components.query ?? "")
}