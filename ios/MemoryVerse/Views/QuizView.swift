import SwiftUI

struct QuizView: View {
    @EnvironmentObject var model: AppModel
    @State private var deck: [Card] = []
    @State private var at = 0
    @State private var stage = Stage.prompt
    enum Stage { case prompt, hint, revealed }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                if deck.isEmpty {
                    WelcomePanel(title: "Quiz yourself") {
                        Text("Practice a verse in Hand first. Verses you have reviewed appear here, with the ones that need work first.")
                            .foregroundStyle(Theme.ink2)
                        Button("Open hand") { model.tab = .hand }.buttonStyle(PrimaryButtonStyle())
                    }
                } else { quiz(deck[at]) }
            }
            .padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 30)
        }
        .background(Theme.bg)
        .onAppear { if deck.isEmpty { shuffle() } }
        .onChange(of: model.tab) { _, tab in if tab == .quiz { shuffle() } }
    }

    private func quiz(_ card: Card) -> some View {
        let text: String = switch stage {
        case .revealed: card.text
        case .hint: (card.text.split(separator: " ").first.map(String.init) ?? "") + " …"
        case .prompt: "Recite this verse from memory."
        }
        return VStack(spacing: 14) {
            PaperCard(stock: card.stock, minHeight: 360) {
                CardHeading(card: card)
                ScrollView {
                    Text(text).font(.verse(stage == .revealed ? verseFontSize(for: card.text) : 28, relativeTo: .title2)).lineSpacing(0)
                        .foregroundStyle(Theme.cardInk).frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, 14)
                }
                .frame(minHeight: 150, maxHeight: 340)
                HStack {
                    if stage == .prompt { PillButton(title: "First word") { stage = .hint } }
                    if stage != .revealed { PillButton(title: "Reveal verse") { stage = .revealed } }
                    if at == deck.count - 1 { PillButton(title: "Shuffle again") { shuffle() } }
                }
                Spacer(minLength: 8)
                Text("Card \(at + 1) of \(deck.count)").font(.caption2.weight(.semibold)).monospacedDigit()
                    .foregroundStyle(Theme.cardInk2).frame(maxWidth: .infinity, alignment: .trailing)
            }
            .gesture(DragGesture(minimumDistance: 30).onEnded { v in
                if v.translation.width < -50, at < deck.count - 1 { at += 1; stage = .prompt }
                else if v.translation.width > 50, at > 0 { at -= 1; stage = .prompt }
            })
            if stage == .revealed {
                HStack {
                    Text("How did it go?").font(.subheadline).foregroundStyle(Theme.ink2)
                    Spacer()
                    ForEach(["Got it", "Needs work"], id: \.self) { value in
                        let picked = model.card(card.id)?.ratings[String(model.day)] == value
                        Button(value) { model.rate(card, value) }
                            .font(.subheadline.weight(.semibold)).padding(.horizontal, 16).frame(minHeight: 40)
                            .foregroundStyle(picked ? Theme.onAccent : Theme.ink)
                            .background(picked ? Theme.accent : Theme.surface, in: Capsule()).overlay(Capsule().stroke(Theme.line))
                    }
                }
            }
        }
    }

    private func shuffle() {
        deck = model.cards.filter { !$0.studies.isEmpty }.shuffled().sorted { ($0.lastRating == "Needs work" ? 1 : 0) > ($1.lastRating == "Needs work" ? 1 : 0) }
        at = 0; stage = .prompt
    }
}
