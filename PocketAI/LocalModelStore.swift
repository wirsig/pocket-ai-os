import Foundation

@MainActor
final class LocalModelStore: ObservableObject {
    @Published private(set) var status = "Nicht eingerichtet"

    /// Model files will live outside the app bundle so app updates do not
    /// overwrite or re-download multi-gigabyte weights.
    var modelsDirectory: URL {
        let support = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first!
        return support.appendingPathComponent("Models", isDirectory: true)
    }

    func prepareModelsDirectory() throws {
        try FileManager.default.createDirectory(
            at: modelsDirectory,
            withIntermediateDirectories: true
        )
    }
}
