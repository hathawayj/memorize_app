import Foundation

extension GameKind {
    /// The key rules, shown on the TV before the group picks a game.
    var rules: [String] {
        switch self {
        case .blankOut: ["A word, sometimes two, disappears from the verse.", "Type it, or tap it on your phone.", "Meaningful words go first. Little words like “the” are rare."]
        case .beatClock: ["Sixty seconds on the clock.", "Fill in as many missing words as you can.", "Every right answer scores, and a miss just moves you on."]
        case .lastWord: ["The verse goes around the table, one word each.", "Miss your word or run out of time and you're out.", "Last one standing wins."]
        case .jumble: ["One word in the verse has its letters mixed up.", "Unscramble it and type it, or tap the right one.", "Fastest correct answer scores most."]
        case .scramble: ["The verse is cut into pieces and shuffled.", "Tap the pieces in the right order.", "Younger players get fewer, bigger pieces."]
        case .wordScramble: ["Every word is its own tile.", "Tap the words back into order, a few at a time.", "Each round moves further into the verse."]
        case .chain: ["The verse is split into parts, one for each turn.", "Say your part out loud, then pass it on.", "Everyone says it together at the end."]
        case .bracket: ["Your picked verses face off two at a time.", "Everyone votes for the one they like more.", "Winners advance until one verse is the family favorite."]
        case .whereIsIt: ["A verse appears with no reference.", "Choose where it comes from.", "Everyone answers on their own phone."]
        case .archaic: ["A word from the King James Bible appears.", "Write a believable fake meaning.", "Then vote for the real one. Fooling people scores."]
        case .fakeFact: ["A scripture question appears with a blank.", "Write a fake answer that sounds true.", "Vote for the real answer. Fooling people scores."]
        case .ark: ["Everyone answers the same questions.", "Three wrong answers and you're swept away.", "Last one aboard the ark wins."]
        case .discuss: ["A question about the verse, with no points.", "One person answers first, then everyone shares.", "A good way to end the night."]
        case .fakeVerse: ["Part of a verse is blanked out.", "Write a fake phrase that could be real.", "Vote for the real one. Every fooled friend scores."]
        case .remix: ["You get a verse and a voice, like a movie trailer or a weather report.", "Write the verse that way.", "Everyone votes for the best. You can't vote for yourself."]
        case .quip: ["A funny scripture prompt appears.", "Write the best answer, kindly.", "Everyone votes. You can't vote for yourself."]
        case .findFaker: ["Everyone sees the verse except one person, the faker.", "Each person types one word. The faker has to blend in.", "Vote who the faker is. If they're caught, they get one chance to guess the verse."]
        case .drawVerse: ["Everyone gets a verse to draw, with no letters or words.", "Then each drawing appears on the TV.", "Guess which verse it is. Good drawers and good guessers both score."]
        case .coverMe: ["You're in teams, and every player is missing a word.", "Your phone shows the word your teammate can't see. Tell them, without just saying where it goes.", "Fill in your own blank."]
        case .duel: ["Two players race to rebuild the verse.", "The winner stays on and takes the next challenger.", "Everyone else cheers and watches."]
        case .noSay: ["One person gets a verse and writes a clue.", "The clue can't use the verse's main words.", "Everyone else guesses which verse it is."]
        case .talk: ["Give a one-minute talk on a verse.", "Surprise slides pop up on the TV while you speak.", "Everyone rates your talk from one to three stars."]
        case .sayIt: ["One person at a time says the verse from memory.", "A grown-up taps how it went.", "Hints get lighter for readers."]
        }
    }

    /// Players and time, for the card on the TV.
    var facts: String {
        let people: String
        switch minPlayers { case 1: people = "1–8 players"; default: people = "\(minPlayers)–8 players" }
        let time: String
        switch self {
        case .beatClock, .jumble, .blankOut, .scramble, .wordScramble, .whereIsIt, .chain, .sayIt: time = "about 3 minutes"
        case .discuss, .quip, .archaic, .fakeFact, .findFaker, .noSay, .bracket, .ark: time = "about 5 minutes"
        case .lastWord, .fakeVerse, .remix, .coverMe, .duel, .drawVerse, .talk: time = "about 7 minutes"
        }
        return "\(people) · \(time)"
    }
}

extension GameKind {
    var isWriteGame: Bool { switch self { case .fakeVerse, .remix, .quip, .archaic, .fakeFact: true; default: false } }
    var isMore: Bool { switch self { case .jumble, .findFaker, .drawVerse, .noSay, .ark, .bracket, .talk, .quip, .archaic, .fakeFact: true; default: false } }
}
