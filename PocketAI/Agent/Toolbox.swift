import UIKit
import Security
@preconcurrency import EventKit
@preconcurrency import Contacts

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

struct ToolArguments {
    let values: [String: String]
    func callAsFunction(_ key: String) throws -> String {
        guard let value = values[key] else { throw ToolError("Argument fehlt: \(key)") }
        return value
    }
}

/// Ein Werkzeug: Name, Beschreibung, Argumente, Freigabe und Ausführung an einer Stelle.
struct ToolSpec {
    let name: String
    let info: String
    let keys: [String]
    let auto: Bool // true: läuft ohne Rückfrage (nur Auflisten)
    let run: @MainActor (ToolArguments) async throws -> String
}

@MainActor
enum Toolbox {
    static let all: [ToolSpec] = [
        ToolSpec(name: "compose_mail", info: "Mail-Entwurf öffnen", keys: ["to", "subject", "body"], auto: false) { arg in
            var mail = URLComponents()
            mail.scheme = "mailto"
            mail.path = try arg("to")
            mail.queryItems = [URLQueryItem(name: "subject", value: try arg("subject")),
                               URLQueryItem(name: "body", value: try arg("body"))]
            guard let link = mail.url, await UIApplication.shared.open(link) else { throw ToolError("Keine Mail-App verfügbar") }
            return "Entwurf geöffnet. Der Nutzer muss selbst auf Senden tippen."
        },
        ToolSpec(name: "calendar_add", info: "Termin eintragen, start = yyyy-MM-dd HH:mm", keys: ["title", "start", "minutes"], auto: false) { arg in
            guard let start = Toolbox.date("yyyy-MM-dd HH:mm").date(from: try arg("start")) else { throw ToolError("Datum als yyyy-MM-dd HH:mm angeben") }
            let store = EKEventStore()
            guard try await store.requestFullAccessToEvents() else { throw ToolError("Kein Kalenderzugriff. Einstellungen > Apps > Pocket AI > Kalender > Voller Zugriff") }
            let event = EKEvent(eventStore: store)
            event.title = try arg("title")
            event.startDate = start
            event.endDate = start.addingTimeInterval(Double(Int(arg.values["minutes"] ?? "") ?? 60) * 60)
            event.calendar = store.defaultCalendarForNewEvents
            try store.save(event, span: .thisEvent)
            return "Termin eingetragen"
        },
        ToolSpec(name: "calendar_list", info: "Termine der nächsten Tage lesen", keys: ["days"], auto: false) { arg in
            let store = EKEventStore()
            guard try await store.requestFullAccessToEvents() else { throw ToolError("Kein Kalenderzugriff. Einstellungen > Apps > Pocket AI > Kalender > Voller Zugriff") }
            let days = min(max(Int(try arg("days")) ?? 7, 1), 60)
            let range = store.predicateForEvents(withStart: .now, end: .now.addingTimeInterval(Double(days) * 86400), calendars: nil)
            let lines = store.events(matching: range).prefix(30).map {
                "\(Toolbox.date("yyyy-MM-dd HH:mm").string(from: $0.startDate)) \($0.title ?? "")"
            }
            return lines.isEmpty ? "Keine Termine" : lines.joined(separator: "\n")
        },
        ToolSpec(name: "reminder_add", info: "Erinnerung anlegen", keys: ["title"], auto: false) { arg in
            let store = EKEventStore()
            guard try await store.requestFullAccessToReminders() else { throw ToolError("Kein Zugriff auf Erinnerungen. In den iOS-Einstellungen der App erlauben.") }
            let reminder = EKReminder(eventStore: store)
            reminder.title = try arg("title")
            reminder.calendar = store.defaultCalendarForNewReminders()
            try store.save(reminder, commit: true)
            return "Erinnerung angelegt"
        },
        ToolSpec(name: "find_contact", info: "Kontakt suchen", keys: ["name"], auto: false) { arg in
            let store = CNContactStore()
            guard try await store.requestAccess(for: .contacts) else { throw ToolError("Kein Kontaktzugriff. In den iOS-Einstellungen der App erlauben.") }
            let keys = [CNContactGivenNameKey, CNContactFamilyNameKey, CNContactPhoneNumbersKey, CNContactEmailAddressesKey] as [CNKeyDescriptor]
            let found = try store.unifiedContacts(matching: CNContact.predicateForContacts(matchingName: try arg("name")), keysToFetch: keys)
            let lines = found.prefix(5).map { contact in
                let phones = contact.phoneNumbers.map { $0.value.stringValue }
                let mails = contact.emailAddresses.map { $0.value as String }
                return "\(contact.givenName) \(contact.familyName): \((phones + mails).joined(separator: ", "))"
            }
            return lines.isEmpty ? "Nicht gefunden" : lines.joined(separator: "\n")
        },
        ToolSpec(name: "list_shared", info: "Downloads-Ordner: Anzahl, Größen, größte Datei", keys: [], auto: true) { arg in
            return try SharedFolder.list()
        },
        ToolSpec(name: "list_files", info: "Dateien im App-Ordner auflisten", keys: [], auto: true) { arg in
            let files = FileManager.default
            let all = files.enumerator(atPath: Toolbox.root.path)?.allObjects as? [String] ?? []
            return all.isEmpty ? "Keine Dateien" : all.prefix(100).map { name in
                let size = (try? files.attributesOfItem(atPath: Toolbox.root.appendingPathComponent(name).path)[.size]) as? Int64 ?? 0
                return "\(name): \(size.formatted(.byteCount(style: .file)))"
            }.joined(separator: "\n")
        },
        ToolSpec(name: "read_file", info: "Textdatei oder PDF abschnittsweise lesen. part = 1, 2, ... oder ende (neueste Chat-Nachrichten)", keys: ["path", "part"], auto: false) { arg in
            let files = FileManager.default
            // Erst im App-Ordner suchen, dann im freigegebenen Ordner.
            let local = try Toolbox.url(arg("path"))
            let content = try files.fileExists(atPath: local.path) ? SharedFolder.text(of: local) : SharedFolder.read(arg("path"))
            return ReplyParser.page(content, arg.values["part"])
        },
        ToolSpec(name: "write_file", info: "Textdatei erstellen. Pfad geteilt/... schreibt in den freigegebenen Ordner", keys: ["path", "content"], auto: false) { arg in
            let files = FileManager.default
            let target = try Toolbox.url(arg("path"))
            try files.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            try arg("content").write(to: target, atomically: true, encoding: .utf8)
            return "Gespeichert"
        },
        ToolSpec(name: "move_file", info: "Datei umbenennen oder verschieben. geteilt/... = freigegebener Ordner", keys: ["from", "to"], auto: false) { arg in
            let files = FileManager.default
            let source = try Toolbox.url(arg("from")), target = try Toolbox.url(arg("to"))
            try files.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            try files.moveItem(at: source, to: target) // schlägt fehl, wenn das Ziel existiert
            return "Verschoben"
        },
        ToolSpec(name: "web_search", info: "Im Internet suchen", keys: ["query"], auto: false) { arg in
            var link = URLComponents(string: "https://html.duckduckgo.com/html/")!
            link.queryItems = [URLQueryItem(name: "q", value: try arg("query"))]
            let html = (try? await Toolbox.load(link.url!)) ?? ""
            let pattern = /class="result__(?:a|snippet)"[^>]*>(.*?)<\/a>/.dotMatchesNewlines()
            let hits = html.matches(of: pattern).prefix(10).map { Toolbox.plain(String($0.1)) }
            return hits.isEmpty ? try await Toolbox.wikipedia(arg("query")) : String(hits.joined(separator: "\n").prefix(2500))
        },
        ToolSpec(name: "open_page", info: "Webseite abschnittsweise lesen, url mit https://, part = 1, 2, ...", keys: ["url", "part"], auto: false) { arg in
            guard let link = URL(string: try arg("url")), link.scheme == "https" else { throw ToolError("Nur https-Adressen") }
            return ReplyParser.page(Toolbox.plain(try await Toolbox.load(link)), arg.values["part"])
        },
        ToolSpec(name: "run_shortcut", info: "Kurzbefehl starten", keys: ["name", "input"], auto: false) { arg in
            return try await ShortcutBridge.start(name: arg("name"), input: arg.values["input"] ?? "")
        },
        ToolSpec(name: "ask_chatgpt", info: "ChatGPT fragen, nur wenn der Nutzer das verlangt", keys: ["question"], auto: false) { arg in
            // Nutzt den Kurzbefehl "Frag ChatGPT" mit Apples ChatGPT-Anbindung.
            return try await ShortcutBridge.start(name: "Frag ChatGPT", input: try arg("question"))
        },
        ToolSpec(name: "github_push", info: "Datei aus App-Ordner zu GitHub laden, repo = besitzer/name", keys: ["file", "repo", "remote_path", "message"], auto: false) { arg in
            return try await Toolbox.push(file: Toolbox.url(arg("file")), repo: arg("repo"), path: arg("remote_path"), message: arg("message"))
        }
    ]

