import SwiftUI

struct RootView: View {
    var body: some View {
        ChatView()
            .tint(.indigo)
            .onOpenURL { ShortcutBridge.handle($0) }
    }
}
