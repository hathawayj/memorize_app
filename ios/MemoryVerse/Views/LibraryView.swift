import SwiftUI

enum LibRoute: Hashable {
    case pack(String)
    case recommended
    case book(String, String)
    case chapter(String, String, Int, Int?)   // pack, book, chapter, verse to show selected
}

/// The Library: a shelf of scriptures, then books, chapters and verses. Search or a typed reference jumps straight in.
struct LibraryView: View {
    @EnvironmentObject var model: AppModel
    @AppStorage("mv.lib.last") private var last = ""
    @State private var path: [LibRoute] = []
    @State private var query = ""
    @State private var hits: [LibrarySearch.Hit] = []
    @State private var searched = false
    @FocusState private var typing: Bool
    @State private var adding = false
    @AppStorage(LibPrefs.sizeKey) private var size = LibPrefs.defaultSize
    @AppStorage(LibPrefs.fontKey) private var fontName = LibFont.goudy.rawValue

    private var packs: [Pack] { model.packs.order.compactMap { model.packs.packs[$0] } }
    private var onlyPack: Pack? { packs.count == 1 && model.packs.expected == 1 ? packs.first : nil }

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    searchField
                    if !hits.isEmpty || searched { results }
                    else {
                        if let cont = continueRoute { continueCard(cont) }
                        if !packs.isEmpty { recommendedCard }
                        if let pack = onlyPack {
                            addCard
                            BookGrid(pack: pack) { path.append(.book(pack.id, $0.code)) }
                        } else if !packs.isEmpty { shelf }
                        else { ProgressView("Opening scripture…").frame(maxWidth: .infinity).padding(40) }
                    }
                }
                .padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 30)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.bg)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: LibRoute.self) { route in
                switch route {
                case .recommended:
                    RecommendedView { r in
                        if onlyPack == nil { path.append(.pack(r.pack.id)) }
                        path.append(.book(r.pack.id, r.book.code)); path.append(.chapter(r.pack.id, r.book.code, r.chapter, r.verses.first?.number))
                    }
                case .pack(let id):
                    if let pack = model.packs.packs[id] {
                        ScrollView { BookGrid(pack: pack) { path.append(.book(id, $0.code)) }.padding(18) }
                            .background(Theme.bg).navigationTitle(pack.title).navigationBarTitleDisplayMode(.inline)
                    }
                case .book(let id, let code):
                    if let pack = model.packs.packs[id], let book = pack.books.first(where: { $0.code == code }) {
                        ChapterGrid(pack: pack, book: book) { path.append(.chapter(id, code, $0, nil)) }
                    }
                case .chapter(let id, let code, let chapter, let verse):
                    if let pack = model.packs.packs[id], let book = pack.books.first(where: { $0.code == code }) {
                        VerseList(pack: pack, book: book, chapter: chapter, highlight: verse).onAppear { last = "\(id)|\(code)|\(chapter)" }
                    }
                }
            }
        }
        .sheet(isPresented: $adding) { AddScriptureView() }
        .onChange(of: model.pendingImport) { _, v in if !v.isEmpty { adding = true } }
        .onAppear { if !model.pendingImport.isEmpty { adding = true } }
        .onChange(of: path) { _, p in model.libraryDeep = !p.isEmpty }
        .onDisappear { model.libraryDeep = false }
        .task {
            await model.packs.loadAll()
            if ProcessInfo.processInfo.arguments.contains("-libRecommended"), path.isEmpty { path.append(.recommended) }
            // Test hook: -libOpen PSA:23:3 opens Psalm 23 with verse 3 selected; -libOpen PSA opens the chapter grid.
            if let i = ProcessInfo.processInfo.arguments.firstIndex(of: "-libOpen"), path.isEmpty,
               var spec = ProcessInfo.processInfo.arguments[safe: i + 1] {
                var id = PackLibrary.ids[0]
                if let slash = spec.firstIndex(of: "/") { id = String(spec[..<slash]); spec = String(spec[spec.index(after: slash)...]) }
                let p = spec.split(separator: ":").map(String.init)
                path.append(.book(id, p[0]))
                if p.count > 1, let c = Int(p[1]) { path.append(.chapter(id, p[0], c, p.count > 2 ? Int(p[2]) : nil)) }
            }
        }
    }

    // MARK: Search

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(Theme.ink2)
            TextField("Go to a verse or search words", text: $query)
                .focused($typing).submitLabel(.search).textInputAutocapitalization(.never).autocorrectionDisabled()
                .onSubmit(runSearch)
                .onChange(of: query) { _, v in if v.isEmpty { hits = []; searched = false } }
            if !query.isEmpty {
                Button { query = ""; hits = []; searched = false } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.ink2).frame(width: 44, height: 44) }
                    .accessibilityLabel("Clear search")
            }
            Button { adding = true } label: { Image(systemName: "plus.circle.fill").font(.title2).foregroundStyle(Theme.accent).frame(width: 44, height: 44) }
                .accessibilityLabel("Add scripture")
        }
        .padding(.horizontal, 14).frame(minHeight: 48)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.line))
    }

    private func runSearch() {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return }
        typing = false
        if let place = LibrarySearch.place(for: q, in: packs) {
            query = ""; hits = []; searched = false
            if onlyPack == nil { path.append(.pack(place.pack)) }
            path.append(.book(place.pack, place.book))
            if let c = place.chapter { path.append(.chapter(place.pack, place.book, c, place.verse)) }
            return
        }
        let all = packs
        Task {
            let found = await Task.detached { LibrarySearch.text(q, in: all) }.value
            hits = found; searched = true
        }
    }

    @ViewBuilder private var results: some View {
        if hits.isEmpty {
            VStack(spacing: 6) {
                Text("Nothing found").font(.verse(22, relativeTo: .title3)).foregroundStyle(Theme.ink)
                Text("Try a reference like Alma 32:21 or Ps 23, or at least three letters of a word.").font(.footnote).foregroundStyle(Theme.ink2).multilineTextAlignment(.center)
            }.frame(maxWidth: .infinity).padding(.top, 30)
        } else {
            Text("\(hits.count)\(hits.count >= 60 ? "+" : "") \(hits.count == 1 ? "verse" : "verses")").font(.caption.weight(.semibold)).foregroundStyle(Theme.ink2)
            ForEach(hits) { hit in
                Button {
                    if onlyPack == nil { path.append(.pack(hit.pack)) }
                    path.append(.book(hit.pack, hit.book)); path.append(.chapter(hit.pack, hit.book, hit.chapter, hit.number))
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("\(hit.bookName) \(hit.chapter):\(hit.number)").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.accent)
                        Text(hit.text).font((LibFont(rawValue: fontName) ?? .goudy).font(size * 0.85)).foregroundStyle(Theme.ink).lineLimit(3).multilineTextAlignment(.leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 8).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                Divider()
            }
        }
    }

    // MARK: Continue and the shelf

    private var continueRoute: LibRoute? {
        let p = last.split(separator: "|").map(String.init)
        guard p.count == 3, let c = Int(p[2]), model.packs.packs[p[0]] != nil else { return nil }
        return .chapter(p[0], p[1], c, nil)
    }

    private func continueCard(_ route: LibRoute) -> some View {
        guard case .chapter(let id, let code, let chapter, _) = route, let pack = model.packs.packs[id],
              let book = pack.books.first(where: { $0.code == code }) else { return AnyView(EmptyView()) }
        return AnyView(Button {
            if onlyPack == nil { path.append(.pack(id)) }
            path.append(.book(id, code)); path.append(route)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "bookmark.fill").foregroundStyle(Theme.band).font(.title3)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Continue").font(.caption.weight(.semibold)).foregroundStyle(Theme.ink2)
                    Text("\(book.name) \(chapter)").font(.verse(22, relativeTo: .title3)).foregroundStyle(Theme.ink)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(Theme.ink2)
            }
            .padding(14).frame(minHeight: 60)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.line))
        }
        .buttonStyle(.plain))
    }

    private var shelf: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Your scriptures").font(.caption.weight(.semibold)).foregroundStyle(Theme.ink2)
            ForEach(packs) { pack in
                Button { path.append(.pack(pack.id)) } label: {
                    HStack(spacing: 14) {
                        RoundedRectangle(cornerRadius: 4).fill(Theme.indigo).frame(width: 14, height: 56)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(pack.title).font(.verse(20, relativeTo: .headline)).foregroundStyle(Theme.ink)
                            Text("\(pack.books.count) books · \(pack.books.reduce(0) { $0 + $1.verses.count }) verses").font(.footnote).foregroundStyle(Theme.ink2)
                        }
                        Spacer(); Image(systemName: "chevron.right").foregroundStyle(Theme.ink2)
                    }
                    .padding(12).frame(minHeight: 72)
                    .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.line))
                }
                .buttonStyle(.plain)
            }
            if !model.packs.ready { HStack(spacing: 10) { ProgressView(); Text("Opening the rest…").font(.footnote).foregroundStyle(Theme.ink2) }.frame(minHeight: 44) }
            addCard
        }
    }

    private var recommendedCard: some View {
        Button { path.append(.recommended) } label: {
            HStack(spacing: 12) {
                Image(systemName: "star.circle.fill").font(.title2).foregroundStyle(Theme.band)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Recommended").font(.headline).foregroundStyle(Theme.ink)
                    Text("200 verse sets and the best-loved chapters in each volume").font(.footnote).foregroundStyle(Theme.ink2).multilineTextAlignment(.leading)
                }
                Spacer(); Image(systemName: "chevron.right").foregroundStyle(Theme.ink2)
            }
            .padding(14).frame(minHeight: 60)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.line))
        }
        .buttonStyle(.plain)
    }

    private var addCard: some View {
        Button { adding = true } label: {
            HStack(spacing: 12) {
                Image(systemName: "plus.circle").font(.title2).foregroundStyle(Theme.accent)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Add scripture").font(.headline).foregroundStyle(Theme.ink)
                    Text("Book of Mormon, D&C, Pearl of Great Price and more").font(.footnote).foregroundStyle(Theme.ink2).multilineTextAlignment(.leading)
                }
                Spacer()
            }
            .padding(14).frame(minHeight: 60)
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.accent.opacity(0.5), style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])))
        }
        .buttonStyle(.plain)
    }
}
