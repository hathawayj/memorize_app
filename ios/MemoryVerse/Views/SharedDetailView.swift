import SwiftUI

struct SharedDetailView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    let share: ReceivedShare
    @State private var filter = Filter.all
    @State private var practicing = false
    @State private var added: String?
    @State private var picked = Set<String>()
    @State private var choosing = false
    enum Filter: String, CaseIterable { case all = "All verses", common = "In common", new = "New to me" }

    private var mineIDs: Set<String> { Set(model.cards.map(\.id)) }
    private var cards: [SharedCard] { share.snapshot.cards }
    private var common: [SharedCard] { cards.filter { mineIDs.contains($0.id) } }
    private var fresh: [SharedCard] { cards.filter { !mineIDs.contains($0.id) } }
    private var shown: [SharedCard] { switch filter { case .all: cards; case .common: common; case .new: fresh } }
    private var hasProgress: Bool { share.level == .progress }
    private var groups: [(title: String, cards: [SharedCard])] {
        var order: [String] = []
        var map: [String: [SharedCard]] = [:]
        for c in shown.sorted(by: { ($0.start ?? .max, $0.id) < ($1.start ?? .max, $1.id) }) {
            let k = "\(c.bookName) \(c.chapter)"; if map[k] == nil { order.append(k) }; map[k, default: []].append(c)
        }
        return order.map { ($0, map[$0]!) }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("\(share.ownerName)’s \(share.level.noun)").font(.verse(30, relativeTo: .title)).foregroundStyle(Theme.ink)
                    Text(share.level == .week ? "Week of \(Schedule.format(Schedule.monday(of: share.snapshot.day)))" : "Shared \(Schedule.format(share.snapshot.day))")
                        .font(.footnote).foregroundStyle(Theme.ink2)
                    HStack(spacing: 10) {
                        tile(.all, cards.count, "\(Set(cards.map(\.bookName)).count) books")
                        tile(.common, common.count, "In both boxes")
                        tile(.new, fresh.count, "To discover")
                    }
                    if !common.isEmpty {
                        Button("Practice together") { practicing = true }.buttonStyle(PrimaryButtonStyle())
                    }
                    if !fresh.isEmpty {
                        HStack {
                            Text(picked.isEmpty ? "Tap verses, or a chapter's menu, to choose what to bring into your box." : "\(picked.count) chosen")
                                .font(.footnote).foregroundStyle(Theme.ink2)
                            Spacer()
                            Button(picked.count == fresh.count ? "Clear" : "Choose all \(fresh.count) new") {
                                picked = picked.count == fresh.count ? [] : Set(fresh.map(\.id))
                            }.font(.footnote.weight(.semibold)).frame(minHeight: 44)
                        }
                    }
                    if let added { Text(added).font(.footnote.weight(.semibold)).foregroundStyle(Theme.ok) }
                    ForEach(groups, id: \.title) { group in
                        HStack {
                            Text(group.title).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                            Spacer()
                            let open = group.cards.filter { !mineIDs.contains($0.id) }
                            if !open.isEmpty {
                                Button(open.allSatisfy { picked.contains($0.id) } ? "Unchoose chapter" : "Choose chapter (\(open.count))") {
                                    if open.allSatisfy({ picked.contains($0.id) }) { picked.subtract(open.map(\.id)) } else { picked.formUnion(open.map(\.id)) }
                                }.font(.caption.weight(.semibold)).frame(minHeight: 44)
                            }
                        }
                        .padding(.top, 6)
                        ForEach(group.cards) { card in row(card) }
                    }
                    if shown.isEmpty { Text("Nothing here yet.").foregroundStyle(Theme.ink2) }
                }
                .padding(18)
            }
            .background(Theme.bg)
            .safeAreaInset(edge: .bottom) {
                if !picked.isEmpty {
                    Button("Add \(picked.count) \(picked.count == 1 ? "verse" : "verses") to my box…") { choosing = true }
                        .buttonStyle(PrimaryButtonStyle()).padding(.horizontal, 18).padding(.vertical, 10).background(.regularMaterial)
                }
            }
            .sheet(isPresented: $choosing) {
                ImportShareSheet(owner: share.ownerName, cards: cards.filter { picked.contains($0.id) }, hasPlan: cards.contains { $0.start != nil }) { n in
                    added = "Added \(n) \(n == 1 ? "verse" : "verses") to your box."; picked = []
                }
            }
            .navigationTitle("").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .sheet(isPresented: $practicing) { PracticeTogetherView(name: share.ownerName, cards: common) }
        }
    }

    private func tile(_ f: Filter, _ n: Int, _ caption: String) -> some View {
        Button { filter = f } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(f.rawValue).font(.caption.weight(.semibold)).foregroundStyle(Theme.ink2)
                Text("\(n)").font(.verse(34)).foregroundStyle(Theme.ink)
                Text(caption).font(.caption2).foregroundStyle(Theme.ink2)
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(12)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(filter == f ? Theme.accent : Theme.line, lineWidth: filter == f ? 2 : 1))
        }
        .buttonStyle(.plain).accessibilityAddTraits(filter == f ? .isSelected : [])
    }

    private func row(_ card: SharedCard) -> some View {
        let mine = mineIDs.contains(card.id), on = picked.contains(card.id)
        return Button { if !mine { if on { picked.remove(card.id) } else { picked.insert(card.id) } } } label: {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: mine ? "checkmark.circle.fill" : on ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(mine ? Theme.ok : on ? Theme.accent : Theme.ink2).font(.title3).frame(width: 28)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(card.ref) · \(card.edition)\(mine ? " · in your box" : "")").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
                    Text(card.text).font(.verse(18)).foregroundStyle(Theme.ink).multilineTextAlignment(.leading)
                    if let start = card.start {
                        let studies = card.studies?.count
                        Text((hasProgress ? "Started " : "Planned for ") + Schedule.format(start) + (studies.map { " · \($0) study days" } ?? ""))
                            .font(.caption).foregroundStyle(Theme.ink2)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
            .background(on ? Theme.paper(.honey).opacity(0.6) : .clear, in: RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain).disabled(mine)
        .accessibilityAddTraits(on ? .isSelected : [])
        .overlay(alignment: .top) { Divider() }
    }
}

/// How the chosen verses should be scheduled in your box.
struct ImportShareSheet: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    let owner: String
    let cards: [SharedCard]
    let hasPlan: Bool
    var done: (Int) -> Void
    private enum Mode: String, CaseIterable, Identifiable {
        case spacing = "Same plan, starting on a day I pick", theirs = "Same dates as they have", perDay = "One a day, in their order"
        var id: String { rawValue }
    }
    @State private var mode: Mode = .spacing
    @State private var start = Schedule.date(Schedule.calendarDay())

    private var starts: [Int] { cards.compactMap(\.start) }
    private var usable: [Mode] { hasPlan && !starts.isEmpty ? Mode.allCases : [.perDay] }
    private var dayInt: Int { Int(start.timeIntervalSince1970 / 86_400) }

    var body: some View {
        NavigationStack {
            Form {
                Section("\(cards.count) \(cards.count == 1 ? "verse" : "verses") from \(owner)") {
                    if !(hasPlan && !starts.isEmpty) {
                        Text("\(owner) shared the verses without a plan, so they are filed one a day.").font(.footnote).foregroundStyle(.secondary)
                    }
                    Picker("Schedule", selection: $mode) { ForEach(usable) { Text($0.rawValue).tag($0) } }.pickerStyle(.inline).labelsHidden()
                    if mode != .theirs {
                        DatePicker(mode == .perDay ? "First verse on" : "Their first day becomes", selection: $start, displayedComponents: .date)
                            .environment(\.timeZone, TimeZone(secondsFromGMT: 0)!)
                    }
                    Text(explain).font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Add to my box").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Add") { add() } }
            }
            .onAppear { if !usable.contains(mode) { mode = usable[0] } }
        }
        .presentationDetents([.medium, .large])
    }

    private var explain: String {
        switch mode {
        case .spacing:
            let span = (starts.max() ?? 0) - (starts.min() ?? 0)
            return "Keeps the gaps between their start days (\(span + 1) days from first to last) and begins on the day you pick."
        case .theirs:
            let past = starts.filter { $0 < model.day }.count
            return past > 0 ? "\(past) of these started before today, so they join partway through their schedule." : "Each verse starts on the day \(owner) planned."
        case .perDay: return "Ignores their dates. Each verse takes the next free day."
        }
    }

    private func add() {
        let how: AppModel.ShareImport
        switch mode { case .spacing: how = .sameSpacing(from: dayInt); case .theirs: how = .theirDates; case .perDay: how = .perDay(from: dayInt) }
        let n = model.addShared(cards, from: owner, how: how).count
        done(n); dismiss()
    }
}

