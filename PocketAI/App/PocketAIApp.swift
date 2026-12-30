import SwiftUI

@main
struct PocketAIApp: App {
    @StateObject private var store = LocalModelStore()
    @StateObject private var chat = ChatViewModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .environmentObject(chat)
        }
    }
}
