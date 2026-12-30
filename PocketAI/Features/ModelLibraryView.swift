import SwiftUI
import UniformTypeIdentifiers

struct ModelLibraryView: View {
    @EnvironmentObject private var store: LocalModelStore
    @State private var showingImporter = false
    @State private var importError: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Lokale Modellbibliothek", systemImage: "externaldrive.badge.cpu")
                            .font(.headline)
                        Text("GGUF-Dateien werden in den App-Speicher kopiert. Sie bleiben bei App-Updates normalerweise erhalten und sind nicht Teil der IPA.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        Button {
                            showingImporter = true
                        } label: {
                            Label("GGUF-Modell importieren", systemImage: "square.and.arrow.down")
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(store.isImporting)
                        if store.isImporting { ProgressView("Modell wird kopiert …") }
                    }
                    .padding(.vertical, 6)
                }

                Section("Installierte Modelle") {
                    if store.models.isEmpty {
                        ContentUnavailableView(
                            "Noch kein Modell",
                            systemImage: "cpu",
                            description: Text("Lade eine GGUF-Datei in die Dateien-App und importiere sie hier.")
                        )
                    } else {
                        ForEach(store.models) { model in
                            HStack(spacing: 12) {
                                Image(systemName: "doc.zipper")
                                    .font(.title2)
                                    .foregroundStyle(.indigo)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(model.displayName)
                                        .font(.headline)
                                        .lineLimit(2)
                                    Text("\(model.formattedSize) · GGUF")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                if model.id == store.selectedModelID {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundStyle(.green)
                                }
                            }
                            .contentShape(Rectangle())
                            .onTapGesture { store.select(model) }
                            .swipeActions {
                                Button(role: .destructive) {
                                    store.delete(model)
                                } label: {
                                    Label("Löschen", systemImage: "trash")
                                }
                            }
                        }
                    }
                }

                Section {
                    Text(store.statusMessage)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Text("Das ausgewählte Modell wird bei der ersten Chat-Nachricht geladen.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Modelle")
            .fileImporter(
                isPresented: $showingImporter,
                allowedContentTypes: [UTType(filenameExtension: "gguf") ?? .data],
                allowsMultipleSelection: false
            ) { result in
                Task {
                    do {
                        guard let url = try result.get().first else { return }
                        try await store.importModel(from: url)
                    } catch {
                        importError = error.localizedDescription
                    }
                }
            }
            .alert("Import fehlgeschlagen", isPresented: Binding(
                get: { importError != nil },
                set: { if !$0 { importError = nil } }
            )) {
                Button("OK", role: .cancel) { importError = nil }
            } message: {
                Text(importError ?? "")
            }
        }
    }
}
