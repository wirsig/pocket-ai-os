import UIKit
import FoundationModels

struct ChatMessage: Identifiable, Codable {
    enum Kind: String, Codable { case user, assistant, tool }
    var id = UUID()
    let kind: Kind
    var text: String
    var thought = ""
}

@MainActor
final class ChatViewModel: ObservableObject {
    @Published private(set) var messages: [ChatMessage] = []
    @Published private(set) var pending: ToolCall?
    @Published private(set) var status = ""
    @Published private(set) var isBusy = false

    private struct SavedTurn: Codable { let isUser: Bool; let text: String }
    private struct Saved: Codable { let messages: [ChatMessage]; let turns: [SavedTurn] }

    private var session: LanguageModelSession? // Gedächtnis des Agenten
    private var turns: [SavedTurn] = [] // Verlauf, wie ihn das Modell sieht
    private var approval: CheckedContinuation<Bool, Never>?
    private var task: Task<Void, Never>?
    private let file = URL.applicationSupportDirectory.appendingPathComponent("chat.json")

    init() {
        if let data = try? Data(contentsOf: file), let saved = try? JSONDecoder().decode(Saved.self, from: data) {
            messages = saved.messages
            turns = saved.turns
        }
    }

    private func save() {
        try? FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        try? JSONEncoder().encode(Saved(messages: messages, turns: turns)).write(to: file, options: .atomic)
    }

    func send(_ text: String, modelPath: String?, think: Bool, tools: Bool) {
        guard !isBusy else { return }
        isBusy = true
        messages.append(ChatMessage(kind: .user, text: text))
        turns.append(SavedTurn(isUser: true, text: text))
        save()

        task = Task {
            defer { isBusy = false; save() }
            do {
                if tools {
                    try await agent(text)
                } else if let modelPath {
                    status = "Modell wird geladen …"
                    try await LlamaEngine.shared.load(path: modelPath)
                    try await answer(think: think)
                }
            } catch {
                session = nil // z. B. Kontext voll: nächste Nachricht startet frisch
                status = Task.isCancelled ? "Abgebrochen" : "Fehler: \(error.localizedDescription)"
            }
        }
    }

    private func agent(_ text: String) async throws {
        if let reason = AppleAgent.unavailableReason { status = reason; return }
        if session == nil {
            let email = UserDefaults.standard.string(forKey: "myEmail") ?? ""
            session = try AppleAgent.session(email: email) { [weak self] call in
                await self?.execute(call) ?? "Abgebrochen"
            }
        }
        guard let session else { return }
        status = "Agent arbeitet …"
        let now = DeviceTools.date("EEEE, yyyy-MM-dd HH:mm").string(from: .now)
        let reply = try await session.respond(to: "(Jetzt ist \(now))\n\(text)").content
        if Task.isCancelled { self.session = nil; status = "Abgebrochen"; return }
        messages.append(ChatMessage(kind: .assistant, text: reply))
        turns.append(SavedTurn(isUser: false, text: reply))
        status = "Fertig"
    }

    private func answer(think: Bool) async throws {
        status = think ? "Denkt nach …" : "Schreibt …"
        messages.append(ChatMessage(kind: .assistant, text: ""))
        let index = messages.count - 1
        let history = turns.map { Turn(isUser: $0.isUser, text: $0.text) }
        let system = "Du bist ein hilfreicher Assistent und antwortest auf Deutsch. Jetzt ist "
            + DeviceTools.date("EEEE, yyyy-MM-dd HH:mm").string(from: .now) + "."

        var raw = "", visible = "", count = 0
        var first = Date()
        for try await piece in LlamaEngine.shared.stream(history, system: system, think: think) {
            if count == 0 { first = Date() }
            count += 1
            raw += piece
            let parts = ReplyParser.split(raw, think: think)
            messages[index].thought = parts.thought
            visible = parts.answer
            messages[index].text = visible.trimmingCharacters(in: .whitespacesAndNewlines)
            let speed = Double(count) / max(Date().timeIntervalSince(first), 0.1)
            status = String(format: "%d Tokens · %.1f Tokens/s", count, speed)
        }
        if !visible.isEmpty { turns.append(SavedTurn(isUser: false, text: visible)) }
        // Im Nachdenken verloren: ohne Reasoning wiederholen.
        if think && visible.isEmpty && !Task.isCancelled { try await answer(think: false) }
    }

    private func execute(_ call: ToolCall) async -> String {
        // Parallele Aufrufe nacheinander freigeben.
        while pending != nil { try? await Task.sleep(for: .milliseconds(200)) }
        if Task.isCancelled { return "Abgebrochen" }
        var allowed = call.name == "list_shared" || call.name == "list_files"
        if !allowed {
            status = "Wartet auf deine Freigabe"
            pending = call
            allowed = await withCheckedContinuation { approval = $0 }
        }
        var result = "Vom Nutzer abgelehnt"
        if allowed && !Task.isCancelled {
            do { result = try await AgentTools.run(call) }
            catch { result = "Fehler: \(error.localizedDescription)" }
        }
        messages.append(ChatMessage(kind: .tool, text: "\(call.name): \(result)"))
        // Nach Mail oder Kurzbefehl erst weitermachen, wenn die App wieder vorne ist.
        if call.name == "compose_mail" { try? await Task.sleep(for: .seconds(1)) }
        while UIApplication.shared.applicationState != .active && !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(300))
        }
        status = "Agent arbeitet …"
        return result
    }

    func decide(_ allowed: Bool) {
        pending = nil
        approval?.resume(returning: allowed)
        approval = nil
    }

    func stop() {
        task?.cancel()
        ShortcutBridge.finish("Abgebrochen")
        decide(false)
    }

    func clear() {
        guard !isBusy else { return }
        messages = []
        turns = []
        session = nil
        status = ""
        save()
    }
}
