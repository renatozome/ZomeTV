import Foundation

enum M3UParser {
    static func parse(_ text: String) -> [Channel] {
        var channels: [Channel] = []
        var name = ""
        var logo: URL? = nil
        var group = "Sem grupo"
        var tvgID: String? = nil

        for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)

            if line.hasPrefix("#EXTINF") {
                name = line.components(separatedBy: ",").last?
                    .trimmingCharacters(in: .whitespaces) ?? "Canal"
                logo = attribute("tvg-logo", in: line).flatMap { URL(string: $0) }
                group = attribute("group-title", in: line) ?? "Sem grupo"
                tvgID = attribute("tvg-id", in: line)
            } else if !line.isEmpty, !line.hasPrefix("#"), let url = URL(string: line) {
                channels.append(Channel(name: name.isEmpty ? "Canal" : name,
                                        url: url, logo: logo, group: group, tvgID: tvgID))
                name = ""; logo = nil; group = "Sem grupo"; tvgID = nil
            }
        }
        return channels
    }

    // Procura o link do EPG na primeira linha (#EXTM3U url-tvg="...")
    static func epgURL(in text: String) -> URL? {
        guard let header = text.components(separatedBy: .newlines)
            .first(where: { $0.hasPrefix("#EXTM3U") }) else { return nil }
        let value = attribute("url-tvg", in: header) ?? attribute("x-tvg-url", in: header)
        // Se houver vários links separados por vírgula, usa o primeiro
        let first = value?.components(separatedBy: ",").first?
            .trimmingCharacters(in: .whitespaces)
        return first.flatMap { URL(string: $0) }
    }

    private static func attribute(_ key: String, in line: String) -> String? {
        guard let range = line.range(of: "\(key)=\"") else { return nil }
        let rest = line[range.upperBound...]
        guard let end = rest.firstIndex(of: "\"") else { return nil }
        let value = String(rest[..<end])
        return value.isEmpty ? nil : value
    }
}
