import SwiftUI

struct AgentView: View {
    @State private var task = ""

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("Was soll der Agent erledigen?")
                    .font(.headline)
                TextField("Aufgabe beschreiben …", text: $task, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                Button("Aufgabe vorbereiten") {
                    // Agent planner and permission-gated tools are added next.
                }
                .buttonStyle(.borderedProminent)
                .disabled(task.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                Text("Der Agent wird später erst einen Plan anzeigen. Dateiänderungen und andere Aktionen benötigen deine Bestätigung.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding()
            .navigationTitle("Agent")
        }
    }
}
