// Modified by Targo contributors.
import Foundation

/// Tiny HTML entity decoder. Google's translate-pa endpoint returns
/// HTML-encoded payloads (`&amp;`, `&#39;`, `&quot;` etc.) regardless of
/// whether the source contained markup. We don't need a full HTML parser —
/// just convert the handful of entities Google actually emits.
enum HTMLEntityDecoder {
    static func decode(_ raw: String) -> String {
        guard raw.contains("&") else { return raw }
        var result = raw
        // Order matters: numeric entities first so `&amp;#39;` doesn't end up
        // double-decoded.
        result = decodeNumericEntities(in: result)
        for (entity, replacement) in namedEntities {
            result = result.replacingOccurrences(of: entity, with: replacement)
        }
        return result
    }

    private static let namedEntities: [(String, String)] = [
        ("&amp;", "&"),
        ("&lt;", "<"),
        ("&gt;", ">"),
        ("&quot;", "\""),
        ("&apos;", "'"),
        ("&nbsp;", " "),
        ("&#39;", "'"),
        ("&#x27;", "'"),
        ("&#x2F;", "/"),
        ("&#47;", "/"),
        ("&#x60;", "`"),
        ("&#x3D;", "=")
    ]

    /// Decode `&#NNNN;` and `&#xHHHH;` numeric entities. Leaves anything we
    /// can't parse untouched.
    private static func decodeNumericEntities(in raw: String) -> String {
        guard raw.contains("&#") else { return raw }
        var output = ""
        output.reserveCapacity(raw.count)
        var index = raw.startIndex
        while index < raw.endIndex {
            if raw[index] == "&",
               let semi = raw.range(of: ";", range: index..<raw.endIndex),
               raw.index(after: index) < raw.endIndex,
               raw[raw.index(after: index)] == "#" {
                let inner = raw[raw.index(index, offsetBy: 2)..<semi.lowerBound]
                let isHex = inner.first == "x" || inner.first == "X"
                let digits = isHex ? inner.dropFirst() : inner.dropFirst(0)
                if let scalarValue = UInt32(digits, radix: isHex ? 16 : 10),
                   let scalar = Unicode.Scalar(scalarValue) {
                    output.unicodeScalars.append(scalar)
                    index = semi.upperBound
                    continue
                }
            }
            output.append(raw[index])
            index = raw.index(after: index)
        }
        return output
    }
}
