import Foundation

struct PackVerse: Decodable, Hashable {
    let chapter: Int
    let number: Int
    let text: String
    init(from decoder: Decoder) throws {
        var row = try decoder.unkeyedContainer()
        chapter = try row.decode(Int.self)
        number = try row.decode(Int.self)
        text = try row.decode(String.self)
    }
}

struct PackBook: Decodable, Identifiable, Hashable {
    let code: String
    let name: String
    let verses: [PackVerse]
    var id: String { code }
    var chapters: [Int] { Array(Set(verses.map(\.chapter))).sorted() }
    func verses(in chapter: Int) -> [PackVerse] { verses.filter { $0.chapter == chapter } }
}

struct Pack: Decodable, Identifiable, Hashable {
    let id: String
    let title: String
    let abbreviation: String
    let books: [PackBook]

    func card(book: PackBook, verse: PackVerse, start: Int) -> Card {
        Card(id: "\(id)|\(book.code)|\(verse.chapter)|\(verse.number)", ref: "\(book.name) \(verse.chapter):\(verse.number)",
             bookName: book.name, chapter: verse.chapter, number: verse.number, edition: abbreviation, text: verse.text, start: start)
    }
}

/// Scripture packs bundled with the app, decoded on demand and cached.
@MainActor
final class PackLibrary: ObservableObject {
    /// Only the public-domain KJV ships with the app. Everything else is imported.
    static let ids = ["bible-kjv-1769-en"]
    @Published private(set) var packs: [String: Pack] = [:]
    @Published private(set) var loading = false

    func load(_ id: String) async -> Pack? {
        if let pack = packs[id] { return pack }
        guard let url = Bundle.main.url(forResource: id, withExtension: "json") else { return nil }
        loading = true
        defer { loading = false }
        let pack = await Task.detached(priority: .userInitiated) { () -> Pack? in
            guard let data = try? Data(contentsOf: url) else { return nil }
            return try? JSONDecoder().decode(Pack.self, from: data)
        }.value
        if let pack { packs[id] = pack }
        return pack
    }

    func loadAll() async { for id in Self.ids { _ = await load(id) } }
}
