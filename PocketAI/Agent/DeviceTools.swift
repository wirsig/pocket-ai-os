import UIKit
@preconcurrency import EventKit
@preconcurrency import Contacts

@MainActor
enum DeviceTools {
    static let help = """
    calendar_list {"days"} - Termine der nächsten Tage lesen
    calendar_add {"title","start","minutes"} - Termin eintragen, start = yyyy-MM-dd HH:mm
    reminder_add {"title"} - Erinnerung anlegen
    find_contact {"name"} - Telefon und E-Mail eines Kontakts suchen
    web_search {"query"} - im Internet suchen
    open_page {"url"} - Text einer https-Seite lesen
    run_shortcut {"name","input"} - Kurzbefehl des Nutzers starten
    """

    static func date(_ format: String) -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = format
        return formatter
    }

    static func run(_ call: ToolCall) async throws -> String {
        func arg(_ key: String) throws -> String {
            guard let value = call.arguments[key] else { throw ToolError("Argument fehlt: \(key)") }
            return value
        }
        switch call.name {
        case "calendar_list":
            let store = EKEventStore()
            guard try await store.requestFullAccessToEvents() else { throw ToolError("Kein Kalenderzugriff. Einstellungen > Apps > Pocket AI > Kalender > Voller Zugriff") }
            let days = min(max(Int(try arg("days")) ?? 7, 1), 60)
            let range = store.predicateForEvents(withStart: .now, end: .now.addingTimeInterval(Double(days) * 86400), calendars: nil)
            let lines = store.events(matching: range).prefix(30).map {
                "\(date("yyyy-MM-dd HH:mm").string(from: $0.startDate)) \($0.title ?? "")"
            }
            return lines.isEmpty ? "Keine Termine" : lines.joined(separator: "\n")
        case "calendar_add":
            guard let start = date("yyyy-MM-dd HH:mm").date(from: try arg("start")) else { throw ToolError("Datum als yyyy-MM-dd HH:mm angeben") }
            let store = EKEventStore()
            guard try await store.requestFullAccessToEvents() else { throw ToolError("Kein Kalenderzugriff. Einstellungen > Apps > Pocket AI > Kalender > Voller Zugriff") }
            let event = EKEvent(eventStore: store)
            event.title = try arg("title")
            event.startDate = start
            event.endDate = start.addingTimeInterval(Double(Int(call.arguments["minutes"] ?? "") ?? 60) * 60)
            event.calendar = store.defaultCalendarForNewEvents
            try store.save(event, span: .thisEvent)
            return "Termin eingetragen"
        case "reminder_add":
            let store = EKEventStore()
            guard try await store.requestFullAccessToReminders() else { throw ToolError("Kein Zugriff auf Erinnerungen") }
            let reminder = EKReminder(eventStore: store)
            reminder.title = try arg("title")
            reminder.calendar = store.defaultCalendarForNewReminders()
            try store.save(reminder, commit: true)
            return "Erinnerung angelegt"
        case "find_contact":
            let store = CNContactStore()
            guard try await store.requestAccess(for: .contacts) else { throw ToolError("Kein Kontaktzugriff") }
            let keys = [CNContactGivenNameKey, CNContactFamilyNameKey, CNContactPhoneNumbersKey, CNContactEmailAddressesKey] as [CNKeyDescriptor]
            let found = try store.unifiedContacts(matching: CNContact.predicateForContacts(matchingName: try arg("name")), keysToFetch: keys)
            let lines = found.prefix(5).map { contact in
                let phones = contact.phoneNumbers.map { $0.value.stringValue }
                let mails = contact.emailAddresses.map { $0.value as String }
                return "\(contact.givenName) \(contact.familyName): \((phones + mails).joined(separator: ", "))"
            }
            return lines.isEmpty ? "Nicht gefunden" : lines.joined(separator: "\n")
        case "web_search":
            var link = URLComponents(string: "https://html.duckduckgo.com/html/")!
            link.queryItems = [URLQueryItem(name: "q", value: try arg("query"))]
            let html = (try? await load(link.url!)) ?? ""
            let pattern = /class="result__(?:a|snippet)"[^>]*>(.*?)<\/a>/.dotMatchesNewlines()
            let hits = html.matches(of: pattern).prefix(10).map { plain(String($0.1)) }
            return hits.isEmpty ? try await wikipedia(arg("query")) : String(hits.joined(separator: "\n").prefix(2500))
        case "open_page":
            guard let link = URL(string: try arg("url")), link.scheme == "https" else { throw ToolError("Nur https-Adressen") }
            return String(plain(try await load(link)).prefix(2500))
        case "run_shortcut":
            return try await ShortcutBridge.start(name: arg("name"), input: call.arguments["input"] ?? "")
        default:
            throw ToolError("Unbekanntes Werkzeug")
        }
    }

    // Ersatz, falls DuckDuckGo blockiert.
    private static func wikipedia(_ query: String) async throws -> String {
        var link = URLComponents(string: "https://de.wikipedia.org/w/api.php")!
        link.queryItems = ["action": "query", "list": "search", "format": "json", "srsearch": query]
            .map { URLQueryItem(name: $0.key, value: $0.value) }
        let json = try await load(link.url!)
        let object = try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any]
        let hits = (object?["query"] as? [String: Any])?["search"] as? [[String: Any]] ?? []
        let lines = hits.prefix(5).map { "\($0["title"] as? String ?? ""): \(plain($0["snippet"] as? String ?? ""))" }
        return lines.isEmpty ? "Keine Treffer" : "Nur Wikipedia:\n" + lines.joined(separator: "\n")
    }

    private static func load(_ url: URL) async throws -> String {
        var request = URLRequest(url: url, timeoutInterval: 20)
        request.setValue("Mozilla/5.0 (iPhone)", forHTTPHeaderField: "User-Agent")
        let (data, _) = try await URLSession.shared.data(for: request)
        return String(decoding: data, as: UTF8.self)
    }

    private static func plain(_ html: String) -> String {
        html.replacingOccurrences(of: "(?s)<(script|style)[^>]*>.*?</\\1>|<[^>]+>", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
    }
}
