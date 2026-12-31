import Foundation

/// Übersetzt technische Fehler in verständliche Hinweise.
enum ErrorText {
    static func friendly(_ error: Error) -> String {
        if error is URLError { return "Keine Verbindung. Prüfe das Internet und versuch es erneut." }
        switch (error as? CocoaError)?.code {
        case .fileNoSuchFile?, .fileReadNoSuchFile?: return "Datei nicht gefunden. Lass dir zuerst die Dateien auflisten."
        case .fileWriteFileExists?: return "Am Ziel gibt es schon eine Datei mit diesem Namen."
        case .fileReadInapplicableStringEncoding?: return "Das ist keine lesbare Textdatei."
        case .fileReadNoPermission?: return "Kein Zugriff. Gib den Ordner in den Einstellungen neu frei."
        default: break
        }
        let raw = String(describing: error)
        if raw.contains("exceededContextWindowSize") { return "Das war zu viel auf einmal. Starte einen neuen Chat oder stell eine kleinere Aufgabe." }
        if raw.contains("guardrail") || raw.contains("refusal") { return "Apples Modell hat diese Anfrage abgelehnt." }
        return error.localizedDescription
    }
}