/// Take turns reciting the verses both boxes share.
struct PracticeTogetherView: View {
    @Environment(\.dismiss) private var dismiss
    let name: String
    let cards: [SharedCard]
    @State private var at = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                let card = cards[at]
                Text("\(at % 2 == 0 ? "You read first" : "\(name) reads first"). Then swap. \(at + 1) of \(cards.count).")
                    .font(.subheadline).padding(10).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.surface2, in: RoundedRectangle(cornerRadius: 10))
                PaperCard(stock: .cream, minHeight: 360) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("\(card.ref) \(card.edition)").font(.verse(28)).foregroundStyle(Theme.cardInk).padding(.trailing, 36)
                        Divider()
                    }
                    FitVerse(text: card.text, height: 300).padding(.vertical, 10)
                    Text(name).font(.system(.title3, design: .serif).italic()).foregroundStyle(Color(hex: 0x514675)).frame(maxWidth: .infinity, alignment: .trailing)
                }
                .gesture(DragGesture(minimumDistance: 30).onEnded { v in
                    if v.translation.width < -50 { at = (at + 1) % cards.count } else if v.translation.width > 50 { at = (at - 1 + cards.count) % cards.count }
                })
                Button("Next verse →") { at = (at + 1) % cards.count }.buttonStyle(PrimaryButtonStyle())
                Spacer()
            }
            .padding(18).background(Theme.bg)
            .navigationTitle("Practice with \(name)").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}
