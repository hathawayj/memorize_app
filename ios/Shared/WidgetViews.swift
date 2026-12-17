import WidgetKit
import SwiftUI
import AppIntents


extension View {
    /// Real widgets use the system container background. The in-app gallery draws a rounded tile instead.
    @ViewBuilder func widgetBackground<B: View>(_ background: B, gallery: Bool) -> some View {
        if gallery {
            self.padding(16).background(background).clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        } else {
            self.containerBackground(for: .widget) { background }
        }
    }
}

// MARK: Data

struct HandEntry: TimelineEntry {
    let date: Date
    let card: Card?
    let reviewed: Int
    let total: Int
    let nextHand: Int?
    let day: Int
    var complete: Bool { total > 0 && reviewed == total }
}

struct HandProvider: TimelineProvider {
    func placeholder(in context: Context) -> HandEntry { Self.sample }

    func getSnapshot(in context: Context, completion: @escaping (HandEntry) -> Void) {
        completion(context.isPreview ? Self.sample : Self.entry())
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<HandEntry>) -> Void) {
        // One entry now; the app and the Done button reload it. Refresh again at local midnight.
        let midnight = Calendar.current.startOfDay(for: Date()).addingTimeInterval(86_400 + 5)
        completion(Timeline(entries: [Self.entry()], policy: .after(midnight)))
    }

    static func entry(now: Date = Date()) -> HandEntry {
        let state = Persistence.load()
        let day = Schedule.calendarDay(now)
        let profile = state.active
        return HandEntry(date: now, card: profile.currentCard(on: day), reviewed: profile.reviewedCount(on: day),
                         total: profile.hand(on: day).count, nextHand: profile.nextHandDay(after: day), day: day)
    }

    static let sample = HandEntry(
        date: Date(),
        card: Card(id: "sample", ref: "Psalms 23:1", bookName: "Psalms", chapter: 23, number: 1, edition: "KJV",
                   text: "The LORD is my shepherd; I shall not want.", start: 0, studies: [1, 2, 3]),
        reviewed: 3, total: 7, nextHand: nil, day: 10)
}

struct TodayVerseView: View {
    @Environment(\.widgetFamily) private var envFamily
    var forcedFamily: WidgetFamily?
    private var family: WidgetFamily { forcedFamily ?? envFamily }
    let entry: HandEntry
    var gallery = false

    var body: some View {
        switch family {
        case .accessoryInline: inline
        case .accessoryRectangular: rectangular
        default: home
        }
    }

    private var stock: Stock { entry.card?.stock ?? .ivory }

    private var inline: some View {
        Group {
            if let card = entry.card { Text("\(card.ref) · \(entry.reviewed)/\(entry.total)") } else { Text("MemoryVerse · all caught up") }
        }
    }

    private var rectangular: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let card = entry.card {
                Text(card.ref).font(.headline).widgetAccentable()
                Text(card.text).font(.caption).lineLimit(3)
                Text("\(entry.reviewed) of \(entry.total) today").font(.caption2).foregroundStyle(.secondary)
            } else {
                Text("All caught up").font(.headline).widgetAccentable()
                Text("No cards are due today.").font(.caption)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .widgetURL(URL(string: "memoryverse://hand"))
        .widgetBackground(Color.clear, gallery: gallery)
    }

    @ViewBuilder private var home: some View {
        Group {
            if let card = entry.card { verse(card) } else { empty }
        }
        .widgetURL(URL(string: "memoryverse://hand"))
        .widgetBackground(ZStack(alignment: .topTrailing) {
            Theme.paper(stock)
            Ribbon().fill(Theme.band).frame(width: 14, height: 30).padding(.trailing, 16)
        }, gallery: gallery)
    }

    private func verse(_ card: Card) -> some View {
        let big = family == .systemLarge
        return VStack(alignment: .leading, spacing: family == .systemMedium ? 4 : 6) {
            Text(card.ref).font(.custom("SortsMillGoudy-Regular", size: family == .systemSmall ? 18 : family == .systemMedium ? 20 : 24))
                .foregroundStyle(Theme.cardInk).lineLimit(1).minimumScaleFactor(0.7).padding(.trailing, 22)
            Rectangle().fill(Theme.edge(card.stock)).frame(height: 1)
            Text(card.text)
                .font(.custom("SortsMillGoudy-Regular", size: family == .systemSmall ? 15 : big ? 24 : 16))
                .foregroundStyle(Theme.cardInk)
                .lineLimit(family == .systemSmall ? 5 : big ? 11 : 3).minimumScaleFactor(0.75)
            Spacer(minLength: 0)
            if family != .systemSmall {
                HStack {
                    Text(entry.complete ? "Hand complete ✓" : "\(entry.reviewed) of \(entry.total) today")
                        .font(.caption.weight(.semibold)).foregroundStyle(Theme.cardInk2)
                    Spacer()
                    Button(intent: CountCardIntent(cardID: card.id)) {
                        Label(card.studied(on: entry.day) ? "Next" : "Done", systemImage: card.studied(on: entry.day) ? "arrow.right" : "checkmark")
                            .font(.caption.weight(.bold)).padding(.horizontal, 12).padding(.vertical, 7)
                            .foregroundStyle(Theme.onAccent).background(Theme.indigo, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            } else {
                Text("\(entry.reviewed)/\(entry.total) today").font(.caption2.weight(.semibold)).foregroundStyle(Theme.cardInk2)
            }
        }
    }

    private var empty: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(entry.total == 0 && entry.nextHand == nil ? "Start your box" : "All caught up")
                .font(.custom("SortsMillGoudy-Regular", size: 22)).foregroundStyle(Theme.cardInk)
            Text(entry.nextHand.map { "Next hand: \(Schedule.format($0))" } ?? "Open MemoryVerse to add a verse.")
                .font(.footnote).foregroundStyle(Theme.cardInk2)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}


struct HandProgressView: View {
    @Environment(\.widgetFamily) private var envFamily
    var forcedFamily: WidgetFamily?
    private var family: WidgetFamily { forcedFamily ?? envFamily }
    let entry: HandEntry
    var gallery = false

    private var fraction: Double { entry.total == 0 ? 0 : Double(entry.reviewed) / Double(entry.total) }

    var body: some View {
        Group {
            if family == .accessoryCircular { circular } else { small }
        }
        .widgetURL(URL(string: "memoryverse://hand"))
    }

    private var circular: some View {
        Gauge(value: fraction) {
            Text("Hand")
        } currentValueLabel: {
            Text(entry.total == 0 ? "–" : "\(entry.reviewed)").monospacedDigit()
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .widgetBackground(Color.clear, gallery: gallery)
    }

    private var small: some View {
        VStack(spacing: 8) {
            ZStack {
                Circle().stroke(.white.opacity(0.2), lineWidth: 9)
                Circle().trim(from: 0, to: fraction).stroke(Theme.band, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 0) {
                    Text(entry.total == 0 ? "–" : "\(entry.reviewed)").font(.system(size: 32, weight: .medium, design: .serif)).monospacedDigit()
                    Text(entry.total == 0 ? "no hand" : "of \(entry.total)").font(.caption2)
                }
                .foregroundStyle(Color(hex: 0xFAF8ED))
            }
            .frame(width: 84, height: 84)
            Text(entry.complete ? "Hand complete ✓" : entry.total == 0 ? "Nothing due" : "reviewed today")
                .font(.caption2.weight(.semibold)).foregroundStyle(Color(hex: 0xD8C598))
        }
        .widgetBackground(Theme.indigo, gallery: gallery)
    }
}
