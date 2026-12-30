import Foundation
import SwiftUI

@MainActor
final class LocalModelStore: ObservableObject {
    @Published private(set) var models: [LocalModel] = []
    @Published private(set) var selectedModelID: UUID?
    @Published private(set) var statusMessage = "Noch kein Modell importiert"

    @Published private(set) var isImporting = false

    var selected: LocalModel? { models.first { $0.id == selectedModelID } }

    private let fileManager = FileManager.default

    var modelsDirectory: URL {
        let support = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return support.appendingPathComponent("PocketAI/Models", isDirectory: true)
    }

    private var metadataURL: URL {
        modelsDirectory.appendingPathComponent("model-library.json")
    }

    init() {
        do {
            try prepareDirectory()
            loadLibrary()
        } catch {
            statusMessage = "Modellordner konnte nicht vorbereitet werden: \(error.localizedDescription)"
        }
    }

    func prepareDirectory() throws {
        try fileManager.createDirectory(at: modelsDirectory, withIntermediateDirectories: true)
    }

    func importModel(from sourceURL: URL) async throws {
        guard sourceURL.pathExtension.lowercased() == "gguf" else {
            throw ModelStoreError.invalidFileType
        }

        let didAccess = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if didAccess { sourceURL.stopAccessingSecurityScopedResource() }
        }

        try prepareDirectory()
        let destination = uniqueDestination(for: sourceURL.lastPathComponent)

        // Copy rather than move: the Files provider owns the original document.
        // Große Dateien im Hintergrund kopieren, damit die Oberfläche nicht einfriert.
        isImporting = true
        defer { isImporting = false }
        try await Task.detached {
            try FileManager.default.copyItem(at: sourceURL, to: destination)
            var file = destination
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try? file.setResourceValues(values)
        }.value

        let values = try destination.resourceValues(forKeys: [.fileSizeKey])
        let item = LocalModel(
            filename: destination.lastPathComponent,
            byteCount: Int64(values.fileSize ?? 0)
        )
        models.append(item)
        if selectedModelID == nil { selectedModelID = item.id }
        try saveLibrary()
        statusMessage = "Modell importiert: \(item.displayName)"
    }

    func select(_ model: LocalModel) {
        selectedModelID = model.id
        do {
            try saveLibrary()
            statusMessage = "Ausgewählt: \(model.displayName)"
        } catch {
            statusMessage = "Auswahl konnte nicht gespeichert werden."
        }
    }

    func delete(_ model: LocalModel) {
        let url = modelsDirectory.appendingPathComponent(model.filename)
        do {
            try fileManager.removeItem(at: url)
            models.removeAll { $0.id == model.id }
            if selectedModelID == model.id {
                selectedModelID = models.first?.id
            }
            try saveLibrary()
            statusMessage = "Modell gelöscht."
        } catch {
            statusMessage = "Löschen fehlgeschlagen: \(error.localizedDescription)"
        }
    }

    func modelURL(for model: LocalModel) -> URL {
        modelsDirectory.appendingPathComponent(model.filename)
    }

    private func uniqueDestination(for filename: String) -> URL {
        let base = URL(fileURLWithPath: filename).deletingPathExtension().lastPathComponent
        var candidate = modelsDirectory.appendingPathComponent(filename)
        var suffix = 2
        while fileManager.fileExists(atPath: candidate.path) {
            candidate = modelsDirectory.appendingPathComponent("\(base)-\(suffix).gguf")
            suffix += 1
        }
        return candidate
    }

    private func loadLibrary() {
        guard let data = try? Data(contentsOf: metadataURL),
              let saved = try? JSONDecoder().decode(SavedLibrary.self, from: data) else {
            scanDirectory()
            return
        }

        let existingFiles = Set((try? fileManager.contentsOfDirectory(atPath: modelsDirectory.path)) ?? [])
        models = saved.models.filter { existingFiles.contains($0.filename) }
        selectedModelID = saved.selectedModelID.flatMap { id in
            models.first(where: { $0.id == id })?.id
        } ?? models.first?.id
        statusMessage = models.isEmpty ? "Noch kein Modell importiert" : "\(models.count) Modell(e) verfügbar"
    }

    private func scanDirectory() {
        let filenames = (try? fileManager.contentsOfDirectory(atPath: modelsDirectory.path)) ?? []
        models = filenames
            .filter { $0.lowercased().hasSuffix(".gguf") }
            .compactMap { filename in
                let url = modelsDirectory.appendingPathComponent(filename)
                let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
                return LocalModel(filename: filename, byteCount: Int64(size))
            }
        selectedModelID = models.first?.id
        try? saveLibrary()
    }

    private func saveLibrary() throws {
        try prepareDirectory()
        let saved = SavedLibrary(models: models, selectedModelID: selectedModelID)
        let data = try JSONEncoder().encode(saved)
        try data.write(to: metadataURL, options: .atomic)
    }

    private struct SavedLibrary: Codable {
        let models: [LocalModel]
        let selectedModelID: UUID?
    }
}

enum ModelStoreError: LocalizedError {
    case invalidFileType

    var errorDescription: String? {
        switch self {
        case .invalidFileType:
            return "Bitte eine Datei mit der Endung .gguf auswählen."
        }
    }
}
