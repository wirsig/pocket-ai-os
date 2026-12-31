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

extension ReplyParser {
    /// Abschnitt eines langen Textes. part: "1", "2", … oder "ende".
    static func page(_ text: String, _ part: String?, size: Int = 2500) -> String {
        let total = max(1, (text.count + size - 1) / size)
        let number = part?.lowercased() == "ende" ? total : min(max(Int(part ?? "") ?? 1, 1), total)
        let piece = String(text.dropFirst((number - 1) * size).prefix(size))
        return total == 1 ? piece : "Teil \(number) von \(total):\n\(piece)"
    }
}
