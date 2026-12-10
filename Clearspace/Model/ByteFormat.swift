import Foundation

enum ByteFormat {
    /// Decimal units, matching Finder and System Settings.
    static func string(_ bytes: Int64) -> String {
        ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    /// Splits "12.4 GB" into ("12.4", "GB") for typographic layouts.
    static func parts(_ bytes: Int64) -> (value: String, unit: String) {
        let text = string(bytes)
        guard let space = text.lastIndex(where: { $0 == " " || $0 == "\u{00A0}" }) else { return (text, "") }
        return (String(text[..<space]), String(text[text.index(after: space)...]))
    }
}
