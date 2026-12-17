import AppIntents

/// The widget's Done button: counts the card on screen and shows the next one.
struct CountCardIntent: AppIntent {
    static var title: LocalizedStringResource = "Count this card"
    static var isDiscoverable = false

    @Parameter(title: "Card") var cardID: String

    init() {}
    init(cardID: String) { self.cardID = cardID }

    func perform() async throws -> some IntentResult {
        let day = Schedule.calendarDay()
        Persistence.update { $0.countReview(cardID: cardID, day: day, advance: true) }
        return .result()
    }
}
