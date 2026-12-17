import SwiftUI

private struct MonthGroup: Identifiable {
    let key: String
    let label: String
    let long: String
    let cards: [Card]
    var id: String { key }
}

struct BoxView: View {
    @EnvironmentObject var model: AppModel
    @State private var selectedID: String?
    @State private var query = ""
    @State private var managing: Card?
    @State private var editing = false
    @AppStorage("mv.trayCompact") private var compact = false

    private var filed: [Card] { model.cards.sorted { $0.start < $1.start } }

    private var months: [MonthGroup] {
        Dictionary(grouping: filed) { Schedule.monthKey($0.start) }
            .map { key, cards in
                MonthGroup(key: key, label: Schedule.monthShort(cards[0].start), long: Schedule.monthLong(cards[0].start), cards: cards)
            }
            .sorted { $0.key < $1.key }
    }

    private var selected: Card? {
        if let id = selectedID, let card = model.card(id) { return card }
        return filed.first { $0.isDue(on: model.day) } ?? filed.last
    }

    private var results: [Card] {
        let term = query.trimmingCharacters(in: .whitespaces).lowercased()
        guard !term.isEmpty else { return [] }
        return filed.filter { $0.ref.lowercased().contains(term) || $0.text.lowercased().contains(term) || $0.edition.lowercased().contains(term) }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if filed.isEmpty {
                    WelcomePanel(title: "Your box is empty") {
                        Text("Choose a verse in the Library to start your box.").foregroundStyle(Theme.ink2)
                        Button("Open the Library") { model.tab = .library }.buttonStyle(PrimaryButtonStyle())
                    }
                } else {
                    search
                    if !query.isEmpty { resultsList } else { tray }
                }
            }
            .padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 30)
        }
        .background(Theme.bg)
        .onAppear { if ProcessInfo.processInfo.arguments.contains("-boxEdit") { editing = true } }
        .sheet(isPresented: $editing) { ManageBoxView() }
        .sheet(item: $managing) { card in ManageCardSheet(card: card) { selectedID = nil } }
    }

    private var search: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Image(systemName: "magnifyingglass").foregroundStyle(Theme.ink2)
                TextField("Search by book, reference, or verse text", text: $query)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                if !query.isEmpty { Button { query = "" } label: { Image(systemName: "xmark.circle.fill") }.foregroundStyle(Theme.ink2) }
            }
            .padding(.horizontal, 14).frame(minHeight: 46)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.line))
            HStack {
                Text(totals).font(.footnote).foregroundStyle(Theme.ink2).monospacedDigit()
                Spacer()
                Button { editing = true } label: { Label("Edit box", systemImage: "checklist") }
                    .font(.footnote.weight(.semibold)).frame(minHeight: 44)
            }
        }
    }

    private var totals: String {
        let books = Set(filed.map(\.bookName)).count
        let chapters = Set(filed.map { "\($0.bookName) \($0.chapter)" }).count
        let reviews = filed.reduce(0) { $0 + $1.studies.count }
        return "\(books) books · \(chapters) chapters · \(filed.count) verses · \(reviews.formatted()) reviews"
    }

    private var resultsList: some View {
        VStack(spacing: 0) {
            ForEach(results.prefix(30)) { card in
                Button {
                    selectedID = card.id; query = ""
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(card.ref) · \(card.edition)").font(.subheadline.weight(.semibold))
                            Text(card.text).font(.verse(16)).lineLimit(1).foregroundStyle(Theme.ink2)
                        }
                        Spacer()
                        Text("\(card.studies.count) reviews").font(.caption).foregroundStyle(Theme.ink2)
                    }
                    .padding(.horizontal, 14).frame(minHeight: 56)
                }
                .buttonStyle(.plain)
                Divider()
            }
            if results.isEmpty { Text("No filed verses match this search.").foregroundStyle(Theme.ink2).padding(14) }
            if results.count > 30 { Text("Showing 30 of \(results.count). Type more to narrow it down.").font(.footnote).foregroundStyle(Theme.ink2).padding(14) }
        }
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.line))
    }

    // MARK: The walnut tray

    private var tray: some View {
        let card = selected!
        let key = Schedule.monthKey(card.start)
        let group = months.first { $0.key == key }
        return VStack(spacing: 0) {
            ZStack(alignment: .top) {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(LinearGradient(colors: [Color(hex: 0x9B6C57), Color(hex: 0x6F4538), Color(hex: 0x4F3027), Color(hex: 0x6F4538), Color(hex: 0x9B6C57)], startPoint: .leading, endPoint: .trailing))
                VStack(spacing: 0) {
                    if !compact { dividers(selectedKey: key).padding(.top, 14) }
                    monthStrip(group: group, card: card).padding(.top, compact ? 12 : 6)
                    boxCard(card)
                    StackEdges(heft: min(1, Double(filed.count) / 300)).padding(.horizontal, 9)
                    frontPlate
                }
                .padding(.horizontal, 12)
            }
            .shadow(color: .black.opacity(0.3), radius: 16, y: 12)
            keyRow.padding(.top, 14)
        }
    }

    private func dividers(selectedKey: String) -> some View {
        let columns = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]
        return LazyVGrid(columns: columns, spacing: 8) {
            ForEach(months) { month in
                Button { selectedID = month.cards[0].id } label: {
                    Text(month.label).font(.system(.callout, design: .serif).italic().weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .foregroundStyle(month.key == selectedKey ? Color(hex: 0xFFF9E6) : Color(hex: 0x4D4130))
                        .background(month.key == selectedKey
                            ? AnyShapeStyle(LinearGradient(colors: [Color(hex: 0x4D4585), Color(hex: 0x2D2858)], startPoint: .top, endPoint: .bottom))
                            : AnyShapeStyle(LinearGradient(colors: [Color(hex: 0xFFF7DF), Color(hex: 0xE6D6B0)], startPoint: .top, endPoint: .bottom)),
                                    in: UnevenRoundedRectangle(topLeadingRadius: 10, bottomLeadingRadius: 3, bottomTrailingRadius: 3, topTrailingRadius: 10))
                        .shadow(color: .black.opacity(0.4), radius: 2, y: 2)
                }
                .accessibilityLabel("Browse \(month.long)")
                .accessibilityAddTraits(month.key == selectedKey ? .isSelected : [])
            }
        }
    }

    private func monthStrip(group: MonthGroup?, card: Card) -> some View {
        let index = months.firstIndex { $0.key == group?.key } ?? 0
        let days = group.map { Array(Set($0.cards.map(\.start))).sorted() } ?? []
        return VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 2) {
                Button { selectedID = months[index - 1].cards[0].id } label: { Image(systemName: "chevron.left") }
                    .disabled(index == 0).frame(width: 44, height: 44).accessibilityLabel("Previous month")
                Text(group?.long ?? "").font(.system(.body, design: .serif).italic()).frame(maxWidth: .infinity)
                Button { selectedID = months[index + 1].cards[0].id } label: { Image(systemName: "chevron.right") }
                    .disabled(index >= months.count - 1).frame(width: 44, height: 44).accessibilityLabel("Next month")
                Button(compact ? "Show dividers" : "Hide dividers") { withAnimation { compact.toggle() } }
                    .font(.caption.weight(.semibold)).padding(.horizontal, 10).frame(minHeight: 44)
            }
            .foregroundStyle(Color(hex: 0x4D4130)).tint(Color(hex: 0x4D4130))
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 2) {
                        ForEach(days, id: \.self) { d in
                            let on = d == card.start
                            Button { if let c = group?.cards.first(where: { $0.start == d }) { selectedID = c.id } } label: {
                                Text("\(Schedule.dayOfMonth(d))").font(.body.weight(.semibold)).monospacedDigit()
                                    .frame(minWidth: 44, minHeight: 44)
                                    .foregroundStyle(on ? Theme.ink : Color(hex: 0x3B3322))
                                    .background(on ? Color(hex: 0xFFFDF5) : .clear, in: UnevenRoundedRectangle(topLeadingRadius: 7, topTrailingRadius: 7))
                                    .overlay(alignment: .bottom) { if on { Rectangle().fill(Theme.indigo).frame(height: 3) } }
                            }
                            .id(d)
                            .accessibilityLabel(Schedule.format(d))
                        }
                    }
                }
                .onAppear { proxy.scrollTo(card.start, anchor: .center) }
                .onChange(of: card.start) { _, v in withAnimation { proxy.scrollTo(v, anchor: .center) } }
            }
        }
        .padding(.horizontal, 8).padding(.top, 6)
        .background(Color(hex: 0xF0E5C8), in: UnevenRoundedRectangle(topLeadingRadius: 8, topTrailingRadius: 8))
    }

    private func boxCard(_ card: Card) -> some View {
        let due = card.isDue(on: model.day)
        let status: String = due ? (card.studied(on: model.day) ? "Studied today" : "Due today")
            : (card.start > model.day ? "Starts \(Schedule.format(card.start))" : "Filed")
        return VStack(spacing: 0) {
            PaperCard(stock: card.stock, minHeight: 330) {
                CardHeading(card: card)
                FitVerse(text: card.text, height: 250, maxSize: 30).padding(.vertical, 10)
                HStack(spacing: 8) {
                    if due {
                        PillButton(title: "Practice this card", systemImage: "arrow.up") {
                            if let i = model.hand.firstIndex(where: { $0.id == card.id }) { model.setHandIndex(i) }
                            model.tab = .hand
                        }
                    }
                    PillButton(title: "Manage…") { managing = card }
                }
                .padding(.bottom, 8)
                Divider().overlay(Theme.edge(card.stock))
                HStack {
                    Text("\(status) · Start \(Schedule.format(card.start))")
                    Spacer()
                    Text("\(card.studies.count) study days")
                }
                .font(.caption).foregroundStyle(Theme.cardInk2).padding(.vertical, 8)
                TrackingStrip(card: card)
            }

        }
        .gesture(DragGesture(minimumDistance: 30).onEnded { v in step(card, v.translation.width < 0 ? 1 : -1) })
    }

    private func step(_ card: Card, _ delta: Int) {
        guard let i = filed.firstIndex(of: card), filed.indices.contains(i + delta) else { return }
        withAnimation(.snappy) { selectedID = filed[i + delta].id }
    }

    private var frontPlate: some View {
        Text("\(filed.count) CARDS").font(.system(size: 12, weight: .semibold)).tracking(1.2).monospacedDigit()
            .foregroundStyle(Color(hex: 0x4A3D2B)).padding(.horizontal, 18).padding(.vertical, 3)
            .background(Color(hex: 0xECDCB4)).overlay(Rectangle().stroke(Color(hex: 0x9C8350)))
            .frame(maxWidth: .infinity, minHeight: 46)
            .background(LinearGradient(colors: [Color(hex: 0xA2604A), Color(hex: 0x6C3E30)], startPoint: .top, endPoint: .bottom),
                        in: UnevenRoundedRectangle(bottomLeadingRadius: 20, bottomTrailingRadius: 20))
            .padding(.horizontal, -12)
    }

    private var keyRow: some View {
        HStack(spacing: 14) {
            Text("Study days").fontWeight(.semibold)
            ForEach([(Stock.ivory, "0"), (.cream, "1–6"), (.honey, "7–11"), (.amber, "12+")], id: \.1) { stock, label in
                HStack(spacing: 5) {
                    RoundedRectangle(cornerRadius: 3).fill(Theme.paper(stock)).frame(width: 14, height: 11)
                        .overlay(RoundedRectangle(cornerRadius: 3).stroke(Theme.edge(stock)))
                    Text(label)
                }
            }
        }
        .font(.caption).foregroundStyle(Theme.ink2).frame(maxWidth: .infinity)
    }
}

