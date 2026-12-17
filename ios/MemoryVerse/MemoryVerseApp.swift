import SwiftUI

@main
struct MemoryVerseApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        WindowGroup {
            Group {
                if ProcessInfo.processInfo.arguments.contains("-widgetGallery") { WidgetGallery() } else { RootView() }
            }
                .environmentObject(model)
                .task {
                    // Debug hook: runs the widget's Done button logic without a widget.
                    if ProcessInfo.processInfo.arguments.contains("-testIntent"), let card = model.profile.currentCard(on: model.day) {
                        var intent = CountCardIntent(); intent.cardID = card.id
                        _ = try? await intent.perform()
                        model.refresh()
                    }
                    if ProcessInfo.processInfo.arguments.contains("-sampleData") && model.cards.isEmpty { await model.loadSampleHistory() }
                    if let tab = ProcessInfo.processInfo.arguments.firstIndex(of: "-tab").flatMap({ i in ProcessInfo.processInfo.arguments[safe: i + 1] }),
                       let t = AppTab(rawValue: tab) { model.tab = t }
                }
        }
    }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}
