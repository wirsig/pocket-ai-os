import UIKit
import Security

struct ToolCall: Decodable {
    let name: String
    let arguments: [String: String]
    var summary: String {
        name + "\n" + arguments.sorted { $0.key < $1.key }.map { "\($0.key): \($0.value)" }.joined(separator: "\n")
    }
}

struct ToolError: LocalizedError {
    let errorDescription: String?
    init(_ text: String) { errorDescription = text }
}

@MainActor
enum AgentTools {
    static let help = """
    list_files {} - Dateien im App-Ordner mit Größe
    list_shared {} - freigegebenen Ordner (z. B. Downloads) mit Anzahl und Größen lesen
    read_file {"path"} - Textdatei lesen
    write_file {"path","content"} - Datei erstellen oder überschreiben
    move_file {"from","to"} - umbenennen oder verschieben
    compose_mail {"to","subject","body"} - Mail-Entwurf öffnen
    github_push {"file","repo","remote_path","message"} - lokale Datei zu GitHub hochladen, repo = besitzer/name
    \(DeviceTools.help)
    """

    static let root = URL.documentsDirectory.standardizedFileURL

    // Der Agent darf den Dokumente-Ordner der App nicht verlassen.
    static func url(_ path: String) throws -> URL {
        guard let safe = ReplyParser.safePath(path) else { throw ToolError("Ungültiger Pfad") }
        return root.appendingPathComponent(safe)
    }

    static func run(_ call: ToolCall) async throws -> String {
        func arg(_ key: String) throws -> String {
            guard let value = call.arguments[key] else { throw ToolError("Argument fehlt: \(key)") }
            return value
        }
        let files = FileManager.default
        switch call.name {
        case "list_files":
            let all = files.enumerator(atPath: root.path)?.allObjects as? [String] ?? []
            return all.isEmpty ? "Keine Dateien" : all.prefix(100).map { name in
                let size = (try? files.attributesOfItem(atPath: root.appendingPathComponent(name).path)[.size]) as? Int64 ?? 0
                return "\(name): \(size.formatted(.byteCount(style: .file)))"
            }.joined(separator: "\n")
        case "list_shared":
            return try SharedFolder.list()
        case "read_file":
            // Erst im App-Ordner suchen, dann im freigegebenen Ordner.
            let local = try url(arg("path"))
            return try files.fileExists(atPath: local.path) ? SharedFolder.text(of: local) : SharedFolder.read(arg("path"))
        case "write_file":
            let target = try url(arg("path"))
            try files.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            try arg("content").write(to: target, atomically: true, encoding: .utf8)
            return "Gespeichert"
        case "move_file":
            let source = try url(arg("from")), target = try url(arg("to"))
            try files.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            try files.moveItem(at: source, to: target) // schlägt fehl, wenn das Ziel existiert
            return "Verschoben"
        case "compose_mail":
            var mail = URLComponents()
            mail.scheme = "mailto"
            mail.path = try arg("to")
            mail.queryItems = [URLQueryItem(name: "subject", value: try arg("subject")),
                               URLQueryItem(name: "body", value: try arg("body"))]
            guard let link = mail.url, await UIApplication.shared.open(link) else { throw ToolError("Keine Mail-App verfügbar") }
            return "Entwurf geöffnet. Der Nutzer muss selbst auf Senden tippen."
        case "github_push":
            return try await push(file: url(arg("file")), repo: arg("repo"), path: arg("remote_path"), message: arg("message"))
        default:
            return try await DeviceTools.run(call)
        }
    }

    private static func push(file: URL, repo: String, path: String, message: String) async throws -> String {
        guard repo.wholeMatch(of: /[\w.-]+\/[\w.-]+/) != nil, !repo.contains(".."), !path.contains("..") else {
            throw ToolError("Ungültiges Repo oder Ziel")
        }
        guard let token = Keychain.token, !token.isEmpty else { throw ToolError("Kein GitHub-Token hinterlegt") }
        let endpoint = URL(string: "https://api.github.com/repos/\(repo)/contents")!.appendingPathComponent(path)
        var request = URLRequest(url: endpoint)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        // Existiert die Datei schon, verlangt GitHub ihre aktuelle SHA.
        let (old, _) = try await URLSession.shared.data(for: request)
        var body = ["message": message, "content": try Data(contentsOf: file).base64EncodedString()]
        body["sha"] = (try? JSONSerialization.jsonObject(with: old) as? [String: Any])?["sha"] as? String
        request.httpMethod = "PUT"
        request.httpBody = try JSONEncoder().encode(body)
        let (_, response) = try await URLSession.shared.data(for: request)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200 || code == 201 else { throw ToolError("GitHub-Fehler \(code)") }
        return "Hochgeladen nach \(repo)/\(path)"
    }
}

enum Keychain {
    private static var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "PocketAI.github"]
    }

    static var token: String? {
        get {
            var result: CFTypeRef?
            let search = query.merging([kSecReturnData as String: true]) { $1 }
            guard SecItemCopyMatching(search as CFDictionary, &result) == errSecSuccess,
                  let data = result as? Data else { return nil }
            return String(data: data, encoding: .utf8)
        }
        set {
            SecItemDelete(query as CFDictionary)
            guard let newValue, !newValue.isEmpty else { return }
            let item = query.merging([kSecValueData as String: Data(newValue.utf8)]) { $1 }
            SecItemAdd(item as CFDictionary, nil)
        }
    }
}
