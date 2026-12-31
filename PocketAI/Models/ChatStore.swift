import Foundation

struct SavedTurn: Codable { let isUser: Bool; let text: String }

struct Chat: Identifiable, Codable {
    var id = UUID()
    var title = "Neuer Chat"
    var messages: [ChatMessage] = []
    var turns: [SavedTurn] = []
}

enum ChatStore {
    private static let folder = URL.applicationSupportDirectory
    private static let file = folder.appendingPathComponent("chats.json")

    static func load() -> [Chat] {
        if let data = try? Data(contentsOf: file), let chats = try? JSONDecoder().decode([Chat].self, from: data), !chats.isEmpty {
            return chats
        }
        // Alten Einzel-Verlauf übernehmen.
        struct Old: Decodable { let messages: [ChatMessage]; let turns: [SavedTurn] }
        if let data = try? Data(contentsOf: folder.appendingPathComponent("chat.json")),
           let old = try? JSONDecoder().decode(Old.self, from: data), !old.messages.isEmpty {
            return [Chat(title: "Früherer Chat", messages: old.messages, turns: old.turns)]
        }
        return [Chat()]
    }

    static func save(_ chats: [Chat]) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try? JSONEncoder().encode(chats).write(to: file, options: .atomic)
    }
}
