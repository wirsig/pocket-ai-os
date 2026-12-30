import SwiftUI

struct ChatView: View {
    @EnvironmentObject private var store: LocalModelStore
    @EnvironmentObject private var chat: ChatViewModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var prompt = ""

    private var trimmed: String { prompt.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    LazyVStack(spacing: 12) {
                        ForEach(chat.messages) { message in
                            Text(message.text.isEmpty ? "…" : message.text)
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(12)
                                .background(message.isUser ? Color.indigo.opacity(0.15) : Color.secondary.opacity(0.10),
                                            in: RoundedRectangle(cornerRadius: 14))
                        }
                    }
                    .padding()
                }
                .defaultScrollAnchor(.bottom)
                .scrollDismissesKeyboard(.interactively)

                Text(store.selected == nil ? "Zuerst im Tab „Modelle“ ein Modell importieren." : chat.status)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack(spacing: 10) {
                    TextField("Nachricht eingeben …", text: $prompt, axis: .vertical)
                        .lineLimit(1...5)
                        .textFieldStyle(.roundedBorder)
                    Button {
                        if chat.isBusy {
                            chat.stop()
                        } else if let model = store.selected {
                            chat.send(trimmed, modelPath: store.modelURL(for: model).path)
                            prompt = ""
                        }
                    } label: {
                        Image(systemName: chat.isBusy ? "stop.circle.fill" : "arrow.up.circle.fill").font(.title)
                    }
                    .disabled(!chat.isBusy && (trimmed.isEmpty || store.selected == nil))
                }
                .padding()
            }
            .navigationTitle("AI Chat")
            .toolbar {
                Button("Neu") { chat.clear() }.disabled(chat.isBusy)
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .background { chat.stop() }
            }
        }
    }
}
