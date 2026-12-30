import Foundation

struct LocalModel: Identifiable, Hashable, Codable {
    let id: UUID
    let filename: String
    let byteCount: Int64
    let importedAt: Date

    init(id: UUID = UUID(), filename: String, byteCount: Int64, importedAt: Date = .now) {
        self.id = id
        self.filename = filename
        self.byteCount = byteCount
        self.importedAt = importedAt
    }

    var displayName: String {
        URL(fileURLWithPath: filename).deletingPathExtension().lastPathComponent
    }

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: byteCount, countStyle: .file)
    }
}
