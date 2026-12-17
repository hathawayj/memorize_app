import Foundation
import Compression

enum PackError: LocalizedError {
    case notAZip, notAPack, empty, unsupported(String), converter(String)
    var errorDescription: String? {
        switch self {
        case .notAZip: "This file couldn't be opened. It may be damaged or only partly downloaded."
        case .notAPack: "This isn't a scripture pack. A pack has a manifest and a folder of books."
        case .empty: "No verses were found in this file."
        case .unsupported(let ext): "MemoryVerse can read .scripturepack and Latter-day Saint .epub files, not .\(ext)."
        case .converter(let m): m
        }
    }
}

/// A minimal zip reader: enough for .scripturepack and .epub (stored or deflated entries).
struct ZipReader {
    struct Entry { let method: UInt16; let compressed: Int; let size: Int; let offset: Int }
    private let data: Data
    private(set) var entries: [String: Entry] = [:]

    init(_ raw: Data) throws {
        data = Data(raw)   // indices start at 0
        guard data.count > 22 else { throw PackError.notAZip }
        var eocd = -1
        var i = data.count - 22
        while i >= max(0, data.count - 22 - 65535) {
            if u32(i) == 0x06054b50 { eocd = i; break }
            i -= 1
        }
        guard eocd >= 0 else { throw PackError.notAZip }
        let count = Int(u16(eocd + 10)), dirOffset = Int(u32(eocd + 16))
        var p = dirOffset
        for _ in 0..<count {
            guard p + 46 <= data.count, u32(p) == 0x02014b50 else { throw PackError.notAZip }
            let method = u16(p + 10), csize = Int(u32(p + 20)), usize = Int(u32(p + 24))
            let nameLen = Int(u16(p + 28)), extraLen = Int(u16(p + 30)), commentLen = Int(u16(p + 32)), local = Int(u32(p + 42))
            guard p + 46 + nameLen <= data.count else { throw PackError.notAZip }
            let name = String(decoding: data[(p + 46)..<(p + 46 + nameLen)], as: UTF8.self)
            entries[name] = Entry(method: method, compressed: csize, size: usize, offset: local)
            p += 46 + nameLen + extraLen + commentLen
        }
    }

    private func u16(_ i: Int) -> UInt16 { UInt16(data[i]) | UInt16(data[i + 1]) << 8 }
    private func u32(_ i: Int) -> UInt32 { UInt32(u16(i)) | UInt32(u16(i + 2)) << 16 }

    func has(_ name: String) -> Bool { entries[name] != nil }

    func read(_ name: String) throws -> Data {
        guard let e = entries[name], e.offset + 30 <= data.count, u32(e.offset) == 0x04034b50 else { throw PackError.notAZip }
        let start = e.offset + 30 + Int(u16(e.offset + 26)) + Int(u16(e.offset + 28))
        guard start + e.compressed <= data.count else { throw PackError.notAZip }
        let raw = data[start..<(start + e.compressed)]
        if e.method == 0 { return Data(raw) }
        guard e.method == 8 else { throw PackError.notAZip }
        if e.size == 0 { return Data() }
        var out = Data(count: e.size)
        let written = out.withUnsafeMutableBytes { dst in
            raw.withUnsafeBytes { src in
                compression_decode_buffer(dst.bindMemory(to: UInt8.self).baseAddress!, e.size,
                                          src.bindMemory(to: UInt8.self).baseAddress!, e.compressed, nil, COMPRESSION_ZLIB)
            }
        }
        guard written == e.size else { throw PackError.notAZip }
        return out
    }
}

/// Reads a .scripturepack (version 2) into the plain text the app memorizes from.
enum PackFile {
    static func parse(_ raw: Data) throws -> Pack {
        let zip = try ZipReader(raw)
        guard zip.has("manifest.json"),
              let manifest = try JSONSerialization.jsonObject(with: zip.read("manifest.json")) as? [String: Any],
              let id = manifest["id"] as? String, let title = manifest["title"] as? String,
              let list = manifest["books"] as? [[String: Any]] else { throw PackError.notAPack }
        var books: [PackBook] = []
        for entry in list {
            guard let code = entry["code"] as? String, let name = entry["name"] as? String, zip.has("books/\(code).jsonl") else { continue }
            var verses: [PackVerse] = []
            let text = String(decoding: try zip.read("books/\(code).jsonl"), as: UTF8.self)
            for line in text.split(separator: "\n") {
                guard let row = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
                      let c = row["c"] as? Int, let v = row["v"] as? Int, v > 0, row["role"] as? String != "title" else { continue }
                var body = row["text"] as? String ?? ""
                if body.isEmpty, let blocks = row["blocks"] as? [[String: Any]] {
                    body = blocks.compactMap { $0["text"] as? String }.joined(separator: " ")
                }
                body = clean(body)
                if !body.isEmpty { verses.append(PackVerse(chapter: c, number: v, text: body)) }
            }
            if !verses.isEmpty { books.append(PackBook(code: code, name: name, verses: verses)) }
        }
        guard !books.isEmpty else { throw PackError.empty }
        return Pack(id: id, title: title, abbreviation: (manifest["abbreviation"] as? String) ?? title,
                    books: books, copyright: manifest["copyright"] as? String)
    }

    /// Drops footnote markers and keeps the words inside {i|…} and {sc|…}. `\{ \} \\` are literal.
    static func clean(_ s: String) -> String {
        var out = ""
        let chars = Array(s)
        var i = 0
        func span(from start: Int) -> (tag: String, body: String, next: Int)? {
            var j = start + 1, depth = 1, tag = "", body = "", inBody = false
            while j < chars.count {
                let ch = chars[j]
                if ch == "\\", j + 1 < chars.count { if inBody { body.append(chars[j + 1]) }; j += 2; continue }
                if ch == "{" { depth += 1; if inBody { body.append(ch) } }
                else if ch == "}" { depth -= 1; if depth == 0 { return inBody ? (tag, body, j + 1) : nil }; if inBody { body.append(ch) } }
                else if ch == "|" && !inBody && depth == 1 { inBody = true }
                else if inBody { body.append(ch) } else { tag.append(ch) }
                j += 1
            }
            return nil
        }
        while i < chars.count {
            let ch = chars[i]
            if ch == "\\", i + 1 < chars.count { out.append(chars[i + 1]); i += 2 }
            else if ch == "{", let sp = span(from: i) {
                if sp.tag != "n" { out += clean(sp.body) }
                i = sp.next
            } else { out.append(ch); i += 1 }
        }
        return out.replacingOccurrences(of: "  ", with: " ").trimmingCharacters(in: .whitespaces)
    }
}
