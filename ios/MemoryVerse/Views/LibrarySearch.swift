import Foundation

/// Finds a place from what someone typed: "Ps 23", "1 John 3:16", "john", or words from a verse.
enum LibrarySearch {
    struct Place: Hashable { let pack: String; let book: String; let chapter: Int?; let verse: Int? }

    static func norm(_ s: String) -> String { s.lowercased().filter { $0.isLetter || $0.isNumber } }

    static func place(for query: String, in packs: [Pack]) -> Place? {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return nil }
        var name = q, chapter: Int?, verse: Int?
        if let re = try? NSRegularExpression(pattern: #"^(.+?)\s*(\d+)(?:\s*[:.]\s*(\d+))?(?:\s*[-–]\s*\d+)?$"#),
           let m = re.firstMatch(in: q, range: NSRange(q.startIndex..., in: q)), m.numberOfRanges >= 3,
           let r1 = Range(m.range(at: 1), in: q), let r2 = Range(m.range(at: 2), in: q) {
            name = String(q[r1]); chapter = Int(q[r2])
            if m.range(at: 3).location != NSNotFound, let r3 = Range(m.range(at: 3), in: q) { verse = Int(q[r3]) }
        }
        let n = norm(name)
        guard n.count >= 2 else { return nil }
        for pack in packs {
            let hit = pack.books.first { norm($0.name) == n || $0.code.lowercased() == n }
                ?? pack.books.first { norm($0.name).hasPrefix(n) }
            if let book = hit {
                let ok = chapter.map { book.chapters.contains($0) } ?? false
                return Place(pack: pack.id, book: book.code, chapter: ok ? chapter : nil, verse: ok ? verse : nil)
            }
        }
        return nil
    }

    struct Hit: Identifiable, Hashable { let pack: String; let book: String; let bookName: String; let chapter: Int; let number: Int; let text: String
        var id: String { "\(pack)|\(book)|\(chapter)|\(number)" } }

    /// Verses holding every word typed, in reading order. Capped so a one-letter search stays quick.
    static func text(_ query: String, in packs: [Pack], limit: Int = 60) -> [Hit] {
        let words = query.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }).map(String.init)
        guard !words.isEmpty, words.joined().count >= 3 else { return [] }
        var hits: [Hit] = []
        for pack in packs {
            for book in pack.books {
                for v in book.verses {
                    let t = v.text.lowercased()
                    if words.allSatisfy({ t.contains($0) }) {
                        hits.append(Hit(pack: pack.id, book: book.code, bookName: book.name, chapter: v.chapter, number: v.number, text: v.text))
                        if hits.count >= limit { return hits }
                    }
                }
            }
        }
        return hits
    }
}
