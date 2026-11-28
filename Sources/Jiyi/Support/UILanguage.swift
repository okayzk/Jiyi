// Modified by Targo contributors.
import Foundation

/// User-facing UI language preference.
///
/// - `auto`: follow the system's preferred language; the only Chinese
///   branch we honour today maps to "any zh-* locale".
/// - `english` / `chinese`: hard override, ignores system locale.
enum UILanguage: String, Codable, CaseIterable, Equatable {
    case auto
    case english
    case chinese
}
