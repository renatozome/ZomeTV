import Foundation
import Combine

@MainActor
final class ChannelChecker: ObservableObject {
    @Published private(set) var offlineIDs: Set<String>
    @Published private(set) var isChecking = false
    @Published private(set) var progress = 0.0
    @Published private(set) var checkedCount = 0
    @Published private(set) var totalCount = 0

    private var task: Task<Void, Never>?

    init() {
        offlineIDs = Set(UserDefaults.standard.stringArray(forKey: "offlineIDs") ?? [])
    }

    func isOffline(_ channel: Channel) -> Bool {
        offlineIDs.contains(channel.id)
    }
    func setOffline(id: String, _ offline: Bool) {
        guard offlineIDs.contains(id) != offline else { return }
        if offline {
            offlineIDs.insert(id)
        } else {
            offlineIDs.remove(id)
        }
        UserDefaults.standard.set(Array(offlineIDs), forKey: "offlineIDs")
    }

    func cancel() {
        task?.cancel()
        isChecking = false
    }

    func check(_ channels: [Channel]) {
        task?.cancel()
        guard !channels.isEmpty else { return }

        isChecking = true
        progress = 0
        checkedCount = 0
        totalCount = channels.count

        task = Task {
            let items = channels.map { ($0.id, $0.url) }
            let maxParallel = 12   // quantos canais testar ao mesmo tempo

            await withTaskGroup(of: (String, Bool).self) { group in
                var next = 0
                while next < min(maxParallel, items.count) {
                    let (id, url) = items[next]
                    group.addTask { (id, await Self.isOnline(url)) }
                    next += 1
                }

                for await (id, ok) in group {
                    if Task.isCancelled { group.cancelAll(); break }

                    if ok { offlineIDs.remove(id) } else { offlineIDs.insert(id) }
                    checkedCount += 1
                    progress = Double(checkedCount) / Double(totalCount)

                    if next < items.count {
                        let (nextID, nextURL) = items[next]
                        group.addTask { (nextID, await Self.isOnline(nextURL)) }
                        next += 1
                    }
                }
            }

            if !Task.isCancelled {
                save()
                isChecking = false
            }
        }
    }

    private func save() {
        UserDefaults.standard.set(Array(offlineIDs), forKey: "offlineIDs")
    }

    // Testa se o endereço responde e, no caso de .m3u8, se parece uma lista de vídeo válida
    nonisolated static func isOnline(_ url: URL) async -> Bool {
        var request = URLRequest(url: url)
        request.timeoutInterval = 8
        do {
            let (bytes, response) = try await URLSession.shared.bytes(for: request)
            guard let http = response as? HTTPURLResponse,
                  (200..<300).contains(http.statusCode) else { return false }

            // Lê só os primeiros bytes (alguns streams nunca terminam)
            var head: [UInt8] = []
            for try await byte in bytes {
                head.append(byte)
                if head.count >= 512 { break }
            }
            if head.isEmpty { return false }

            let path = url.path.lowercased()
            if path.hasSuffix(".m3u8") || path.hasSuffix(".m3u") {
                return String(decoding: head, as: UTF8.self).contains("#EXTM3U")
            }
            return true
        } catch {
            return false
        }
    }
}
