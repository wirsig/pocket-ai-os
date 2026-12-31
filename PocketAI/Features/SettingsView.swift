import SwiftUI
@preconcurrency import EventKit
@preconcurrency import Contacts

struct SettingsView: View {
    @Environment(\.openURL) private var openURL
    @AppStorage("myEmail") private var email = ""
    @State private var token = ""
    @State private var hasToken = Keychain.token != nil
    @State private var folderReady = UserDefaults.standard.data(forKey: "sharedFolder") != nil
    @State private var showFolder = false
    @State private var showModels = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Einrichtung") {
                    check("Apple-Modell bereit", AppleAgent.unavailableReason == nil)
                    TextField("Meine E-Mail", text: $email)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.emailAddress)
                    Button { showFolder = true } label: { check("Ordner freigeben (z. B. Downloads)", folderReady) }
                    Button("Qwen-Modelle verwalten") { showModels = true }
                    Button("iOS-Berechtigungen öffnen") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                }
                Section("Berechtigungen (werden bei der ersten Nutzung abgefragt)") {
                    check("Kalender", EKEventStore.authorizationStatus(for: .event) == .fullAccess)
                    check("Erinnerungen", EKEventStore.authorizationStatus(for: .reminder) == .fullAccess)
                    check("Kontakte", CNContactStore.authorizationStatus(for: .contacts) == .authorized)
                }
                Section("GitHub") {
                    SecureField(hasToken ? "Token gespeichert" : "Token", text: $token)
                    Button("Token speichern") { Keychain.token = token; token = ""; hasToken = Keychain.token != nil }
                        .disabled(token.isEmpty)
                    if hasToken { Button("Token löschen", role: .destructive) { Keychain.token = nil; hasToken = false } }
                }
            }
            .navigationTitle("Einstellungen")
            .sheet(isPresented: $showModels) { ModelLibraryView() }
            .fileImporter(isPresented: $showFolder, allowedContentTypes: [.folder]) { result in
                if let url = try? result.get(), (try? SharedFolder.save(url)) != nil { folderReady = true }
            }
        }
    }

    private func check(_ title: String, _ done: Bool) -> some View {
        Label(title, systemImage: done ? "checkmark.circle.fill" : "circle")
    }
}

struct ChatListView: View {
    @EnvironmentObject private var chat: ChatViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(chat.chats) { item in
                    Button(item.title) { chat.select(item.id); dismiss() }
                }
                .onDelete { chat.delete($0) }
            }
            .navigationTitle("Chats")
        }
    }
}
