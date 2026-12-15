import SwiftUI
import Combine
import AVFoundation
import PhotosUI
import UniformTypeIdentifiers

// Pasta onde os vídeos ficam guardados
enum LocalStorage {
    static let folder: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        var dir = base.appendingPathComponent("LocalVideos", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        // Não incluir os vídeos no backup do iCloud
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? dir.setResourceValues(values)
        return dir
    }()
}

struct LocalVideo: Identifiable, Codable, Hashable {
    var id = UUID()
    var title: String
    var fileName: String
    var duration: Double
    var addedAt = Date()

    // Guardamos só o nome do arquivo, porque o caminho completo muda quando o app é atualizado
    var url: URL { LocalStorage.folder.appendingPathComponent(fileName) }
}

// Permite receber vídeos do seletor de Fotos
struct PickedMovie: Transferable {
    let url: URL

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let ext = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
            let copy = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString)
                .appendingPathExtension(ext)
            try FileManager.default.copyItem(at: received.file, to: copy)
            return PickedMovie(url: copy)
        }
    }
}

@MainActor
final class LocalLibrary: ObservableObject {
    @Published private(set) var videos: [LocalVideo] = []
    @Published private(set) var isImporting = false
    @Published var importMessage: String?

    init() {
        if let data = UserDefaults.standard.data(forKey: "localVideos"),
           let saved = try? JSONDecoder().decode([LocalVideo].self, from: data) {
            // Ignora entradas cujo arquivo não existe mais
            videos = saved.filter { FileManager.default.fileExists(atPath: $0.url.path) }
        }
    }

    func delete(_ video: LocalVideo) {
        try? FileManager.default.removeItem(at: video.url)
        videos.removeAll { $0.id == video.id }
        save()
    }

    // Vindo do app Arquivos
    func importFiles(_ urls: [URL]) {
        guard !isImporting else {
            importMessage = "Aguarde a importação atual terminar."
            return
        }
        isImporting = true
        importMessage = nil

        Task {
            var added = 0
            var failed = 0
            for url in urls {
                let scoped = url.startAccessingSecurityScopedResource()
                let ok = await add(from: url,
                                   title: url.deletingPathExtension().lastPathComponent,
                                   move: false)
                if scoped { url.stopAccessingSecurityScopedResource() }
                if ok { added += 1 } else { failed += 1 }
            }
            finish(added: added, failed: failed)
        }
    }

    // Vindo do app Fotos
    func importPhotos(_ items: [PhotosPickerItem]) {
        guard !isImporting else {
            importMessage = "Aguarde a importação atual terminar."
            return
        }
        isImporting = true
        importMessage = nil

        Task {
            var added = 0
            var failed = 0
            for item in items {
                if let movie = try? await item.loadTransferable(type: PickedMovie.self) {
                    let title = "Vídeo de " + Date().formatted(date: .abbreviated, time: .shortened)
                    if await add(from: movie.url, title: title, move: true) {
                        added += 1
                    } else {
                        failed += 1
                    }
                } else {
                    failed += 1
                }
            }
            finish(added: added, failed: failed)
        }
    }

    private func add(from source: URL, title: String, move: Bool) async -> Bool {
        let id = UUID()
        let ext = source.pathExtension.isEmpty ? "mov" : source.pathExtension.lowercased()
        let fileName = "\(id.uuidString).\(ext)"
        let dest = LocalStorage.folder.appendingPathComponent(fileName)

        // Copiar ou mover pode demorar com vídeos grandes, por isso roda fora da tela
        do {
            try await Task.detached {
                if move {
                    try FileManager.default.moveItem(at: source, to: dest)
                } else {
                    try FileManager.default.copyItem(at: source, to: dest)
                }
            }.value
        } catch {
            return false
        }

        // Confere se o iPhone consegue tocar esse arquivo
        let asset = AVURLAsset(url: dest)
        let playable = (try? await asset.load(.isPlayable)) ?? false
        guard playable else {
            try? FileManager.default.removeItem(at: dest)
            return false
        }

        let seconds = (try? await asset.load(.duration).seconds) ?? 0
        videos.insert(
            LocalVideo(id: id, title: title, fileName: fileName,
                       duration: seconds.isFinite ? seconds : 0),
            at: 0
        )
        save()
        return true
    }

    private func finish(added: Int, failed: Int) {
        isImporting = false
        var parts: [String] = []
        if added > 0 {
            parts.append(added == 1 ? "1 vídeo importado" : "\(added) vídeos importados")
        }
        if failed > 0 {
            parts.append(failed == 1 ? "1 não suportado" : "\(failed) não suportados")
        }
        var text = parts.joined(separator: ", ") + "."
        if failed > 0 {
            text += " O iPhone toca MP4, MOV e M4V. Formatos como MKV e AVI não são suportados."
        }
        importMessage = text
    }

    private func save() {
        if let data = try? JSONEncoder().encode(videos) {
            UserDefaults.standard.set(data, forKey: "localVideos")
        }
    }
}
