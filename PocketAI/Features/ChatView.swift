import SwiftUI

struct ChatView: View {
    @EnvironmentObject private var chat: ChatViewModel
    @State private var prompt = ""
    @State private var showChats = false
    @State private var showSettings = false
    @AppStorage("onboarded") private var onboarded = false

    private var trimmed: String { prompt.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 16) {
                    ForEach(chat.messages) { bubble($0) }
                }
                .padding()
            }
            .defaultScrollAnchor(.bottom)
            .scrollDismissesKeyboard(.interactively)
            .overlay { if chat.messages.isEmpty { emptyState } }
            .safeAreaInset(edge: .bottom) { inputBar }
            .navigationTitle("Pocket AI")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Chats", systemImage: "list.bullet") { showChats = true }.disabled(chat.isBusy)
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button("Neuer Chat", systemImage: "square.and.pencil") { chat.newChat() }.disabled(chat.isBusy)
                    Button("Einstellungen", systemImage: "gearshape") { showSettings = true }.disabled(chat.isBusy)
                }
            }
            .onReceive(Inbox.shared.$task) { incoming in
                guard let incoming else { return }
                Inbox.shared.task = nil
                if chat.isBusy { prompt = incoming }
                else { chat.send(incoming) }
            }
            .sheet(isPresented: $showChats) { ChatListView() }
            .sheet(isPresented: $showSettings) { SettingsView() }
            .onAppear {
                if !onboarded { onboarded = true; showSettings = true }
            }
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("Wie kann ich helfen?", systemImage: "sparkles")
        } description: {
            Text("Dein Assistent mit Apples Modell. Jede Aktion gibst du selbst frei.")
        } actions: {
            Button("Was steht diese Woche an?") { prompt = "Was steht diese Woche in meinem Kalender?" }
            Button("Mail entwerfen") { prompt = "Entwirf eine Mail an " }
        }
    }

    @ViewBuilder private func bubble(_ message: ChatMessage) -> some View {
        switch message.kind {
        case .user:
            Text(message.text)
                .padding(12)
                .background(Color.indigo, in: RoundedRectangle(cornerRadius: 18))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.leading, 48)
        case .assistant:
            VStack(alignment: .leading, spacing: 8) {
                if !message.thought.isEmpty {
                    DisclosureGroup("Gedankengang") {
                        Text(message.thought).font(.footnote).foregroundStyle(.secondary)
                    }
                    .font(.footnote)
                }
                Text(markdown(message.text)).textSelection(.enabled)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .tool:
            Label(message.text, systemImage: "wrench.and.screwdriver")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .lineLimit(4)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func markdown(_ text: String) -> AttributedString {
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        return (try? AttributedString(markdown: text, options: options)) ?? AttributedString(text)
    }

    private var inputBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let call = chat.pending {
                Text("Freigabe nötig").font(.headline)
                ScrollView {
                    Text(call.summary).font(.footnote.monospaced()).frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxHeight: 160)
                HStack {
                    Button("Ablehnen", role: .destructive) { chat.decide(false) }.buttonStyle(.bordered)
                    Spacer()
                    Button("Ausführen") { chat.decide(true) }.buttonStyle(.borderedProminent)
                }
                Divider()
            }
            if !chat.status.isEmpty {
                Text(chat.status).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
            }
            HStack(alignment: .bottom) {
                TextField("Nachricht", text: $prompt, axis: .vertical)
                    .lineLimit(1...5)
                    .padding(10)
                    .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 20))
                Button {
                    if chat.isBusy {
                        chat.stop()
                    } else {
                        chat.send(trimmed)
                        prompt = ""
                    }
                } label: {
                    Image(systemName: chat.isBusy ? "stop.circle.fill" : "arrow.up.circle.fill").font(.largeTitle)
                }
                .disabled(!chat.isBusy && trimmed.isEmpty)
            }
        }
        .padding()
        .background(.bar)
    }
}
