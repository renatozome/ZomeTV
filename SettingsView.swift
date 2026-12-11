import SwiftUI

struct SettingsView: View {
    @ObservedObject var store: PlaylistStore
    @Environment(\.dismiss) var dismiss
    @State private var text = ""
    @State private var epgText = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Link da playlist M3U") {
                    TextField("https://...", text: $text)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                }
                Section {
                    TextField("https://... (opcional)", text: $epgText)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                } header: {
                    Text("Link do guia de programação (EPG)")
                } footer: {
                    Text("Deixe vazio para usar o link que a própria playlist informar, se existir.")
                }
                Section {
                    Button("Salvar e carregar") {
                        store.playlistURL = text
                        store.epgOverride = epgText
                        dismiss()
                        Task { await store.load() }
                    }
                    Button("Voltar para a playlist de exemplo", role: .destructive) {
                        store.playlistURL = ""
                        store.epgOverride = ""
                        dismiss()
                        Task { await store.load() }
                    }
                }
            }
            .navigationTitle("Playlist")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Button("Fechar") { dismiss() }
            }
            .onAppear {
                text = store.playlistURL
                epgText = store.epgOverride
            }
        }
    }
}
