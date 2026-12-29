import SwiftUI

struct DashboardView: View {
    @StateObject private var modelStore = LocalModelStore()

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

                    VStack(alignment: .leading, spacing: 10) {
                        Label("Modellstatus", systemImage: "cpu")
                            .font(.headline)
                        if let selected = modelStore.models.first(where: { $0.id == modelStore.selectedModelID }) {
                            Text(selected.displayName).font(.title3.bold())
                            Text("\(selected.formattedSize) · importiert")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            Text("Noch kein Modell importiert")
                                .font(.title3.bold())
                            Text("Öffne den Tab „Modelle“, um eine GGUF-Datei hinzuzufügen.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.indigo.opacity(0.08), in: RoundedRectangle(cornerRadius: 18))

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Arbeitsbereiche").font(.title2.bold())
                        FeatureRow(icon: "bubble.left.and.bubble.right", title: "AI Chat", detail: "Lokaler Chat – Engine folgt")
                        FeatureRow(icon: "chevron.left.forwardslash.chevron.right", title: "Code Studio", detail: "Dateien, Kontext und Diffs")
                        FeatureRow(icon: "point.3.connected.trianglepath.dotted", title: "Agent", detail: "Aufgaben mit Freigabe")
                    }
                    Text("Phase 2: lokale Modellbibliothek. Die Inferenz-Engine wird separat integriert.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding()
            }
            .navigationTitle("Pocket AI")
        }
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
