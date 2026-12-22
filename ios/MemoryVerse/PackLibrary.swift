import Foundation

struct PackVerse: Codable, Hashable {
    let chapter: Int
    let number: Int
    let text: String
    init(from decoder: Decoder) throws {
        var row = try decoder.unkeyedContainer()
        chapter = try row.decode(Int.self)
        number = try row.decode(Int.self)
        text = try row.decode(String.self)
    }
    func encode(to encoder: Encoder) throws {
        var row = encoder.unkeyedContainer()
        try row.encode(chapter); try row.encode(number); try row.encode(text)
    }
}
extension PackVerse { init(chapter: Int, number: Int, text: String) { self.chapter = chapter; self.number = number; self.text = text } }

struct PackBook: Codable, Identifiable, Hashable {
    let code: String
    let name: String
    let verses: [PackVerse]
    var id: String { code }
    var chapters: [Int] { Array(Set(verses.map(\.chapter))).sorted() }
    func verses(in chapter: Int) -> [PackVerse] { verses.filter { $0.chapter == chapter } }
}

struct Pack: Codable, Identifiable, Hashable {
    let id: String
    var title: String
    let abbreviation: String
    let books: [PackBook]
    var copyright: String?
    var imported: Bool { !PackLibrary.ids.contains(id) }
    var verseCount: Int { books.reduce(0) { $0 + $1.verses.count } }

    func card(book: PackBook, verse: PackVerse, start: Int) -> Card {
        Card(id: "\(id)|\(book.code)|\(verse.chapter)|\(verse.number)", ref: "\(book.name) \(verse.chapter):\(verse.number)",
             bookName: book.name, chapter: verse.chapter, number: verse.number, edition: abbreviation, text: verse.text, start: start)
    }
}

/// The scripture the app can read: the King James Version that ships with it, plus packs a person imports
/// (kept in Application Support/Packs, on this phone only).
@MainActor
final class PackLibrary: ObservableObject {
    /// Only the public-domain KJV ships with the app. Everything else is imported.
    static let ids = ["bible-kjv-1769-en"]
    @Published private(set) var packs: [String: Pack] = [:]
    @Published private(set) var order: [String] = PackLibrary.ids
    @Published private(set) var loading = false
    /// True once the bundled and imported packs have all been read.
    @Published private(set) var ready = false
    /// How many packs there will be once loading is done, known at once from the files on disk.
    @Published private(set) var expected = PackLibrary.ids.count + Set(PackLibrary.installedFiles().map(PackLibrary.idStem)).count

