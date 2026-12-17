import SwiftUI

struct LibraryView: View {
    @EnvironmentObject var model: AppModel
    @State private var packID = PackLibrary.ids[0]
    @State private var bookCode = "PSA"
    @State private var chapter = 23
    @State private var note = ""

    private var pack: Pack? { model.packs.packs[packID] }
    private var book: PackBook? { pack?.books.first { $0.code == bookCode } ?? pack?.books.first }
    private var verses: [PackVerse] { book?.verses(in: chapter) ?? [] }
    private var filedIDs: Set<String> { Set(model.cards.map(\.id)) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let pack, let book {
                    controls(pack: pack, book: book)
                    let pending = verses.filter { !filedIDs.contains(pack.card(book: book, verse: $0, start: 0).id) }
                    HStack {
                        Text("\(book.name) \(chapter)").font(.verse(30, relativeTo: .title)).foregroundStyle(Theme.ink)
                        Spacer()
                        Button(pending.isEmpty ? "✓ Chapter filed" : "Add chapter") {
                            let added = model.add(pending.map { (pack, book, $0) })
                            if let first = added.first { note = "Scheduled \(added.count) new \(added.count == 1 ? "verse" : "verses"), one per day starting \(Schedule.format(first.start))." }
                        }
                        .buttonStyle(.borderedProminent).tint(Theme.accent).disabled(pending.isEmpty)
                    }
                    if !note.isEmpty { Text(note).font(.footnote).foregroundStyle(Theme.ink2) }
                    ForEach(verses, id: \.self) { verse in
                        let id = pack.card(book: book, verse: verse, start: 0).id
                        let filed = filedIDs.contains(id)
                        HStack(alignment: .center, spacing: 12) {
                            (Text("\(verse.number) ").font(.caption).foregroundStyle(Theme.ink2) + Text(verse.text).font(.verse(20, relativeTo: .body)))
                                .foregroundStyle(Theme.ink).frame(maxWidth: .infinity, alignment: .leading)
                            Button { _ = model.add([(pack, book, verse)]) } label: {
                                Text(filed ? "✓" : "+ Add").font(.subheadline.weight(.semibold)).frame(minWidth: 56, minHeight: 44)
                            }
                            .buttonStyle(.bordered).tint(filed ? Theme.ok : Theme.accent).disabled(filed)
                            .accessibilityLabel(filed ? "Filed \(book.name) \(chapter):\(verse.number)" : "Add \(book.name) \(chapter):\(verse.number)")
                        }
                        .padding(.vertical, 8)
                        Divider()
                    }
                } else { ProgressView("Opening scripture…").frame(maxWidth: .infinity).padding(40) }
            }
            .padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 30)
        }
        .background(Theme.bg)
        .task { await model.packs.loadAll() }
        .onChange(of: packID) { _, _ in
            if let b = pack?.books.first { bookCode = b.code; chapter = b.chapters.first ?? 1 }
        }
        .onChange(of: bookCode) { _, _ in if let b = book, !b.chapters.contains(chapter) { chapter = b.chapters.first ?? 1 } }
    }

    private func controls(pack: Pack, book: PackBook) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("Scripture pack", selection: $packID) {
                ForEach(PackLibrary.ids, id: \.self) { id in Text(model.packs.packs[id]?.title ?? id).tag(id) }
            }
            .pickerStyle(.menu)
            HStack {
                Picker("Book", selection: $bookCode) { ForEach(pack.books) { Text($0.name).tag($0.code) } }
                Picker("Chapter", selection: $chapter) { ForEach(book.chapters, id: \.self) { Text("Chapter \($0)").tag($0) } }
            }
            .pickerStyle(.menu)
        }
        .padding(12).frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.line))
    }
}