/// The edges of every card still in the box, seen from the front. More cards, thicker stack.
struct StackEdges: View {
    let heft: Double
    var body: some View {
        Canvas { ctx, size in
            var y: CGFloat = 0
            var i = 0
            while y < size.height {
                let color = i % 2 == 0 ? Theme.paper(.cream) : Theme.edge(.cream)
                ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: 1.5)), with: .color(color))
                y += 3; i += 1
            }
        }
        .frame(height: 10 + heft * 56)
        .overlay(alignment: .top) { LinearGradient(colors: [.black.opacity(0.25), .clear], startPoint: .top, endPoint: .bottom).frame(height: 10) }
        .accessibilityHidden(true)
    }
}

struct ManageCardSheet: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    let card: Card
    var onChange: () -> Void
    @State private var date: Date
    @State private var armed = false
    @State private var message = ""

    init(card: Card, onChange: @escaping () -> Void) {
        self.card = card
        self.onChange = onChange
        _date = State(initialValue: Schedule.date(card.start))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("\(card.ref) · \(card.edition)").font(.headline)
                    Text("Starts \(Schedule.format(card.start)) · \(card.studies.count) study days").foregroundStyle(.secondary)
                    Text("Added: \(card.source ?? "before tracking")").foregroundStyle(.secondary).font(.footnote)
                }
                Section("Move to a different start day") {
                    DatePicker("Start day", selection: $date, displayedComponents: .date)
                        .environment(\.timeZone, TimeZone(secondsFromGMT: 0)!)
                    Button("Move") {
                        let day = Int(date.timeIntervalSince1970 / 86_400)
                        if model.move(card, toStart: day) { onChange(); dismiss() }
                        else { message = "Another verse already starts on that day. Pick a free day." }
                    }
                    if !message.isEmpty { Text(message).foregroundStyle(.red).font(.footnote) }
                }
                Section {
                    Button(armed ? "Tap again to remove \(card.ref)" : "Remove from my box", role: .destructive) {
                        if armed { model.remove(card); onChange(); dismiss() } else { armed = true }
                    }
                }
            }
            .navigationTitle("Manage card").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}