    nonisolated static var folder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Packs", isDirectory: true)
        try? FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        return base
    }

    private static let usfm = ["GEN","EXO","LEV","NUM","DEU","JOS","JDG","RUT","1SA","2SA","1KI","2KI","1CH","2CH","EZR","NEH","EST","JOB","PSA","PRO","ECC","SNG","ISA","JER","LAM","EZK","DAN","HOS","JOL","AMO","OBA","JON","MIC","NAM","HAB","ZEP","HAG","ZEC","MAL",
        "MAT","MRK","LUK","JHN","ACT","ROM","1CO","2CO","GAL","EPH","PHP","COL","1TH","2TH","1TI","2TI","TIT","PHM","HEB","JAS","1PE","2PE","1JN","2JN","3JN","JUD","REV"]

    nonisolated static func safe(_ id: String) -> String { String(id.map { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "." ? $0 : "_" }) }
    /// Files are named <id>~<first book>.scripturepack, so the Old and New Testaments of one pack sit side by side.
    nonisolated static func idStem(_ file: URL) -> String { file.deletingPathExtension().lastPathComponent.components(separatedBy: "~")[0] }

    /// Joins packs that share an id (the Old Testament file and the New Testament file are one pack).
    nonisolated static func merge(_ a: Pack, _ b: Pack) -> Pack {
        var books = a.books
        for book in b.books { if let i = books.firstIndex(where: { $0.code == book.code }) { books[i] = book } else { books.append(book) } }
        if books.allSatisfy({ usfm.contains($0.code) }) { books.sort { usfm.firstIndex(of: $0.code)! < usfm.firstIndex(of: $1.code)! } }
        return Pack(id: a.id, title: a.title, abbreviation: a.abbreviation, books: books, copyright: a.copyright ?? b.copyright)
    }

    /// An imported pack with the same title as one that ships (the 2013 KJV) says which edition it is.
    private func titled(_ pack: Pack) -> Pack {
        guard pack.imported, let bundled = Self.ids.compactMap({ packs[$0] }).first(where: { $0.title == pack.title }), !pack.title.contains("(") else { return pack }
        var p = pack; p.title = "\(pack.title) (\(pack.abbreviation))"; _ = bundled; return p
    }

    nonisolated static func installedFiles() -> [URL] {
        ((try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []).filter { $0.pathExtension == "scripturepack" }
    }

    /// A quick-to-read copy of a pack, made the first time it is opened.
    nonisolated private static func cacheURL(for file: URL) -> URL {
        let dir = folder.appendingPathComponent("cache", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent(file.deletingPathExtension().lastPathComponent + ".json")
    }

    nonisolated private static func read(_ file: URL, cache: URL) -> Pack? {
        let fm = FileManager.default
        if let a = try? fm.attributesOfItem(atPath: cache.path)[.modificationDate] as? Date,
           let b = try? fm.attributesOfItem(atPath: file.path)[.modificationDate] as? Date, a >= b,
           let data = try? Data(contentsOf: cache), let pack = try? JSONDecoder().decode(Pack.self, from: data) { return pack }
        guard let pack = try? PackFile.parse(Data(contentsOf: file)) else { return nil }
        if let data = try? JSONEncoder().encode(pack) { try? data.write(to: cache, options: .atomic) }
        return pack
    }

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

    func loadAll() async {
        let files = Self.installedFiles()
        expected = Self.ids.count + Set(files.map(Self.idStem)).count
        async let bundled: Void = { for id in Self.ids { _ = await self.load(id) } }()
        var loaded: [String: Pack] = [:]
        await withTaskGroup(of: Pack?.self) { group in
            for url in files {
                let cache = Self.cacheURL(for: url)
                group.addTask(priority: .userInitiated) { Self.read(url, cache: cache) }
            }
            for await pack in group {
                guard let pack else { continue }
                loaded[pack.id] = loaded[pack.id].map { Self.merge($0, pack) } ?? pack
                packs[pack.id] = titled(loaded[pack.id]!)
                reorder()
            }
        }
        await bundled
        for (id, pack) in loaded { packs[id] = titled(pack) }
        reorder()
        expected = packs.count
        ready = true
    }

    /// Reads a .scripturepack or a Latter-day Saint .epub and keeps what it holds. Returns the packs added.
    @discardableResult
    func importFile(_ url: URL) async throws -> [Pack] {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let data = try Data(contentsOf: url)
        let ext = url.pathExtension.lowercased()
        var made: [Data] = []
        switch ext {
        case "scripturepack": made = [data]
        #if os(iOS)
        case "epub": made = try await EpubConverter().convert(data).map(\.data)
        #endif
        default: throw PackError.unsupported(ext)
        }
        var added: [Pack] = []
        for bytes in made {
            let pack = try await Task.detached(priority: .userInitiated) { try PackFile.parse(bytes) }.value
            guard !Self.ids.contains(pack.id) else { continue }   // never replace what came with the app
            let file = Self.folder.appendingPathComponent("\(Self.safe(pack.id))~\(pack.books.first?.code ?? "x").scripturepack")
            try bytes.write(to: file, options: .atomic)
            if let cached = try? JSONEncoder().encode(pack) { try? cached.write(to: Self.cacheURL(for: file), options: .atomic) }
            let whole = packs[pack.id].map { Self.merge($0, pack) } ?? pack
            packs[pack.id] = titled(whole)
            added.append(pack)
        }
        reorder(); expected = packs.count
        if added.isEmpty { throw PackError.converter("That one is already in the app.") }
        return added
    }

    func remove(_ id: String) {
        guard !Self.ids.contains(id) else { return }
        for file in Self.installedFiles() where Self.idStem(file) == Self.safe(id) {
            try? FileManager.default.removeItem(at: file)
            try? FileManager.default.removeItem(at: Self.cacheURL(for: file))
        }
        packs[id] = nil
        reorder(); expected = packs.count
    }

    private func reorder() {
        let rank: (String) -> Int = { id in
            if Self.ids.contains(id) { return 0 }
            if id.hasPrefix("bible") { return 1 }
            if id.hasPrefix("lds-bom") { return 2 }
            if id.hasPrefix("lds-dc") { return 3 }
            if id.hasPrefix("lds-pogp") { return 4 }
            return 5
        }
        order = packs.keys.sorted { (rank($0), $0) < (rank($1), $1) }
    }
}
