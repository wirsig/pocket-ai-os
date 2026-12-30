import UIKit

/// Startet Kurzbefehle und wartet über x-callback-url auf deren Ergebnis.
@MainActor
enum ShortcutBridge {
    private static var waiting: CheckedContinuation<String, Never>?
    private static var run = 0

    static func start(name: String, input: String) async throws -> String {
        var link = URLComponents(string: "shortcuts://x-callback-url/run-shortcut")!
        link.queryItems = [
            URLQueryItem(name: "name", value: name),
            URLQueryItem(name: "input", value: "text"),
            URLQueryItem(name: "text", value: input),
            URLQueryItem(name: "x-success", value: "pocketai://done"),
            URLQueryItem(name: "x-cancel", value: "pocketai://cancel"),
            URLQueryItem(name: "x-error", value: "pocketai://error")
        ]
        guard let url = link.url else { throw ToolError("Ungültiger Kurzbefehl") }
        finish("Abgebrochen")
        run += 1
        let current = run
        return await withCheckedContinuation { continuation in
            waiting = continuation
            Task {
                if await !UIApplication.shared.open(url) { finish("Kurzbefehle nicht verfügbar") }
                try? await Task.sleep(for: .seconds(60))
                if current == run { finish("Keine Rückmeldung vom Kurzbefehl") }
            }
        }
    }

    static func handle(_ url: URL) {
        guard url.scheme == "pocketai" else { return }
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String { items.first { $0.name == name }?.value ?? "" }
        switch url.host() {
        case "done": finish("Kurzbefehl fertig. \(value("result").prefix(1500))")
        case "error": finish("Kurzbefehl-Fehler: \(value("errorMessage"))")
        default: finish("Kurzbefehl abgebrochen")
        }
    }

    static func finish(_ result: String) {
        waiting?.resume(returning: result)
        waiting = nil
    }
}
