import SwiftUI
import WidgetKit

/// Preview of every widget layout, launched with `-widgetGallery` (handy for screenshots).
struct WidgetGallery: View {
    var body: some View {
        let entry = HandProvider.entry()
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                label("Small: Today’s verse and Hand progress")
                HStack(spacing: 16) {
                    TodayVerseView(forcedFamily: .systemSmall, entry: entry, gallery: true).frame(width: 158, height: 158)
                    HandProgressView(forcedFamily: .systemSmall, entry: entry, gallery: true).frame(width: 158, height: 158)
                }
                label("Medium")
                TodayVerseView(forcedFamily: .systemMedium, entry: entry, gallery: true).frame(width: 338, height: 158)
                label("Large")
                TodayVerseView(forcedFamily: .systemLarge, entry: entry, gallery: true).frame(width: 338, height: 354)
                label("Lock Screen: rectangular, circular, inline")
                VStack(alignment: .leading, spacing: 10) {
                    TodayVerseView(forcedFamily: .accessoryRectangular, entry: entry, gallery: true).frame(width: 172, height: 76)
                        .foregroundStyle(.white).background(.black, in: RoundedRectangle(cornerRadius: 14))
                    HandProgressView(forcedFamily: .accessoryCircular, entry: entry, gallery: true).frame(width: 76, height: 76)
                        .foregroundStyle(.white).background(.black, in: Circle())
                    TodayVerseView(forcedFamily: .accessoryInline, entry: entry, gallery: true)
                        .foregroundStyle(.white).padding(8).background(.black, in: Capsule())
                }
            }
            .padding()
        }
        .background(Color(.systemGray5))
    }

    private func label(_ text: String) -> some View { Text(text).font(.caption).foregroundStyle(.secondary) }
}
