import SwiftUI

struct ChatView: View {
    @State private var prompt = ""
    @State private var messages: [String] = [
        "Pocket AI ist bereit. Die lokale Modell-Engine wird im nächsten Schritt eingebaut."
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        ForEach(Array(messages.enumerated()), id: \.offset) { _, message in
                            Text(message)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(12)
                                .background(.secondary.opacity(0.10), in: RoundedRectangle(cornerRadius: 14))
                        }
                    }
                    .padding()
                }

                HStack(spacing: 10) {
                    TextField("Nachricht eingeben …", text: $prompt, axis: .vertical)
                        .textFieldStyle(.roundedBorder)
                    Button {
                        let trimmed = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        messages.append("Du: \(trimmed)")
                        messages.append("Noch keine KI verbunden – die lokale Inferenz folgt im nächsten Build.")
                        prompt = ""
                    } label: {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.title)
                    }
                    .disabled(prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding()
            }
            .navigationTitle("AI Chat")
        }
    }
}
