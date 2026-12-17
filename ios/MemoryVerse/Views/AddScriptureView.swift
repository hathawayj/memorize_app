import SwiftUI
import UniformTypeIdentifiers

/// Add scripture: get the free files from the publisher, then choose them here. Everything stays on this phone.
struct AddScriptureView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var choosing = false
    @State private var busy: String?
    @State private var result: (text: String, ok: Bool)?
    @State private var removing: Pack?

    private struct Source { let title: String; let size: String; let url: String; let has: (PackLibrary) -> Bool }
    private static let church = "https://media.ldscdn.org/epub/"
    private let sources: [Source] = [
        Source(title: "Book of Mormon", size: "5 MB", url: church + "scriptures/book-of-mormon/03990_2013-00-0000-book-of-mormon-34406-eng.epub",
               has: { $0.has("lds-bom-2013-en", "1NE") }),
        Source(title: "Doctrine and Covenants, Pearl of Great Price", size: "2 MB",
               url: church + "lds-scriptures/doctrine-and-covenants-pearl-of-great-price/03990_2013-00-0000-doctrine-and-covenants-33569-eng.epub",
               has: { $0.has("lds-dc-2013-en", "DAC") }),
        Source(title: "Old Testament", size: "3 MB", url: church + "lds-scriptures/old-testament/03990_2013-00-0000-old-testament-83290-eng.epub",
               has: { $0.has("bible-kjv-2013-en", "GEN") }),
        Source(title: "New Testament", size: "1 MB", url: church + "lds-scriptures/new-testament/03990_2013-00-0000-new-testament-83291-eng.epub",
               has: { $0.has("bible-kjv-2013-en", "MAT") }),
    ]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Text("Download a file from the publisher, then choose it here. MemoryVerse reads it on your phone and keeps it there. Nothing is uploaded.")
                        .font(.subheadline).foregroundStyle(Theme.ink2)
                }
                .listRowBackground(Color.clear)

                Section {
                    ForEach(sources, id: \.title) { s in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(s.title).foregroundStyle(Theme.ink)
                                Text(s.size + " · e-book").font(.caption).foregroundStyle(Theme.ink2)
                            }
                            Spacer()
                            if s.has(model.packs) { Label("Added", systemImage: "checkmark.circle.fill").font(.footnote).foregroundStyle(Theme.ok) }
                            else { Button("Download") { if let u = URL(string: s.url) { openURL(u) } }.buttonStyle(.bordered).tint(Theme.accent) }
                        }
                        .frame(minHeight: 48)
                    }
                } header: { Text("Latter-day Saint scriptures") } footer: {
                    Text("Free from churchofjesuschrist.org. © Intellectual Reserve, Inc. For your own use. Safari saves the file; then tap Choose a file below.")
                }

                Section {
                    siteLink("lds-aligned", "Latter-day Saint packs", "https://hathawayj.github.io/lds-aligned/")
                    siteLink("bible-aligned", "Bible translations", "https://hathawayj.github.io/bible-aligned/")
                } header: { Text("More packs (.scripturepack)") }

                Section {
                    Button { choosing = true } label: { Label("Choose a file", systemImage: "folder").frame(minHeight: 44) }
                        .disabled(busy != nil)
                    if let busy { HStack(spacing: 10) { ProgressView(); Text(busy).font(.subheadline).foregroundStyle(Theme.ink2) } }
                    if let result {
                        Label(result.text, systemImage: result.ok ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .font(.subheadline).foregroundStyle(result.ok ? Theme.ok : Theme.band)
                    }
                } footer: { Text("Choose a .epub from the Church, or a .scripturepack. You can also open one from Files or Safari with Share, then MemoryVerse.") }

                Section("In your library") {
                    HStack { Text("King James Version").foregroundStyle(Theme.ink); Spacer(); Text("Included").font(.footnote).foregroundStyle(Theme.ink2) }.frame(minHeight: 44)
                    ForEach(model.packs.order.compactMap { model.packs.packs[$0] }.filter(\.imported)) { pack in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(pack.title).foregroundStyle(Theme.ink)
                                Text("\(pack.books.count) books · \(pack.verseCount) verses").font(.caption).foregroundStyle(Theme.ink2)
                            }
                            Spacer()
                            Button("Remove", role: .destructive) { removing = pack }.font(.footnote).frame(minHeight: 44)
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden).background(Theme.bg)
            .navigationTitle("Add scripture").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { dismiss() } } }
            .fileImporter(isPresented: $choosing, allowedContentTypes: [.item], allowsMultipleSelection: true) { r in
                if case .success(let urls) = r { Task { await run(urls) } }
            }
            .confirmationDialog("Remove \(removing?.title ?? "this pack")?", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }), titleVisibility: .visible) {
                Button("Remove", role: .destructive) { if let p = removing { model.packs.remove(p.id) }; removing = nil }
            } message: { Text("Verses already in your box stay. You can add the file again later.") }
            .task {
                await model.packs.loadAll()
                if !model.pendingImport.isEmpty { let urls = model.pendingImport; model.pendingImport = []; await run(urls) }
            }
        }
    }

    private func siteLink(_ name: String, _ about: String, _ url: String) -> some View {
        Button { if let u = URL(string: url) { openURL(u) } } label: {
            HStack { VStack(alignment: .leading, spacing: 2) { Text(name).foregroundStyle(Theme.ink); Text(about).font(.caption).foregroundStyle(Theme.ink2) }
                Spacer(); Image(systemName: "arrow.up.right.square").foregroundStyle(Theme.ink2) }
                .frame(minHeight: 48)
        }
    }

    private func run(_ urls: [URL]) async {
        result = nil
        var added: [Pack] = []
        for url in urls {
            busy = "Reading \(url.lastPathComponent)…"
            do { added += try await model.packs.importFile(url) }
            catch { busy = nil; result = (error.localizedDescription, false); return }
        }
        busy = nil
        let names = added.map(\.title).joined(separator: ", ")
        result = (added.isEmpty ? "Nothing new was added." : "Added \(names).", !added.isEmpty)
        UINotificationFeedbackGenerator().notificationOccurred(added.isEmpty ? .warning : .success)
    }
}

extension PackLibrary {
    /// True when this pack is here and holds the given book.
    func has(_ id: String, _ book: String) -> Bool { packs[id]?.books.contains { $0.code == book } ?? false }
}
