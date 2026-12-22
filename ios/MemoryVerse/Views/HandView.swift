import SwiftUI

enum VerseText {
    /// Blanks hide every nth word, Initials keep the first letter. Recall hides the verse until revealed.
    static func transform(_ text: String, mode: Int, blankStep: Int, revealed: Bool) -> String {
        if mode == 3 && !revealed { return "Recite the verse from memory." }
        if revealed || mode == 0 { return text }
        let regex = try! NSRegularExpression(pattern: "[\\p{L}\\p{M}\\p{N}]+")
        let ns = text as NSString
        var out = "", last = 0, count = 0
        for m in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            out += ns.substring(with: NSRange(location: last, length: m.range.location - last))
            let word = ns.substring(with: m.range)
            if mode == 1 { count += 1; out += count % blankStep == 0 ? "＿＿" : word }
            else { out += String(word.prefix(1)) }
            last = m.range.location + m.range.length
        }
        return out + ns.substring(from: last)
    }
}

struct HandView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var mode = 0
    @State private var revealed = false
    @State private var blankStep = 3
    @State private var round = 1
    @State private var seconds = 0
    @State private var dragOffset: CGFloat = 0
    @State private var showQuiz = false
    private let tick = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var due: [Card] { model.hand }
    private var current: Card? { due.isEmpty ? nil : due[model.handIndex] }
    private var complete: Bool { !due.isEmpty && due.allSatisfy { $0.studied(on: model.day) } }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                HStack {
                    Spacer()
                    Button { showQuiz = true } label: { Label("Quiz me", systemImage: "questionmark.circle").font(.subheadline.weight(.semibold)).frame(minHeight: 44) }
                        .accessibilityHint("Test yourself on verses you have studied")
                }
                if let card = current { practice(card) } else { empty }
            }
            .padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 30)
        }
        .background(Theme.bg)
        .onReceive(tick) { _ in
            guard model.tab == .hand, !showQuiz, scenePhase == .active, let card = current, !card.studied(on: model.day) else { return }
            seconds += 1
            if seconds >= 10 { seconds = 0; model.countReview(card) }
        }
        .onChange(of: current?.id) { _, _ in seconds = 0; revealed = false }
        .sheet(isPresented: $showQuiz) {
            NavigationStack {
                QuizView().navigationTitle("Quiz me").navigationBarTitleDisplayMode(.inline)
                    .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { showQuiz = false } } }
            }.environmentObject(model)
        }
    }

    @ViewBuilder private func practice(_ card: Card) -> some View {
        let studied = card.studied(on: model.day)
        PaperCard(stock: card.stock, minHeight: 400) {
            CardHeading(card: card)
            FitVerse(text: VerseText.transform(card.text, mode: mode, blankStep: blankStep, revealed: revealed), height: 320)
                .padding(.vertical, 10)
                .accessibilityLabel(mode == 3 && !revealed ? "Recite the verse from memory" : card.text)
            if mode > 0 {
                HStack {
                    PillButton(title: revealed ? "Hide again" : "Reveal verse") { revealed.toggle() }
                    if mode == 1 {
                        PillButton(title: "Blanks: \(stepLabel)") { blankStep = blankStep == 1 ? 3 : blankStep - 1 }
                    }
                }
                .padding(.bottom, 8)
            }
            if studied {
                Label("Counted today", systemImage: "checkmark.circle.fill")
                    .font(.caption.weight(.semibold)).foregroundStyle(Theme.ok).padding(.bottom, 6)
            }
            Divider().overlay(Theme.edge(card.stock))
            HStack {
                Text("Added \(Schedule.format(card.start))")
                Spacer()
                Text("Studied \(card.studies.count) \(card.studies.count == 1 ? "time" : "times")")
            }
            .font(.caption).foregroundStyle(Theme.cardInk2).padding(.vertical, 8)
            TrackingStrip(card: card)
            Text("Card \(model.handIndex + 1) of \(due.count)").font(.caption2.weight(.semibold)).monospacedDigit()
                .foregroundStyle(Theme.cardInk2).frame(maxWidth: .infinity, alignment: .trailing).padding(.top, 8)
        }
        .offset(x: dragOffset)
        .gesture(
            DragGesture(minimumDistance: 24)
                .onChanged { dragOffset = $0.translation.width / 4 }
                .onEnded { value in
                    withAnimation(.spring(duration: 0.25)) { dragOffset = 0 }
                    if value.translation.width < -50 { move(1) }
                    else if value.translation.width > 50 { move(-1) }
                }
        )
        .accessibilityAction(named: "Next card") { move(1) }
        .accessibilityAction(named: "Previous card") { move(-1) }

        Segmented(options: ["Read", "Blanks", "Initials", "Recall"], selection: Binding(get: { mode }, set: { mode = $0; revealed = false }))

        if mode == 3 && revealed { rateRow(card) }

        Button {
            model.countReview(card)
            move(1, counted: true)
        } label: {
            Text(studied ? (due.count > 1 && model.handIndex == due.count - 1 ? "Go around again ↻" : "Next card →") : "Done · count it")
        }
        .buttonStyle(PrimaryButtonStyle())

        if complete {
            VStack(alignment: .leading, spacing: 2) {
                Text("Today’s hand is complete.").font(.headline)
                Text(completeNote).font(.subheadline).foregroundStyle(Theme.ink2)
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(16)
            .background(Theme.ok.opacity(0.14), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Theme.ok.opacity(0.4)))
        }
        VStack(spacing: 4) {
            Text(progress).font(.subheadline.weight(.semibold)).monospacedDigit()
            Text("Swipe the card to turn. Reading for 10 seconds records a review.").font(.footnote).foregroundStyle(Theme.ink2)
        }
        .multilineTextAlignment(.center)
    }

    private var stepLabel: String { blankStep == 1 ? "every word" : "every \(blankStep)\(blankStep == 2 ? "nd" : "rd") word" }

    private var progress: String {
        let done = due.filter { $0.studied(on: model.day) }.count
        let base = complete ? "Today’s hand complete · \(done) reviewed" : "\(done) of \(due.count) reviewed today"
        return round > 1 ? base + " · Round \(round)" : base
    }

    private var completeNote: String {
        let next = model.profile.nextHandDay(after: model.day).map { "Next hand: \(Schedule.format($0)). " } ?? "Add more verses in the Library whenever you like. "
        return next + "Keep going: swipe past the last card to go around again."
    }

    private func move(_ delta: Int, counted: Bool = false) {
        guard due.count > 1 else { return }
        if delta > 0 && model.handIndex == due.count - 1 { round += 1 }
        model.setHandIndex((model.handIndex + delta + due.count) % due.count)
        revealed = false
    }

    private func rateRow(_ card: Card) -> some View {
        let picked = card.ratings[String(model.day)]
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("How did it go?").font(.subheadline).foregroundStyle(Theme.ink2)
                Spacer()
                ForEach(["Got it", "Needs work"], id: \.self) { value in
                    Button(value) { model.rate(card, value) }
                        .font(.subheadline.weight(.semibold)).padding(.horizontal, 16).frame(minHeight: 40)
                        .foregroundStyle(picked == value ? Theme.onAccent : Theme.ink)
                        .background(picked == value ? Theme.accent : Theme.surface, in: Capsule())
                        .overlay(Capsule().stroke(Theme.line))
                        .accessibilityAddTraits(picked == value ? .isSelected : [])
                }
            }
            if picked == "Needs work" { Text("Marked. This card will return in tomorrow’s hand.").font(.footnote).foregroundStyle(Theme.ink2) }
        }
    }

    @ViewBuilder private var empty: some View {
        if model.cards.isEmpty {
            WelcomePanel(title: "Learn one verse a day") {
                ForEach(Array([
                    "Pick a verse, or a whole chapter, in the Library. One new verse is filed each day.",
                    "Practice it daily for a week, weekly for a month, then monthly for as long as you like.",
                    "Your hand holds only the cards due today. Reading one for 10 seconds counts it."].enumerated()), id: \.offset) { i, line in
                    HStack(alignment: .top, spacing: 12) {
                        Text("\(i + 1)").font(.footnote.weight(.bold)).frame(width: 28, height: 28)
                            .foregroundStyle(Theme.onAccent).background(Theme.accent, in: Circle())
                        Text(line).foregroundStyle(Theme.ink)
                    }
                }
                Button("Start with Psalms 23:1") { Task { await startSuggested() } }.buttonStyle(PrimaryButtonStyle())
                Button("Choose from the Library") { model.tab = .library }.buttonStyle(SecondaryButtonStyle())
            }
        } else {
            WelcomePanel(title: "All caught up") {
                Text("No cards are due today." + (model.profile.nextHandDay(after: model.day).map { " Your next hand is on \(Schedule.format($0))." } ?? ""))
                    .foregroundStyle(Theme.ink2)
                Button("Add verses in the Library") { model.tab = .library }.buttonStyle(PrimaryButtonStyle())
                Button("Browse my box") { model.tab = .box }.buttonStyle(SecondaryButtonStyle())
            }
        }
    }

    private func startSuggested() async {
        guard let pack = await model.packs.load(PackLibrary.ids[0]),
              let book = pack.books.first(where: { $0.code == "PSA" }),
              let verse = book.verses.first(where: { $0.chapter == 23 && $0.number == 1 }) else { return }
        _ = model.add([(pack, book, verse)], source: "Suggested first verse")
    }
}
