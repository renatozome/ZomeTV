import SwiftUI
import PhotosUI
import UniformTypeIdentifiers

struct LocalVideosList: View {
    @ObservedObject var library: LocalLibrary
    let playingID: UUID?
    let onPlay: (LocalVideo) -> Void

    @State private var showFileImporter = false
    @State private var pickedPhotos: [PhotosPickerItem] = []

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                Button { showFileImporter = true } label: {
                    actionLabel("Arquivos", icon: "folder")
                }
                .buttonStyle(.plain)
                .disabled(library.isImporting)

                PhotosPicker(selection: $pickedPhotos, maxSelectionCount: 10, matching: .videos) {
                    actionLabel("Fotos", icon: "photo.on.rectangle")
                }
                .buttonStyle(.plain)
                .disabled(library.isImporting)
            }
            .padding(.horizontal)
            .padding(.bottom, 8)
            .opacity(library.isImporting ? 0.5 : 1)

            if library.isImporting {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("Importando…")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.bottom, 6)
            }

            if let message = library.importMessage {
                HStack(alignment: .top, spacing: 8) {
                    Text(message)
                        .font(.caption)
                    Spacer()
                    Button { library.importMessage = nil } label: {
                        Image(systemName: "xmark.circle.fill")
                    }
                    .foregroundStyle(.secondary)
                }
                .padding(10)
                .background(Color(.secondarySystemBackground),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                .padding(.horizontal)
                .padding(.bottom, 6)
            }

            if library.videos.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "film.stack")
                        .font(.system(size: 44))
                        .foregroundStyle(Color.accentColor)
                    Text("Nenhum vídeo ainda")
                        .font(.headline)
                    Text("Toque em Arquivos ou Fotos para trazer vídeos do seu iPhone.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(32)
                .frame(maxHeight: .infinity)
            } else {
                List {
                    ForEach(library.videos) { video in
                        Button { onPlay(video) } label: {
                            row(video)
                        }
                        .buttonStyle(.plain)
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 4, leading: 16, bottom: 4, trailing: 16))
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                library.delete(video)
                            } label: {
                                Label("Excluir", systemImage: "trash")
                            }
                        }
                    }
                }
                .listStyle(.plain)
            }
        }
        .fileImporter(isPresented: $showFileImporter,
                      allowedContentTypes: [.movie],
                      allowsMultipleSelection: true) { result in
            if case .success(let urls) = result {
                library.importFiles(urls)
            }
        }
        .onChange(of: pickedPhotos) { _, items in
            guard !items.isEmpty else { return }
            library.importPhotos(items)
            pickedPhotos = []
        }
    }

    private func actionLabel(_ title: String, icon: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
            Text(title).font(.subheadline.weight(.semibold))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .foregroundStyle(Color.accentColor)
        .background(Color.accentColor.opacity(0.15),
                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func row(_ video: LocalVideo) -> some View {
        let isPlaying = video.id == playingID
        return HStack(spacing: 12) {
            Image(systemName: "film.fill")
                .font(.title3)
                .foregroundStyle(Color.accentColor)
                .frame(width: 52, height: 52)
                .background(Color.accentColor.opacity(0.15),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(video.title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                Text(video.duration > 0 ? format(video.duration) : "—")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 4)

            if isPlaying {
                Image(systemName: "waveform")
                    .foregroundStyle(Color.accentColor)
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color(.secondarySystemBackground))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.accentColor, lineWidth: isPlaying ? 1.5 : 0)
        )
        .contentShape(Rectangle())
    }

    private func format(_ seconds: Double) -> String {
        let total = Int(seconds)
        let h = total / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        return h > 0
            ? String(format: "%d:%02d:%02d", h, m, s)
            : String(format: "%d:%02d", m, s)
    }
}
