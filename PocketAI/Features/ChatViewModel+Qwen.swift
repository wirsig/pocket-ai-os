import Foundation

extension ChatViewModel {
    func answer(think: Bool) async throws {
        status = think ? "Denkt nach …" : "Schreibt …"
        messages.append(ChatMessage(kind: .assistant, text: ""))
        let position = messages.count - 1
        let history = turns.map { Turn(isUser: $0.isUser, text: $0.text) }
        let system = "Du bist ein hilfreicher Assistent und antwortest auf Deutsch. Jetzt ist "
            + Toolbox.date("EEEE, yyyy-MM-dd HH:mm").string(from: .now) + "."

        var raw = "", visible = "", count = 0
        var first = Date()
        for try await piece in LlamaEngine.shared.stream(history, system: system, think: think) {
            if count == 0 { first = Date() }
            count += 1
            raw += piece
            let parts = ReplyParser.split(raw, think: think)
            messages[position].thought = parts.thought
            visible = parts.answer
            messages[position].text = visible.trimmingCharacters(in: .whitespacesAndNewlines)
            let speed = Double(count) / max(Date().timeIntervalSince(first), 0.1)
            status = String(format: "%d Tokens · %.1f Tokens/s", count, speed)
        }
        if !visible.isEmpty { turns.append(SavedTurn(isUser: false, text: visible)) }
        // Im Nachdenken verloren: ohne Reasoning wiederholen.
        if think && visible.isEmpty && !Task.isCancelled { try await answer(think: false) }
    }
}
