import SwiftUI

@main
struct PocketAIApp: App {
    @StateObject private var chat = ChatViewModel()

    init() {
        // Alte Qwen-Modelle entfernen, sie belegen sonst unsichtbar Speicher.
        try? FileManager.default.removeItem(at: URL.applicationSupportDirectory.appendingPathComponent("PocketAI/Models"))
    }

    var body: some Scene {
        WindowGroup {
            RootView().environmentObject(chat)
        }
    }
}
