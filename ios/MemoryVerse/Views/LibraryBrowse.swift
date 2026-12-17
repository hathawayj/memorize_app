import SwiftUI

/// Books of one pack, in sections when it is the Bible.
struct BookGrid: View {
    @EnvironmentObject var model: AppModel
    let pack: Pack
    let pick: (PackBook) -> Void

    private var sections: [(String, [PackBook])] {
        if pack.books.count == 66 { return [("Old Testament", Array(pack.books.prefix(39))), ("New Testament", Array(pack.books.suffix(27)))] }
        return [(pack.title, pack.books)]
    }
    private func filed(_ book: PackBook) -> Int { model.cards.filter { $0.id.hasPrefix("\(pack.id)|\(book.code)|") }.count }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            ForEach(sections, id: \.0) { title, books in
                VStack(alignment: .leading, spacing: 10) {
                    Text(title).font(.caption.weight(.semibold)).foregroundStyle(Theme.ink2)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 104), spacing: 10)], spacing: 10) {
                        ForEach(books) { book in
                            let n = filed(book)
                            Button { pick(book) } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(book.name).font(.system(.callout, design: .serif)).foregroundStyle(Theme.ink)
                                        .lineLimit(2).minimumScaleFactor(0.8).multilineTextAlignment(.leading)
                                    HStack(spacing: 4) {
                                        Text("\(book.chapters.count) ch").font(.caption2).foregroundStyle(Theme.ink2)
                                        if n > 0 { Circle().fill(Theme.band).frame(width: 6, height: 6); Text("\(n)").font(.caption2.weight(.semibold)).foregroundStyle(Theme.band) }
                                    }
                                }
                                .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading).padding(10)
                                .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.line))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(book.name), \(book.chapters.count) chapters\(n > 0 ? ", \(n) in your box" : "")")
                        }
                    }
                }
            }
        }
    }
}

/// Chapters of one book. A dot marks chapters with a verse in your box.
struct ChapterGrid: View {
    @EnvironmentObject var model: AppModel
    let pack: Pack
    let book: PackBook
    let pick: (Int) -> Void

    var body: some View {
        let inBox = Set(model.cards.compactMap { c -> Int? in c.id.hasPrefix("\(pack.id)|\(book.code)|") ? c.chapter : nil })
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 60), spacing: 10)], spacing: 10) {
                ForEach(book.chapters, id: \.self) { c in
                    Button { pick(c) } label: {
                        Text("\(c)").font(.system(.title3, design: .serif).weight(.medium)).foregroundStyle(Theme.ink)
                            .frame(maxWidth: .infinity, minHeight: 56)
                            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Theme.line))
                            .overlay(alignment: .topTrailing) { if inBox.contains(c) { Circle().fill(Theme.band).frame(width: 8, height: 8).padding(7) } }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Chapter \(c)\(inBox.contains(c) ? ", has verses in your box" : "")")
                }
            }
            .padding(18)
        }
        .background(Theme.bg)
        .navigationTitle(book.name).navigationBarTitleDisplayMode(.inline)
    }
}

/// One chapter. Tap a verse, tap another to pick a range, then add them to the box in one go.
struct VerseList: View {
    @EnvironmentObject var model: AppModel
    let pack: Pack
    let book: PackBook
    @State var chapter: Int
    var highlight: Int?
    @State private var sel: ClosedRange<Int>?
    @State private var note = ""
    @StateObject private var speaker = Speaker()
    @AppStorage(LibPrefs.sizeKey) private var size = LibPrefs.defaultSize
    @AppStorage(LibPrefs.fontKey) private var fontName = LibFont.goudy.rawValue
    @ScaledMetric(relativeTo: .body) private var scale = 1.0
    @State private var styling = false
    private var face: LibFont { LibFont(rawValue: fontName) ?? .goudy }

    init(pack: Pack, book: PackBook, chapter: Int, highlight: Int?) {
        self.pack = pack; self.book = book; self._chapter = State(initialValue: chapter); self.highlight = highlight
        self._sel = State(initialValue: highlight.map { $0...$0 })
    }

