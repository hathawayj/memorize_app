import Foundation

/// The curated verse sets and chapters in Recommended.json, matched against whatever scripture is loaded.
struct RecItem: Identifiable, Hashable {
    let ref: String          // "Mosiah 3:19" or "Alma 32"
    let theme: String
    let sources: [String]
    let isChapter: Bool
    var id: String { (isChapter ? "c|" : "s|") + ref }
}

struct RecVolume: Identifiable {
    let key: String
    let name: String
    let sets: [RecItem]
    let chapters: [RecItem]
    var id: String { key }
}

/// Where a recommended reference lives in the loaded packs.
struct RecResolved {
    let pack: Pack
    let book: PackBook
    let chapter: Int
    let verses: [PackVerse]
    var cardIDs: [String] { verses.map { "\(pack.id)|\(book.code)|\($0.chapter)|\($0.number)" } }
}

enum Recommended {
    static let volumes: [RecVolume] = {
        guard let url = Bundle.main.url(forResource: "Recommended", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let vols = root["volumes"] as? [String: [String: Any]] else { return [] }
        func items(_ raw: Any?, chapter: Bool) -> [RecItem] {
            (raw as? [[String: Any]] ?? []).compactMap { d in
                guard let ref = d["ref"] as? String else { return nil }
                return RecItem(ref: ref, theme: d["theme"] as? String ?? "", sources: d["sources"] as? [String] ?? [], isChapter: chapter)
            }
        }
        return ["ot", "nt", "bom", "dc", "pogp"].compactMap { key in
            guard let v = vols[key] else { return nil }
            return RecVolume(key: key, name: v["name"] as? String ?? key, sets: items(v["sets"], chapter: false), chapters: items(v["chapters"], chapter: true))
        }
    }()

    static func sourceLabel(_ tag: String) -> String? {
        switch tag {
        case "sm2018", "sm2003": return "Seminary"
        case "conference": return "Conference"
        case "popular": return "Popular"
        default: return nil
        }
    }

    /// Splits "Joseph Smith—History 1:15-20" or "D&C 88" into book name, chapter and verse range.
    static func parse(_ ref: String) -> (book: String, chapter: Int, from: Int?, to: Int?)? {
        guard let space = ref.lastIndex(of: " ") else { return nil }
        var book = String(ref[..<space])
        if book == "D&C" { book = "Doctrine and Covenants" }
        let tail = ref[ref.index(after: space)...].split(separator: ":")
        guard let chapter = Int(tail[0]) else { return nil }
        if tail.count == 1 { return (book, chapter, nil, nil) }
        let r = tail[1].split(separator: "-").compactMap { Int($0) }
        guard let a = r.first else { return nil }
        return (book, chapter, a, r.count > 1 ? r[1] : a)
    }

    /// The first loaded pack that holds every verse asked for (so a missing verse in one edition falls back to another).
    static func resolve(_ item: RecItem, in packs: [Pack]) -> RecResolved? {
        guard let p = parse(item.ref) else { return nil }
        for pack in packs {
            guard let book = pack.books.first(where: { $0.name == p.book }) else { continue }
            var verses = book.verses(in: p.chapter)
            if let a = p.from, let b = p.to {
                let wanted = Set(a...b)
                verses = verses.filter { wanted.contains($0.number) }
                if verses.count != wanted.count { continue }
            }
            if verses.isEmpty { continue }
            return RecResolved(pack: pack, book: book, chapter: p.chapter, verses: verses)
        }
        return nil
    }
}
