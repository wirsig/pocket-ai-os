import SwiftUI

struct CodeStudioView: View {
    @State private var projectName = ""

    var body: some View {
        NavigationStack {
            ContentUnavailableView {
                Label("Code Studio", systemImage: "chevron.left.forwardslash.chevron.right")
            } description: {
                Text("Hier kommt die Projektverwaltung mit Dateiauswahl, Code-Kontext, Diff-Vorschau und bestätigten Änderungen hin.")
            } actions: {
                Text("Noch kein Projekt geöffnet")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .navigationTitle("Code Studio")
        }
    }
}
