import Foundation
import PDFKit

/// Ein vom Nutzer freigegebener Ordner (z. B. Downloads), nur lesend.
enum SharedFolder {
    private static let key = "sharedFolder"

    static func save(_ url: URL) throws {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        UserDefaults.standard.set(try url.bookmarkData(), forKey: key)
    }

    /// Text aus Textdateien und PDFs, nur der Anfang (kleiner Kontext).
    static func text(of url: URL) throws -> String {
        let content = url.pathExtension.lowercased() == "pdf"
            ? PDFDocument(url: url)?.string ?? "" : try String(contentsOf: url, encoding: .utf8)
        return content.isEmpty ? "Kein lesbarer Text (evtl. ein Scan)" : content
    }

    static func read(_ path: String) throws -> String {
        let folder = try folder()
        let access = folder.startAccessingSecurityScopedResource()
        defer { if access { folder.stopAccessingSecurityScopedResource() } }
        guard let safe = ReplyParser.safePath(path) else { throw ToolError("Ungültiger Pfad") }
        return try text(of: folder.appendingPathComponent(safe))
    }

    private static func folder() throws -> URL {
        guard let data = UserDefaults.standard.data(forKey: key) else {
            throw ToolError("Kein Ordner freigegeben. Im Menü „Ordner freigeben“ wählen.")
        }
        var stale = false
        return try URL(resolvingBookmarkData: data, bookmarkDataIsStale: &stale)
    }

    /// Ziel im freigegebenen Ordner. Der Zugriff bleibt bis zum App-Ende offen.
    static func target(_ path: String) throws -> URL {
        let base = try folder()
        _ = base.startAccessingSecurityScopedResource()
        return base.appendingPathComponent(path)
    }

    static func list() throws -> String {
        let url = try folder()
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
