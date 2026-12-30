import SwiftUI

struct AgentView: View {
    @EnvironmentObject private var store: LocalModelStore
    @StateObject private var agent = AgentViewModel()
    @State private var goal = ""
    @AppStorage("agentThink") private var think = false
    @State private var token = ""
    @State private var showToken = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TextField("Aufgabe beschreiben …", text: $goal, axis: .vertical)
                    Toggle("Reasoning (langsamer)", isOn: $think).disabled(agent.isBusy)
                    if agent.isBusy {
                        Button("Stopp", role: .destructive) { agent.stop() }
                    } else {
                        Button("Starten") {
                            if let model = store.selected {
                                agent.start(goal, modelPath: store.modelURL(for: model).path, think: think)
                            }
                        }
                        .disabled(goal.isEmpty || store.selected == nil)
                    }
                }
                if let call = agent.pending {
                    Section("Freigabe nötig") {
                        Text(call.summary).font(.footnote.monospaced())
                        Button("Ausführen") { agent.decide(true) }
                        Button("Ablehnen", role: .destructive) { agent.decide(false) }
                    }
                    .buttonStyle(.borderless)
                }
                Section("Verlauf") {
                    ForEach(Array(agent.log.enumerated()), id: \.offset) { Text($0.element).textSelection(.enabled) }
                    if agent.isBusy && agent.pending == nil { ProgressView() }
                }
            }
            .navigationTitle("Agent")
            .toolbar { Button("GitHub-Token") { showToken = true } }
            .alert("GitHub-Token", isPresented: $showToken) {
                SecureField("Token", text: $token)
                Button("Speichern") { Keychain.token = token; token = "" }
                Button("Abbrechen", role: .cancel) { token = "" }
            } message: {
                Text("Wird im Schlüsselbund gespeichert. Leer speichern löscht ihn.")
            }
        }
    }
}
