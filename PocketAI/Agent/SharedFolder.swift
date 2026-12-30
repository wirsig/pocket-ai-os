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
        var total: Int64 = 0, count = 0
        var lines: [String] = []
        for file in files {
            let values = try file.resourceValues(forKeys: [.fileSizeKey, .isDirectoryKey])
            if values.isDirectory == true { continue }
            let size = Int64(values.fileSize ?? 0)
            total += size
            count += 1
            if lines.count < 30 { lines.append("\(file.lastPathComponent): \(size.formatted(.byteCount(style: .file)))") }
        }
        // Summe zuerst, damit das Modell nicht selbst rechnen muss.
        return "Ordner \(url.lastPathComponent): \(count) Dateien, zusammen \(total.formatted(.byteCount(style: .file)))\n"
            + lines.joined(separator: "\n")
    }
}
