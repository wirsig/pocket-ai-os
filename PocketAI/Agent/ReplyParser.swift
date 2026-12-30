import Foundation

enum ReplyParser {
    /// Trennt Gedankengang und Antwort.
    static func split(_ raw: String, think: Bool) -> (thought: String, answer: String) {
        guard think else { return ("", raw) }
        guard let end = raw.range(of: "</think>") else { return (raw, "") }
        return (String(raw[..<end.lowerBound]), String(raw[end.upperBound...]))
    }
}

extension ReplyParser {
    /// Pfadteile ohne Ausbruch aus dem App-Ordner, sonst nil.
    static func safePath(_ path: String) -> String? {
        let parts = path.split(separator: "/")
        guard !parts.isEmpty, !parts.contains(".."), !parts.contains(".") else { return nil }
        return parts.joined(separator: "/")
    }
}
