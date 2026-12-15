import Foundation
import Combine

nonisolated struct Programme: Identifiable, Hashable, Sendable {
    let channel: String
    let start: Date
    let stop: Date
    let title: String

    var id: String { "\(channel)|\(start.timeIntervalSince1970)" }

    func progress(at date: Date) -> Double {
        let total = stop.timeIntervalSince(start)
        guard total > 0 else { return 0 }
        return min(max(date.timeIntervalSince(start) / total, 0), 1)
    }

    var startText: String { start.formatted(date: .omitted, time: .shortened) }
    var timeRange: String {
        "\(start.formatted(date: .omitted, time: .shortened)) – \(stop.formatted(date: .omitted, time: .shortened))"
    }
}

// Lê o arquivo XMLTV e guarda só o que interessa (canais da sua playlist, janela de tempo próxima)
nonisolated final class XMLTVParser: NSObject, XMLParserDelegate {
    private let wanted: Set<String>
    private let windowStart: Date
    private let windowEnd: Date
    private(set) var result: [String: [Programme]] = [:]

    private var inProgramme = false
    private var element = ""
    private var currentChannel = ""
    private var currentStart: Date?
    private var currentStop: Date?
    private var currentTitle = ""

    init(wanted: Set<String>, windowStart: Date, windowEnd: Date) {
        self.wanted = wanted
        self.windowStart = windowStart
        self.windowEnd = windowEnd
    }

    private static let withZone: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyyMMddHHmmss Z"
        return f
    }()

    private static let withoutZone: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyyMMddHHmmss"
        return f
    }()

    private static func parseDate(_ text: String?) -> Date? {
        guard let text else { return nil }
        return withZone.date(from: text) ?? withoutZone.date(from: text)
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String,
                namespaceURI: String?, qualifiedName qName: String?,
                attributes attributeDict: [String: String] = [:]) {
        element = elementName
        if elementName == "programme" {
            inProgramme = true
            currentChannel = attributeDict["channel"] ?? ""
            currentStart = Self.parseDate(attributeDict["start"])
            currentStop = Self.parseDate(attributeDict["stop"])
            currentTitle = ""
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if inProgramme && element == "title" {
            currentTitle += string
        }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String,
                namespaceURI: String?, qualifiedName qName: String?) {
        if elementName == "programme" {
            inProgramme = false
            if wanted.contains(currentChannel),
               let start = currentStart, let stop = currentStop,
               stop > windowStart, start < windowEnd {
                let title = currentTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                result[currentChannel, default: []].append(
                    Programme(channel: currentChannel, start: start, stop: stop, title: title)
                )
            }
        }
        element = ""
    }
}

@MainActor
final class EPGStore: ObservableObject {
    @Published private(set) var programmes: [String: [Programme]] = [:]
    @Published var isLoading = false

    func clear() { programmes = [:] }

    func current(for channel: Channel, at date: Date = Date()) -> Programme? {
        guard let id = channel.tvgID else { return nil }
        return programmes[id]?.first { $0.start <= date && date < $0.stop }
    }

    func next(for channel: Channel, at date: Date = Date()) -> Programme? {
        guard let id = channel.tvgID else { return nil }
        return programmes[id]?.first { $0.start > date }
    }

    // Baixa o EPG e lê o arquivo em segundo plano, sem travar a tela
    func load(from url: URL, wanted: Set<String>) async {
        guard !wanted.isEmpty else { return }
        isLoading = true
        defer { isLoading = false }

        guard let (data, _) = try? await URLSession.shared.data(from: url) else { return }

        let parsed = await Task.detached(priority: .utility) { () -> [String: [Programme]] in
            guard let xml = EPGStore.gunzipIfNeeded(data) else { return [:] }
            return EPGStore.parse(xml, wanted: wanted)
        }.value

        merge(parsed)
    }

    // Programação de mentira, só para testar com a playlist de exemplo
    func loadSample(ids: Set<String>) {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "en_US_POSIX")
        fmt.dateFormat = "yyyyMMddHHmmss Z"

        let hour: TimeInterval = 3600
        let start = Date(timeIntervalSince1970: floor(Date().timeIntervalSince1970 / hour) * hour - 2 * hour)
        let titles = ["Jornal da Manhã", "Filme da Tarde", "Documentário", "Série Policial",
                      "Esporte em Foco", "Culinária", "Novela", "Show de Variedades",
                      "Noticiário", "Cinema em Casa"]

        var xml = "<tv>"
        for (channelIndex, id) in ids.sorted().enumerated() {
            for i in 0..<titles.count {
                let s = start.addingTimeInterval(Double(i) * hour)
                let e = s.addingTimeInterval(hour)
                let title = titles[(i + channelIndex * 3) % titles.count]
                xml += "<programme start=\"\(fmt.string(from: s))\" stop=\"\(fmt.string(from: e))\" channel=\"\(id)\"><title>\(title)</title></programme>"
            }
        }
        xml += "</tv>"
        merge(EPGStore.parse(Data(xml.utf8), wanted: ids))
    }

    private func merge(_ parsed: [String: [Programme]]) {
        for (id, list) in parsed {
            let merged = (programmes[id] ?? []) + list
            programmes[id] = Array(Set(merged)).sorted { $0.start < $1.start }
        }
    }

    // Lê o XML e guarda só o que interessa (pode rodar fora da tela principal)
    nonisolated static func parse(_ data: Data, wanted: Set<String>) -> [String: [Programme]] {
        let parser = XMLTVParser(
            wanted: wanted,
            windowStart: Date().addingTimeInterval(-3 * 3600),
            windowEnd: Date().addingTimeInterval(36 * 3600)
        )
        let xml = XMLParser(data: data)
        xml.delegate = parser
        xml.parse()
        return parser.result
    }

    // Muitos EPGs vêm compactados (.xml.gz): descompacta se precisar
    nonisolated static func gunzipIfNeeded(_ data: Data) -> Data? {
        let bytes = [UInt8](data)
        guard bytes.count > 18, bytes[0] == 0x1f, bytes[1] == 0x8b else { return data }

        let flags = bytes[3]
        var offset = 10
        if flags & 0x04 != 0 {
            guard offset + 2 <= bytes.count else { return nil }
            offset += 2 + (Int(bytes[offset]) | (Int(bytes[offset + 1]) << 8))
        }
        if flags & 0x08 != 0 {
            while offset < bytes.count && bytes[offset] != 0 { offset += 1 }
            offset += 1
        }
        if flags & 0x10 != 0 {
            while offset < bytes.count && bytes[offset] != 0 { offset += 1 }
            offset += 1
        }
        if flags & 0x02 != 0 { offset += 2 }

        guard offset < bytes.count - 8 else { return nil }
        let body = Data(bytes[offset..<(bytes.count - 8)])
        return try? (body as NSData).decompressed(using: .zlib) as Data
    }
}
