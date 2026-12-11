import Foundation

struct Channel: Identifiable, Hashable {
    let name: String
    let url: URL
    let logo: URL?
    let group: String
    let tvgID: String?   // código usado para ligar o canal à programação (EPG)

    var id: String { "\(name)|\(url.absoluteString)" }
}
