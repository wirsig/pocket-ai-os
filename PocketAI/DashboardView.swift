import SwiftUI

struct DashboardView: View {
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("POCKET AI OS")
                            .font(.caption.weight(.bold))
                            .tracking(2)
                            .foregroundStyle(.secondary)
                        Text("Dein lokaler KI-Arbeitsplatz")
                            .font(.largeTitle.bold())
                        Text("Privat. Lokal. Unter deiner Kontrolle.")
                            .foregroundStyle(.secondary)
                    }

                    ModelStatusCard()

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Arbeitsbereiche")
                            .font(.title2.bold())
                        FeatureRow(icon: "bubble.left.and.bubble.right", title: "AI Chat", detail: "Lokaler Chat mit deinem Modell")
                        FeatureRow(icon: "chevron.left.forwardslash.chevron.right", title: "Code Studio", detail: "Projekte lesen und Codeänderungen prüfen")
                        FeatureRow(icon: "point.3.connected.trianglepath.dotted", title: "Agent", detail: "Aufgaben planen und freigegebene Tools nutzen")
                    }

                    Text("Dies ist der Starter-Build. Die lokale Inferenz-Engine wird im nächsten Schritt ergänzt.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding()
            }
            .navigationTitle("Pocket AI")
        }
    }
}

private struct ModelStatusCard: View {
    @StateObject private var modelStore = LocalModelStore()

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Lokales Modell", systemImage: "cpu")
                    .font(.headline)
                Spacer()
                Text(modelStore.status)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            Text("Noch kein Modell installiert")
                .font(.title3.bold())
            Text("Geplant: Qwen3-4B Q4_K_M · GGUF")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            ProgressView(value: 0)
            Text("Modelle werden später separat geladen und nicht in die IPA gepackt.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.indigo.opacity(0.08), in: RoundedRectangle(cornerRadius: 18))
    }
}

private struct FeatureRow: View {
    let icon: String
    let title: String
    let detail: String

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .font(.title2)
                .frame(width: 42, height: 42)
                .background(.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.headline)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(.vertical, 4)
    }
}
