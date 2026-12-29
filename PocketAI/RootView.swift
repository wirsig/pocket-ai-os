import SwiftUI

struct RootView: View {
    var body: some View {
        TabView {
            DashboardView()
                .tabItem {
                    Label("Übersicht", systemImage: "square.grid.2x2")
                }

            ChatView()
                .tabItem {
                    Label("AI Chat", systemImage: "bubble.left.and.bubble.right")
                }

            CodeStudioView()
                .tabItem {
                    Label("Code Studio", systemImage: "chevron.left.forwardslash.chevron.right")
                }

            AgentView()
                .tabItem {
                    Label("Agent", systemImage: "point.3.connected.trianglepath.dotted")
                }
        }
        .tint(.indigo)
    }
}
