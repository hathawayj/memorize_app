import WidgetKit
import SwiftUI
import AppIntents

@main
struct MemoryVerseWidgets: WidgetBundle {
    var body: some Widget {
        TodayVerseWidget()
        HandProgressWidget()
    }
}

struct TodayVerseWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "TodayVerse", provider: HandProvider()) { entry in
            TodayVerseView(entry: entry)
        }
        .configurationDisplayName("Today’s verse")
        .description("The card in your hand. Tap Done to count it and move to the next.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryInline])
    }
}

struct HandProgressWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "HandProgress", provider: HandProvider()) { entry in
            HandProgressView(entry: entry)
        }
        .configurationDisplayName("Hand progress")
        .description("How much of today’s hand you have practiced.")
        .supportedFamilies([.systemSmall, .accessoryCircular])
    }
}

