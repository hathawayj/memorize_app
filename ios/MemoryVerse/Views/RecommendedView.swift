import SwiftUI

/// Verse sets and chapters picked from the Church's seminary lists, General Conference citations and popular Bible lists,
/// shown for whatever scripture is loaded. Tap to choose, then add them to the box.
struct RecommendedView: View {
    @EnvironmentObject var model: AppModel
    var openChapter: (RecResolved) -> Void = { _ in }
    @State private var volumeKey = "bom"
    @State private var showChapters = false
    @State private var picked: Set<String> = []
    @State private var note = ""

    private var packs: [Pack] { model.packs.order.compactMap { model.packs.packs[$0] } }

    private struct Row: Identifiable { let item: RecItem; let found: RecResolved; var id: String { item.id } }

    private func rows(_ v: RecVolume) -> [Row] {
        (showChapters ? v.chapters : v.sets).compactMap { item in RecommendedView.resolveCached(item, packs).map { Row(item: item, found: $0) } }
    }
    private static func resolveCached(_ item: RecItem, _ packs: [Pack]) -> RecResolved? { Recommended.resolve(item, in: packs) }

    private var available: [RecVolume] { Recommended.volumes.filter { v in v.sets.contains { Recommended.resolve($0, in: packs) != nil } || v.chapters.contains { Recommended.resolve($0, in: packs) != nil } } }
    private var current: RecVolume? { available.first { $0.key == volumeKey } ?? available.first }
    private var filed: Set<String> { Set(model.cards.map(\.id)) }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Verse sets and chapters drawn from seminary lists, General Conference citations and popular Bible lists. They are guides to usage, not a measured ranking.")
                        .font(.footnote).foregroundStyle(Theme.ink2)
                    if available.isEmpty {
                        VStack(spacing: 8) {
                            Text("Nothing to show yet").font(.verse(22, relativeTo: .title3))
                            Text("Open the Library's Add scripture to bring in the Book of Mormon, Doctrine and Covenants or Pearl of Great Price, and their recommended verses appear here.")
                                .font(.footnote).foregroundStyle(Theme.ink2).multilineTextAlignment(.center)
                        }.frame(maxWidth: .infinity).padding(.top, 30)
                    } else if let vol = current {
                        Picker("Volume", selection: Binding(get: { vol.key }, set: { volumeKey = $0; picked = [] })) {
                            ForEach(available) { Text(short($0.key)).tag($0.key) }
                        }.pickerStyle(.segmented)
                        Picker("Kind", selection: $showChapters) {
                            Text("Verse sets").tag(false); Text("Chapters").tag(true)
                        }.pickerStyle(.segmented).onChange(of: showChapters) { _, _ in picked = [] }
                        let list = rows(vol)
                        HStack {
                            Text("\(vol.name) · \(list.count) \(showChapters ? "chapters" : "sets")").font(.caption.weight(.semibold)).foregroundStyle(Theme.ink2)
                            Spacer()
                            Button(picked.count == list.count ? "Clear" : "Select all") { picked = picked.count == list.count ? [] : Set(list.map(\.id)) }
                                .font(.caption.weight(.semibold)).frame(minHeight: 44)
                        }
                        ForEach(list) { row in rowView(row); Divider() }
                    }
                }
                .padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 30)
            }
            if !picked.isEmpty || !note.isEmpty { bar }
        }
        .background(Theme.bg)
        .navigationTitle("Recommended").navigationBarTitleDisplayMode(.inline)
        .onAppear { if current == nil || !available.contains(where: { $0.key == volumeKey }), let f = available.first { volumeKey = f.key } }
    }

    private func short(_ key: String) -> String {
        ["ot": "OT", "nt": "NT", "bom": "BoM", "dc": "D&C", "pogp": "PoGP"][key] ?? key
    }

    private func rowView(_ row: Row) -> some View {
        let on = picked.contains(row.id)
        let ids = row.found.cardIDs
        let inBox = ids.filter { filed.contains($0) }.count
        let badges = Array(Set(row.item.sources.compactMap(Recommended.sourceLabel))).sorted()
        return HStack(alignment: .top, spacing: 12) {
            Button { if on { picked.remove(row.id) } else { picked.insert(row.id) } } label: {
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: inBox == ids.count ? "checkmark.circle.fill" : on ? "checkmark.circle.fill" : "circle")
                        .font(.title3).foregroundStyle(inBox == ids.count ? Theme.ok : on ? Theme.accent : Theme.ink2).frame(width: 28)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(row.item.ref).font(.headline).foregroundStyle(Theme.ink)
                        Text(row.item.theme).font(.subheadline).foregroundStyle(Theme.ink2).multilineTextAlignment(.leading)
                        HStack(spacing: 6) {
                            Text("\(ids.count) \(ids.count == 1 ? "verse" : "verses")" + (inBox > 0 && inBox < ids.count ? " · \(inBox) in box" : inBox == ids.count ? " · in your box" : ""))
                            ForEach(badges, id: \.self) { b in Text(b).padding(.horizontal, 6).padding(.vertical, 1).background(Theme.paper(.honey), in: Capsule()) }
                        }.font(.caption).foregroundStyle(Theme.ink2)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button { openChapter(row.found) } label: { Image(systemName: "book").frame(width: 44, height: 44) }
                .accessibilityLabel("Read \(row.item.ref)")
        }
        .padding(.vertical, 6).frame(minHeight: 60)
        .accessibilityElement(children: .contain)
    }

    private var bar: some View {
        VStack(spacing: 8) {
            if !note.isEmpty { Text(note).font(.footnote).foregroundStyle(Theme.ink2).multilineTextAlignment(.center) }
            if !picked.isEmpty {
                Button(action: add) {
                    let n = newCount
                    Text(n == 0 ? "✓ Already in your box" : "Add \(n) \(n == 1 ? "verse" : "verses") to my box").font(.headline).frame(maxWidth: .infinity, minHeight: 48)
                }.buttonStyle(.borderedProminent).tint(Theme.accent).disabled(newCount == 0)
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 10).background(.regularMaterial)
    }

    private var chosen: [Row] { current.map { rows($0).filter { picked.contains($0.id) } } ?? [] }
    private var newCount: Int { Set(chosen.flatMap { $0.found.cardIDs }).subtracting(filed).count }

    private func add() {
        var verses: [(Pack, PackBook, PackVerse)] = []
        for row in chosen { for v in row.found.verses { verses.append((row.found.pack, row.found.book, v)) } }
        let added = model.add(verses, source: showChapters ? "Recommended chapter" : "Recommended set")
        guard let first = added.first else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
        note = "Scheduled \(added.count) new \(added.count == 1 ? "verse" : "verses"), one per day starting \(Schedule.format(first.start))."
        picked = []
    }
}
