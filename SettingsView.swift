import SwiftUI

struct PlaylistEditor: View {
    @Environment(\.dismiss) private var dismiss
    @State var draft: PlaylistSource
    let isNew: Bool
    let onSave: (PlaylistSource) -> Void

    var body: some View {
        NavigationStack {
            Form {
                Section("Nome") {
                    TextField("Ex.: Brasil", text: $draft.name)
                }
                Section("Link da playlist M3U") {
                    TextField("https://...", text: $draft.url)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                }
                Section {
                    TextField("https://... (opcional)", text: $draft.epg)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                } header: {
                    Text("Guia de programação (EPG)")
                } footer: {
                    Text("Deixe vazio para usar o link que a própria playlist informar, se existir.")
                }
            }
            .navigationTitle(isNew ? "Nova playlist" : "Editar playlist")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancelar") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Salvar") {
                        onSave(draft)
                        dismiss()
                    }
                    .disabled(draft.url.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
}

struct SettingsView: View {
    @Bindable var store: PlaylistStore
    @Environment(\.dismiss) private var dismiss
    @State private var editing: PlaylistSource?
    @AppStorage("appearance") private var appearance: AppAppearance = .dark

    var body: some View {
        NavigationStack {
            List {
                Section("Aparência") {
                    Picker("Tema", selection: $appearance) {
                        ForEach(AppAppearance.allCases) { option in
                            Text(option.title).tag(option)
                        }
                    }
                }

                Section {
                    if store.sources.isEmpty {
                        Text("Nenhuma playlist adicionada. O app está usando a playlist de exemplo.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach($store.sources) { $source in
                        Toggle(isOn: $source.enabled) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(source.name)
                                Text(store.status[source.id]
                                     ?? URL(string: source.url)?.host
                                     ?? source.url)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                store.sources.removeAll { $0.id == source.id }
                            } label: {
                                Label("Excluir", systemImage: "trash")
                            }
                            Button {
                                editing = source
                            } label: {
                                Label("Editar", systemImage: "pencil")
                            }
                            .tint(.blue)
                        }
                    }
                } header: {
                    Text("Minhas playlists")
                } footer: {
                    Text("Deslize para a esquerda para editar ou excluir. Use o interruptor para ligar ou desligar uma playlist sem apagá-la.")
                }

                Section {
                    ForEach(PlaylistStore.presets) { preset in
                        let added = store.sources.contains { $0.url == preset.url }
                        Button {
                            store.sources.append(PlaylistSource(name: preset.name, url: preset.url))
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(preset.name)
                                    Text(preset.note)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: added ? "checkmark.circle.fill" : "plus.circle")
                            }
                        }
                        .foregroundStyle(.primary)
                        .disabled(added)
                        .accessibilityValue(added ? "Adicionada" : "")
                        .accessibilityHint(added ? "" : "Adiciona esta playlist")
                    }
                } header: {
                    Text("Sugestões")
                } footer: {
                    Text("Listas públicas do projeto iptv-org. Nenhuma garante que todos os canais funcionem: depois de adicionar, use \"Verificar canais agora\" no menu da tela principal.")
                }
            }
            .navigationTitle("Playlists")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        editing = PlaylistSource(name: "", url: "")
                    } label: {
                        Label("Adicionar playlist", systemImage: "plus")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Concluir") { dismiss() }
                }
            }
            .sheet(item: $editing) { source in
                PlaylistEditor(
                    draft: source,
                    isNew: !store.sources.contains { $0.id == source.id }
                ) { saved in
                    var item = saved
                    if item.name.trimmingCharacters(in: .whitespaces).isEmpty {
                        item.name = URL(string: item.url)?.host ?? "Playlist"
                    }
                    if let index = store.sources.firstIndex(where: { $0.id == item.id }) {
                        store.sources[index] = item
                    } else {
                        store.sources.append(item)
                    }
                }
            }
        }
    }
}
