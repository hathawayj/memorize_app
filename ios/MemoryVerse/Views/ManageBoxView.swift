import SwiftUI

/// Edit the whole box: pick any cards and delete or reschedule them together, delete a whole chapter or a whole batch,
/// see how each card got in, and change the order of cards that have not started yet.
struct ManageBoxView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    private enum Mode: String, CaseIterable { case cards = "Cards", order = "Order" }
    private enum Group: String, CaseIterable { case chapter = "Chapter", source = "How added", month = "Month" }
    @State private var mode: Mode = .cards
    @State private var group: Group = .chapter
    @State private var selection = Set<String>()
    @State private var query = ""
    @State private var confirmDelete: (title: String, ids: Set<String>)?
    @State private var rescheduling = false
    @State private var restart = Date()
    @State private var renaming = false
    @State private var newName = ""
    @State private var clearAll = false
    @State private var sharing = false

    private var cards: [Card] {
        let term = query.trimmingCharacters(in: .whitespaces).lowercased()
        let all = model.cards.sorted { ($0.start, $0.id) < ($1.start, $1.id) }
        return term.isEmpty ? all : all.filter { $0.ref.lowercased().contains(term) || ($0.source ?? "").lowercased().contains(term) }
    }

    private func key(_ c: Card) -> String {
        switch group {
        case .chapter: return "\(c.bookName) \(c.chapter)"
        case .source: return c.source ?? "Added before tracking"
        case .month: return Schedule.monthLong(c.start)
        }
    }

    private var sections: [(title: String, cards: [Card])] {
        var order: [String] = []
        var map: [String: [Card]] = [:]
        for c in cards { let k = key(c); if map[k] == nil { order.append(k) }; map[k, default: []].append(c) }
        return order.map { ($0, map[$0]!) }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Mode", selection: $mode) { ForEach(Mode.allCases, id: \.self) { Text($0.rawValue).tag($0) } }
                    .pickerStyle(.segmented).padding(.horizontal, 16).padding(.vertical, 8)
                if mode == .cards { cardList } else { OrderList() }
            }
            .navigationTitle("Edit box").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
                ToolbarItem(placement: .primaryAction) { menu }
            }
            .confirmationDialog(confirmDelete?.title ?? "", isPresented: Binding(get: { confirmDelete != nil }, set: { if !$0 { confirmDelete = nil } }), titleVisibility: .visible) {
                Button("Delete \(confirmDelete?.ids.count ?? 0) \(confirmDelete?.ids.count == 1 ? "card" : "cards")", role: .destructive) {
                    if let ids = confirmDelete?.ids { model.removeCards(ids); selection.subtract(ids) }
                    confirmDelete = nil
                }
            } message: { Text("Their study history goes with them. This can't be undone.") }
            .confirmationDialog("Delete everything in this box?", isPresented: $clearAll, titleVisibility: .visible) {
                Button("Delete all \(model.cards.count) cards", role: .destructive) { model.removeCards(Set(model.cards.map(\.id))); selection = [] }
            } message: { Text("Study history goes with them. This can't be undone.") }
            .sheet(isPresented: $rescheduling) { rescheduleSheet }
            .sheet(isPresented: $sharing) { CreateShareSheet(only: selection) }
            .alert("Rename box", isPresented: $renaming) {
                TextField("Name", text: $newName)
                Button("Save") { let n = newName.trimmingCharacters(in: .whitespaces); if !n.isEmpty { model.rename(n) } }
                Button("Cancel", role: .cancel) {}
            }
        }
    }

    private var menu: some View {
        Menu {
            if mode == .cards {
                Picker("Group by", selection: $group) { ForEach(Group.allCases, id: \.self) { Text($0.rawValue).tag($0) } }
                Button("Select all shown") { selection = Set(cards.map(\.id)) }
                Button("Select none") { selection = [] }
            }
            Divider()
            Button("Rename box…") { newName = model.profile.name; renaming = true }
            Button("Delete every card…", role: .destructive) { clearAll = true }
        } label: { Image(systemName: "ellipsis.circle").frame(width: 44, height: 44) }
        .accessibilityLabel("More")
    }

    private var cardList: some View {
        List(selection: $selection) {
            Section {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    TextField("Filter by reference or how added", text: $query).textInputAutocapitalization(.never).autocorrectionDisabled()
                }
            }
            ForEach(sections, id: \.title) { section in
                Section {
                    ForEach(section.cards) { c in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(c.ref).font(.body.weight(.semibold))
                            Text(detail(c, hideSource: group == .source)).font(.caption).foregroundStyle(.secondary)
                        }
                        .tag(c.id)
                        .swipeActions { Button("Delete", role: .destructive) { model.removeCards([c.id]); selection.remove(c.id) } }
                    }
                } header: {
                    HStack {
                        Text("\(section.title) · \(section.cards.count)")
                        Spacer()
                        Menu {
                            Button("Select these \(section.cards.count)") { selection.formUnion(section.cards.map(\.id)) }
                            Button("Delete all \(section.cards.count) in \(section.title)…", role: .destructive) {
                                confirmDelete = ("Delete everything in \(section.title)?", Set(section.cards.map(\.id)))
                            }
                        } label: { Image(systemName: "ellipsis.circle").frame(width: 44, height: 32) }
                        .accessibilityLabel("Options for \(section.title)")
                    }
                }
            }
        }
        .environment(\.editMode, .constant(.active))
        .safeAreaInset(edge: .bottom) { if !selection.isEmpty { selectionBar } }
    }

    private func detail(_ c: Card, hideSource: Bool) -> String {
        var parts: [String] = []
        if !hideSource { parts.append(c.source ?? "Added before tracking") }
        if let t = c.addedAt { parts.append("added " + Schedule.format(Schedule.calendarDay(Date(timeIntervalSince1970: t)))) }
        parts.append(c.start > model.day ? "starts \(Schedule.format(c.start))" : "started \(Schedule.format(c.start))")
        if !c.studies.isEmpty { parts.append("\(c.studies.count) study days") }
        return parts.joined(separator: " · ")
    }

    private var selectionBar: some View {
        HStack(spacing: 10) {
            Text("\(selection.count)").font(.subheadline.weight(.semibold)).monospacedDigit()
            Spacer()
            Button("Share") { sharing = true }.buttonStyle(.bordered)
            Button("Reschedule…") { restart = Schedule.date(max(model.day, 0)); rescheduling = true }.buttonStyle(.bordered)
            Button("Delete", role: .destructive) { confirmDelete = ("Delete \(selection.count) selected?", selection) }.buttonStyle(.borderedProminent).tint(.red)
        }
        .controlSize(.small).lineLimit(1)
        .padding(.horizontal, 16).padding(.vertical, 10).background(.regularMaterial)
    }

    private var rescheduleSheet: some View {
        NavigationStack {
            Form {
                Section("Start these \(selection.count) cards on") {
                    DatePicker("First day", selection: $restart, displayedComponents: .date).environment(\.timeZone, TimeZone(secondsFromGMT: 0)!)
                }
                Section { Text("They are filed one per free day from that date, in the order they now start. Study days before the new start are cleared.").font(.footnote).foregroundStyle(.secondary) }
            }
            .navigationTitle("Reschedule").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { rescheduling = false } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Reschedule") {
                        let ids = model.cards.filter { selection.contains($0.id) }.sorted { $0.start < $1.start }.map(\.id)
                        model.reschedule(ids, from: Int(restart.timeIntervalSince1970 / 86_400))
                        rescheduling = false; selection = []
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

/// Cards that have not started yet, in the order they will arrive. Drag to change it.
private struct OrderList: View {
    @EnvironmentObject var model: AppModel
    @State private var items: [Card] = []

    var body: some View {
        List {
            Section {
                if items.isEmpty {
                    Text("No cards are waiting. Everything in the box has already started.").foregroundStyle(.secondary)
                }
                ForEach(items) { c in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(c.ref).font(.body.weight(.semibold))
                            Text("Starts \(Schedule.format(c.start))" + (c.source.map { " · \($0)" } ?? "")).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .onMove { from, to in
                    items.move(fromOffsets: from, toOffset: to)
                    model.setUpcomingOrder(items.map(\.id))
                    items = model.upcoming
                }
            } header: {
                Text("Drag to reorder. Cards that have started keep their place. \(items.count) waiting.").textCase(nil)
            }
            if items.count > 1 {
                Section("Arrange all waiting cards") {
                    Button("Scripture order") { apply(items.sorted { rank($0) < rank($1) }) }
                    Button("Newest added first") { apply(items.sorted { ($0.addedAt ?? 0) > ($1.addedAt ?? 0) }) }
                    Button("Shuffle") { apply(items.shuffled()) }
                }
            }
        }
        .environment(\.editMode, .constant(.active))
        .onAppear { items = model.upcoming }
    }

    private func apply(_ list: [Card]) { model.setUpcomingOrder(list.map(\.id)); items = model.upcoming }

    private func rank(_ c: Card) -> [Int] {
        let books = model.packs.order.compactMap { model.packs.packs[$0] }.flatMap(\.books).map(\.name)
        return [books.firstIndex(of: c.bookName) ?? 9999, c.chapter, c.number]
    }
}

extension Array where Element == Int {
    fileprivate static func < (a: [Int], b: [Int]) -> Bool { a.lexicographicallyPrecedes(b) }
}
