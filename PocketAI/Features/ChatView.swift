import SwiftUI

struct ChatView: View {
    @EnvironmentObject private var store: LocalModelStore
    @EnvironmentObject private var chat: ChatViewModel
    @AppStorage("think") private var think = false
    @AppStorage("tools") private var tools = false
    @State private var prompt = ""
    @State private var token = ""
    @State private var showModels = false
    @State private var showToken = false
    @AppStorage("myEmail") private var myEmail = ""
    @State private var showEmail = false
    @State private var showFolder = false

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
                    Button("Modelle", systemImage: "cpu") { showModels = true }.disabled(chat.isBusy)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Menu("Mehr", systemImage: "ellipsis.circle") {
                        Button("Meine E-Mail", systemImage: "envelope") { showEmail = true }
                        Button("Ordner freigeben", systemImage: "folder") { showFolder = true }
                        Button("GitHub-Token", systemImage: "key") { showToken = true }
                        Button("Chat löschen", systemImage: "trash", role: .destructive) { chat.clear() }
                            .disabled(chat.isBusy)
                    }
                }
            }
            .onChange(of: store.models.count) { old, new in
                // Gelöschtes Modell aus dem Speicher werfen.
                if new < old { Task { await LlamaEngine.shared.unload() } }
            }
            .sheet(isPresented: $showModels) { ModelLibraryView() }
            .alert("Meine E-Mail", isPresented: $showEmail) {
                TextField("name@beispiel.de", text: $myEmail).textInputAutocapitalization(.never)
                Button("Fertig") {}
            }
            .fileImporter(isPresented: $showFolder, allowedContentTypes: [.folder]) { result in
                if let url = try? result.get() { try? SharedFolder.save(url) }
            }
            .alert("GitHub-Token", isPresented: $showToken) {
                SecureField("Token", text: $token)
                Button("Speichern") { Keychain.token = token; token = "" }
                Button("Abbrechen", role: .cancel) { token = "" }
            } message: {
                Text("Wird im Schlüsselbund gespeichert. Leer speichern löscht ihn.")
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
                if !message.text.isEmpty && !chat.isBusy {
                    Button("Als Mail öffnen", systemImage: "envelope") { openMail(message.text) }
                        .font(.caption)
                        .buttonStyle(.bordered)
                }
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

    // Fallback ohne Modell: Die Antwort direkt als Mail-Entwurf öffnen.
    private func openMail(_ text: String) {
        let call = ToolCall(name: "compose_mail",
                            arguments: ["to": myEmail, "subject": "Von Pocket AI", "body": text])
        Task { _ = try? await AgentTools.run(call) }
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
