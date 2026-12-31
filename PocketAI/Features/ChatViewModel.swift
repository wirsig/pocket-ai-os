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
    @Published private(set) var chats = ChatStore.load()
    @Published private var currentID: UUID?

    private var index: Int { chats.firstIndex { $0.id == currentID } ?? 0 }
    var messages: [ChatMessage] {
        get { chats[index].messages }
        set { chats[index].messages = newValue }
    }
    var turns: [SavedTurn] { get { chats[index].turns } set { chats[index].turns = newValue } }
    var toolRan = false
    @Published var pending: ToolCall?
    @Published var status = ""
    @Published private(set) var isBusy = false

    var session: LanguageModelSession? // Gedächtnis des Agenten
    var approval: CheckedContinuation<Bool, Never>?
    private var task: Task<Void, Never>?
    func save() { ChatStore.save(chats) }

    func newChat() {
        guard !isBusy else { return }
        if !messages.isEmpty { chats.insert(Chat(), at: 0) }
        select(chats[0].id)
    }

    func select(_ id: UUID) {
        guard !isBusy else { return }
        currentID = id
        session = nil
        status = ""
    }

    func delete(_ offsets: IndexSet) {
        guard !isBusy else { return }
        chats.remove(atOffsets: offsets)
        if chats.isEmpty { chats = [Chat()] }
        select(chats[0].id)
        save()
    }

    func send(_ text: String, modelPath: String?, think: Bool, tools: Bool) {
        guard !isBusy else { return }
        isBusy = true
        if messages.isEmpty { chats[index].title = String(text.prefix(40)) }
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
                status = Task.isCancelled ? "Abgebrochen" : ErrorText.friendly(error)
            }
        }
    }

    func stop() {
        task?.cancel()
        ShortcutBridge.finish("Abgebrochen")
        decide(false)
    }
}
