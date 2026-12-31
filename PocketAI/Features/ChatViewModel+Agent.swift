import UIKit
import FoundationModels

extension ChatViewModel {
    func agent(_ text: String) async throws {
        if let reason = AppleAgent.unavailableReason { status = reason; return }
        let isNew = session == nil
        if isNew {
            let email = UserDefaults.standard.string(forKey: "myEmail") ?? ""
            session = try AppleAgent.session(email: email) { [weak self] call in
                await self?.execute(call) ?? "Abgebrochen"
            }
        }
        let now = Toolbox.date("EEEE, yyyy-MM-dd HH:mm").string(from: .now)
        let prompt = "(Jetzt ist \(now))\n\(text)"
        // Neue Session (Neustart, Chatwechsel, Kontext voll): kurzen Verlauf mitgeben.
        let recap = messages.dropLast().filter { $0.kind != .tool }.suffix(4)
            .map { "\($0.kind == .user ? "Nutzer" : "Du"): \($0.text.prefix(200))" }.joined(separator: "\n")
        let withRecap = recap.isEmpty ? prompt : "Bisher:\n\(recap)\n\n\(prompt)"
        let fresh = isNew
        toolRan = false
        status = "Agent arbeitet …"
        let reply: String
        do {
            reply = try await session!.respond(to: fresh ? withRecap : prompt).content
        } catch {
            // Nur wiederholen, wenn noch keine Aktion lief.
            guard !fresh, !toolRan, !Task.isCancelled else { throw error }
            self.session = nil
            return try await agent(text)
        }
        if Task.isCancelled { self.session = nil; status = "Abgebrochen"; return }
        messages.append(ChatMessage(kind: .assistant, text: reply))
        turns.append(SavedTurn(isUser: false, text: reply))
        status = "Fertig"
    }

    func execute(_ call: ToolCall) async -> String {
        // Parallele Aufrufe nacheinander freigeben.
        while pending != nil { try? await Task.sleep(for: .milliseconds(200)) }
        if Task.isCancelled { return "Abgebrochen" }
        guard let tool = Toolbox.all.first(where: { $0.name == call.name }) else { return "Unbekanntes Werkzeug" }
        var allowed = tool.auto
        if !allowed {
            status = "Wartet auf deine Freigabe"
            pending = call
            allowed = await withCheckedContinuation { approval = $0 }
        }
        toolRan = true
        var result = "Vom Nutzer abgelehnt"
        if allowed && !Task.isCancelled {
            do { result = try await tool.run(ToolArguments(values: call.arguments)) }
            catch { result = "Fehler: " + ErrorText.friendly(error) }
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
}
