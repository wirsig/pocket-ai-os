import Foundation

enum ReplyParser {
    /// Trennt Gedankengang und Antwort.
    static func split(_ raw: String, think: Bool) -> (thought: String, answer: String) {
        guard think else { return ("", raw) }
        guard let end = raw.range(of: "</think>") else { return (raw, "") }
        return (String(raw[..<end.lowerBound]), String(raw[end.upperBound...]))
    }
}