    private var verses: [PackVerse] { book.verses(in: chapter) }
    private func id(_ v: PackVerse) -> String { pack.card(book: book, verse: v, start: 0).id }
    private var filed: Set<String> { Set(model.cards.map(\.id)) }
    private var chapters: [Int] { book.chapters }
    private var picked: [PackVerse] { sel.map { r in verses.filter { r.contains($0.number) } } ?? [] }
    private var pending: [PackVerse] { (sel == nil ? verses : picked).filter { !filed.contains(id($0)) } }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(verses, id: \.self) { v in row(v).id(v.number) }
                }
                .padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 24)
            }
            .onAppear { if let h = highlight { DispatchQueue.main.async { withAnimation { proxy.scrollTo(h, anchor: .center) } } } }
        }
        .background(Theme.bg)
        .navigationTitle("\(book.name) \(chapter)").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { styling = true } label: { Image(systemName: "textformat.size") }
                    .accessibilityLabel("Text size and typeface")
                    .popover(isPresented: $styling) { ReadingStylePanel().presentationCompactAdaptation(.popover) }
                Button { speaker.speaking ? speaker.stop() : speaker.speak((picked.isEmpty ? verses : picked).map(\.text).joined(separator: " ")) } label: {
                    Image(systemName: speaker.speaking ? "speaker.slash" : "speaker.wave.2")
                }
                .accessibilityLabel(speaker.speaking ? "Stop reading" : "Read aloud")
                Button { go(-1) } label: { Image(systemName: "chevron.left") }.disabled(chapters.first == chapter).accessibilityLabel("Previous chapter")
                Button { go(1) } label: { Image(systemName: "chevron.right") }.disabled(chapters.last == chapter).accessibilityLabel("Next chapter")
            }
        }
        .safeAreaInset(edge: .bottom) { addBar }
        .onDisappear { speaker.stop() }
        .onAppear { if ProcessInfo.processInfo.arguments.contains("-libPanel") { styling = true } }
    }

    private func go(_ d: Int) {
        guard let i = chapters.firstIndex(of: chapter), chapters.indices.contains(i + d) else { return }
        speaker.stop(); sel = nil; note = ""; chapter = chapters[i + d]
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
    }

    private func tap(_ n: Int) {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        if let r = sel {
            if r.lowerBound == r.upperBound { sel = n == r.lowerBound ? nil : min(n, r.lowerBound)...max(n, r.upperBound) }
            else { sel = n...n }
        } else { sel = n...n }
        note = ""
    }

    private func row(_ v: PackVerse) -> some View {
        let isIn = filed.contains(id(v)), on = sel?.contains(v.number) == true
        return Button { tap(v.number) } label: {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text("\(v.number)").font(.caption.weight(.semibold)).foregroundStyle(on ? Theme.accent : Theme.ink2).frame(width: 24, alignment: .trailing)
                Text(v.text).font(face.font(size * scale)).foregroundStyle(Theme.ink).multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
                if isIn { Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.ok).accessibilityHidden(true) }
            }
            .padding(.vertical, 10).padding(.horizontal, 8)
            .background(on ? Theme.paper(.honey).opacity(0.75) : .clear, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Verse \(v.number). \(v.text)\(isIn ? ". In your box" : "")")
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var addBar: some View {
        VStack(spacing: 8) {
            if !note.isEmpty { Text(note).font(.footnote).foregroundStyle(Theme.ink2).multilineTextAlignment(.center).transition(.opacity) }
            HStack(spacing: 10) {
                if sel != nil { Button("Clear") { sel = nil }.buttonStyle(.bordered).tint(Theme.ink2).frame(minHeight: 48) }
                Button(action: add) {
                    Text(label).font(.headline).frame(maxWidth: .infinity, minHeight: 48)
                }
                .buttonStyle(.borderedProminent).tint(Theme.accent).disabled(pending.isEmpty)
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 10)
        .background(.regularMaterial)
    }

    private var label: String {
        let n = pending.count
        if sel == nil { return n == 0 ? "✓ Chapter is in your box" : "Add whole chapter (\(n) \(n == 1 ? "verse" : "verses"))" }
        if n == 0 { return "✓ Already in your box" }
        return "Add \(n) \(n == 1 ? "verse" : "verses")"
    }

    private func add() {
        let added = model.add(pending.map { (pack, book, $0) }, source: sel == nil ? "Library · whole chapter" : "Library · chosen verses")
        guard let first = added.first else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        note = "Scheduled \(added.count) new \(added.count == 1 ? "verse" : "verses"), one per day starting \(Schedule.format(first.start))."
        sel = nil
    }
}
