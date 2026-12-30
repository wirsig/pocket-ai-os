import AppIntents
import FoundationModels

/// Übergibt Aufgaben aus Siri oder Kurzbefehlen an den Chat.
@MainActor
final class Inbox: ObservableObject {
    static let shared = Inbox()
    @Published var task: String?
}

struct AskPocketAI: AppIntent {
    static let title: LocalizedStringResource = "Pocket AI fragen"
    static let description = IntentDescription("Beantwortet eine Frage oder bearbeitet Text, ohne die App zu öffnen.")

    @Parameter(title: "Text") var text: String

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let session = LanguageModelSession(instructions: "Antworte kurz und auf Deutsch.")
        let answer = try await session.respond(to: text).content
        return .result(value: answer, dialog: "\(answer)")
    }
}

struct RunPocketAgent: AppIntent {
    static let title: LocalizedStringResource = "Pocket AI Aufgabe"
    static let openAppWhenRun = true

    @Parameter(title: "Aufgabe") var task: String

    @MainActor
    func perform() async throws -> some IntentResult {
        Inbox.shared.task = task
        return .result()
    }
}

struct PocketShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: AskPocketAI(), phrases: ["Frag \(.applicationName)"],
                    shortTitle: "Fragen", systemImageName: "sparkles")
        AppShortcut(intent: RunPocketAgent(), phrases: ["Neue Aufgabe für \(.applicationName)"],
                    shortTitle: "Aufgabe", systemImageName: "wand.and.stars")
    }
}