    static let root = URL.documentsDirectory.standardizedFileURL

    // Der Agent darf den Dokumente-Ordner der App nicht verlassen.
    static func url(_ path: String) throws -> URL {
        guard let safe = ReplyParser.safePath(path) else { throw ToolError("Ungültiger Pfad") }
        if safe.hasPrefix("geteilt/") { return try SharedFolder.target(String(safe.dropFirst(8))) }
        return root.appendingPathComponent(safe)
    }

    static func date(_ format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = format
        return formatter
    }

    // Ersatz, falls DuckDuckGo blockiert.
    static func wikipedia(_ query: String) async throws -> String {
        var link = URLComponents(string: "https://de.wikipedia.org/w/api.php")!
        link.queryItems = ["action": "query", "list": "search", "format": "json", "srsearch": query]
            .map { URLQueryItem(name: $0.key, value: $0.value) }
        let json = try await load(link.url!)
        let object = try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any]
        let hits = (object?["query"] as? [String: Any])?["search"] as? [[String: Any]] ?? []
        let lines = hits.prefix(5).map { "\($0["title"] as? String ?? ""): \(plain($0["snippet"] as? String ?? ""))" }
        return lines.isEmpty ? "Keine Treffer" : "Nur Wikipedia:\n" + lines.joined(separator: "\n")
    }

    static func load(_ url: URL) async throws -> String {
        var request = URLRequest(url: url, timeoutInterval: 20)
        request.setValue("Mozilla/5.0 (iPhone)", forHTTPHeaderField: "User-Agent")
        let (data, _) = try await URLSession.shared.data(for: request)
        return String(decoding: data, as: UTF8.self)
    }

    static func plain(_ html: String) -> String {
        html.replacingOccurrences(of: "(?s)<(script|style)[^>]*>.*?</\\1>|<[^>]+>", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
    }
    static func push(file: URL, repo: String, path: String, message: String) async throws -> String {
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
        guard code == 200 || code == 201 else {
            let hint = [401: "Token ungültig oder abgelaufen", 403: "Token darf hier nicht schreiben", 404: "Repo nicht gefunden oder kein Zugriff"][code]
            throw ToolError(hint ?? "GitHub-Fehler \(code)") }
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
