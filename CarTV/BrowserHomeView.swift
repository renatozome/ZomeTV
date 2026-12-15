import SwiftUI

struct SiteTile: View {
    let site: Site

    var body: some View {
        VStack(spacing: 8) {
            ZStack {
                // Fundo branco para os ícones coloridos aparecerem bem nos dois temas
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.white)

                AsyncImage(url: URL(string: "https://www.google.com/s2/favicons?domain=\(site.host)&sz=128")) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().scaledToFit().padding(14)
                    default:
                        Text(String(site.title.prefix(1)).uppercased())
                            .font(.title.bold())
                            .foregroundStyle(Color.accentColor)
                    }
                }
            }
            .frame(width: 64, height: 64)
            .shadow(color: .black.opacity(0.18), radius: 6, y: 3)

            Text(site.title)
                .font(.caption)
                .lineLimit(1)
        }
        .frame(width: 80)
        // Lê só o nome do site, sem a letra de reserva do ícone
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(site.title))
    }
}

struct BrowserHomeView: View {
    let sites: SiteStore
    let onOpen: (String) -> Void

    @State private var showAdd = false
    @State private var newTitle = ""
    @State private var newURL = ""

    private let columns = [GridItem(.adaptive(minimum: 80), spacing: 16)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Atalhos")
                    .font(.title2.bold())
                    .padding(.horizontal)

                LazyVGrid(columns: columns, spacing: 22) {
                    ForEach(sites.sites) { site in
                        Button { onOpen(site.url) } label: {
                            SiteTile(site: site)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button("Remover", role: .destructive) {
                                sites.remove(site)
                            }
                        }
                    }

                    Button { showAdd = true } label: {
                        VStack(spacing: 8) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .fill(Color.accentColor.opacity(0.08))
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(Color.accentColor.opacity(0.6),
                                                  style: StrokeStyle(lineWidth: 1.5, dash: [5]))
                                Image(systemName: "plus")
                                    .font(.title2.weight(.semibold))
                                    .foregroundStyle(Color.accentColor)
                            }
                            .frame(width: 64, height: 64)

                            Text("Adicionar")
                                .font(.caption)
                        }
                        .frame(width: 80)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal)

                Text("Toque e segure um atalho para removê-lo.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal)
            }
            .padding(.top, 24)
        }
        .alert("Novo atalho", isPresented: $showAdd) {
            TextField("Nome", text: $newTitle)
            TextField("Endereço (ex.: site.com)", text: $newURL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .keyboardType(.URL)
            Button("Adicionar") {
                sites.add(title: newTitle, url: newURL)
                newTitle = ""
                newURL = ""
            }
            Button("Cancelar", role: .cancel) {
                newTitle = ""
                newURL = ""
            }
        }
    }
}
