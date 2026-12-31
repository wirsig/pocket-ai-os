import SwiftUI

struct ChatView: View {
    @EnvironmentObject private var store: LocalModelStore
    @EnvironmentObject private var chat: ChatViewModel
    @AppStorage("think") private var think = false
    @AppStorage("tools") private var tools = false
    @State private var prompt = ""
    @State private var showModels = false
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
            .navigationTitle(store.selected?.displayName ?? "Pocket AI")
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
            .onChange(of: store.models.count) { old, new in
                // Gelöschtes Modell aus dem Speicher werfen.
                if new < old { Task { await LlamaEngine.shared.unload() } }
            }
            .onReceive(Inbox.shared.$task) { incoming in
                guard let incoming else { return }
                Inbox.shared.task = nil
                tools = true
                if chat.isBusy { prompt = incoming }
                else { chat.send(incoming, modelPath: nil, think: false, tools: true) }
            }
            .sheet(isPresented: $showModels) { ModelLibraryView() }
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
            Text(store.selected == nil ? "Importiere zuerst ein Modell." : "Alles bleibt lokal, außer du gibst Web- oder GitHub-Aktionen frei.")
        } actions: {
            if store.selected == nil {
                Button("Modell importieren") { showModels = true }.buttonStyle(.borderedProminent)
            } else {
                Button("Was steht diese Woche an?") { tools = true; prompt = "Was steht diese Woche in meinem Kalender?" }
                Button("Mail entwerfen") { tools = true; prompt = "Entwirf eine Mail an " }
            }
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

    // Eigener Schalter: An ist gefüllt mit Haken, Aus ist grau.
    private func chip(_ title: String, _ icon: String, _ isOn: Binding<Bool>) -> some View {
        Button {
            isOn.wrappedValue.toggle()
        } label: {
            Label(title, systemImage: isOn.wrappedValue ? "checkmark.circle.fill" : icon)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 14)
                .frame(minHeight: 40)
                .background(isOn.wrappedValue ? Color.indigo : Color.secondary.opacity(0.15), in: Capsule())
                .foregroundStyle(isOn.wrappedValue ? Color.white : Color.primary)
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isOn.wrappedValue ? .isSelected : [])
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
            HStack {
                if !tools { chip("Reasoning", "brain", $think) }
                chip("Agent (Apple)", "wand.and.stars", $tools)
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
                        chat.send(trimmed, modelPath: store.selected.map { store.modelURL(for: $0).path }, think: think, tools: tools)
                        prompt = ""
                    }
                } label: {
                    Image(systemName: chat.isBusy ? "stop.circle.fill" : "arrow.up.circle.fill").font(.largeTitle)
                }
                .disabled(!chat.isBusy && (trimmed.isEmpty || (!tools && store.selected == nil)))
            }
        }
        .padding()
        .background(.bar)
    }
}
