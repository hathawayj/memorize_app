import SwiftUI

struct SharedDetailView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    let share: ReceivedShare
    @State private var filter = Filter.all
    @State private var practicing = false
    @State private var added: String?
    enum Filter: String, CaseIterable { case all = "All verses", common = "In common", new = "New to me" }

    private var mineIDs: Set<String> { Set(model.cards.map(\.id)) }
    private var cards: [SharedCard] { share.snapshot.cards }
    private var common: [SharedCard] { cards.filter { mineIDs.contains($0.id) } }
    private var fresh: [SharedCard] { cards.filter { !mineIDs.contains($0.id) } }
    private var shown: [SharedCard] { switch filter { case .all: cards; case .common: common; case .new: fresh } }
    private var hasProgress: Bool { share.level == .progress }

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
                        Button(added ?? "Add \(fresh.count) new \(fresh.count == 1 ? "verse" : "verses") to my box") {
                            model.addShared(fresh); added = "Added to your box, one per day"
                        }
                        .buttonStyle(SecondaryButtonStyle()).disabled(added != nil)
                    }
                    ForEach(shown) { card in row(card) }
                    if shown.isEmpty { Text("Nothing here yet.").foregroundStyle(Theme.ink2) }
                }
                .padding(18)
            }
            .background(Theme.bg)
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
        VStack(alignment: .leading, spacing: 4) {
            Text("\(card.ref) · \(card.edition)").font(.subheadline.weight(.semibold)).foregroundStyle(Theme.ink)
            Text(card.text).font(.verse(18)).foregroundStyle(Theme.ink)
            if hasProgress, let studies = card.studies, let start = card.start {
                Text("Started \(Schedule.format(start)) · \(studies.count) study days").font(.caption).foregroundStyle(Theme.ink2)
            }
        }
        .padding(.vertical, 8).frame(maxWidth: .infinity, alignment: .leading)
        .overlay(alignment: .top) { Divider() }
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
