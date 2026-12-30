import Foundation

struct ChatMessage: Identifiable {
    let id = UUID()
    let isUser: Bool
    var text: String
}

@MainActor
final class ChatViewModel: ObservableObject {
    @Published private(set) var messages: [ChatMessage] = []
    @Published private(set) var status = "Bereit"
    @Published private(set) var isBusy = false

    private let engine = LlamaEngine()
    private var loadedPath: String?
    private var task: Task<Void, Never>?

    func send(_ text: String, modelPath: String) {
        guard !isBusy else { return }
        isBusy = true
        messages.append(ChatMessage(isUser: true, text: text))
        let turns = messages.filter { !$0.text.isEmpty }.map { Turn(isUser: $0.isUser, text: $0.text) }

        task = Task {
            defer { isBusy = false }
            do {
                if loadedPath != modelPath {
                    status = "Modell wird geladen …"
                    loadedPath = nil
                    try await engine.load(path: modelPath)
                    loadedPath = modelPath
                }
                if Task.isCancelled { status = "Abgebrochen"; return }
                status = "Verarbeite Prompt …"
                messages.append(ChatMessage(isUser: false, text: ""))
                let index = messages.count - 1
                var count = 0
                var first = Date()
                for try await piece in engine.stream(turns) {
                    if count == 0 { first = Date() }
                    count += 1
                    messages[index].text += piece
                    let speed = Double(count) / max(Date().timeIntervalSince(first), 0.1)
                    status = String(format: "%d Tokens · ca. %.1f Tokens/s", count, speed)
                }
                if Task.isCancelled { status = "Abgebrochen" }
            } catch {
                status = error.localizedDescription
            }
        }
    }

    func stop() { task?.cancel() }

    func clear() {
        guard !isBusy else { return }
        messages = []
        status = "Bereit"
    }
}
