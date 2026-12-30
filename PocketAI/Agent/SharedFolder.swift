import Foundation

/// Ein vom Nutzer freigegebener Ordner (z. B. Downloads), nur lesend.
enum SharedFolder {
    private static let key = "sharedFolder"

    static func save(_ url: URL) throws {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        UserDefaults.standard.set(try url.bookmarkData(), forKey: key)
    }

    static func list() throws -> String {
        guard let data = UserDefaults.standard.data(forKey: key) else {
            throw ToolError("Kein Ordner freigegeben. Im Menü „Ordner freigeben“ wählen.")
        }
        var stale = false
        let url = try URL(resolvingBookmarkData: data, bookmarkDataIsStale: &stale)
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let files = try FileManager.default.contentsOfDirectory(
            at: url, includingPropertiesForKeys: [.fileSizeKey, .isDirectoryKey], options: .skipsHiddenFiles)
        // Die App rechnet und sortiert, nicht das Modell.
        let entries: [(name: String, size: Int64)] = try files.compactMap { file in
            let values = try file.resourceValues(forKeys: [.fileSizeKey, .isDirectoryKey])
            return values.isDirectory == true ? nil : (file.lastPathComponent, Int64(values.fileSize ?? 0))
        }.sorted { $0.size > $1.size }
        func text(_ size: Int64) -> String { size.formatted(.byteCount(style: .file)) }
        let total = entries.reduce(0) { $0 + $1.size }
        let largest = entries.first.map { "Größte Datei: \($0.name) (\(text($0.size)))\n" } ?? ""
        let lines = entries.prefix(30).map { "\($0.name): \(text($0.size))" }
        return "Ordner \(url.lastPathComponent): \(entries.count) Dateien, zusammen \(text(total))\n" + largest
            + lines.joined(separator: "\n")
    }
}
