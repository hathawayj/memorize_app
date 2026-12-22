import Foundation

// The ten newer games: Letter Jumble, Find the Faker, Verse Quip, Archaic Words, Fake Fact, Draw the Verse,
// Say It Without Saying It, Ark Escape, Top Verse Bracket and Two-Minute Talk.
// They reuse the engine's board, screens, scores and the write-then-vote flow of Fake Verse.

extension GameEngine {
    // MARK: Content

    static let archaicBase: [(word: String, ref: String, meaning: String)] = [
        ("meet", "Matthew 3:8", "fitting, proper"), ("quick", "2 Timothy 4:1", "living, alive"), ("suffer", "Matthew 19:14", "allow, let"),
        ("prevent", "1 Thessalonians 4:15", "go before, come before"), ("conversation", "Philippians 1:27", "the way you live"), ("charity", "1 Corinthians 13:1", "love"),
        ("peculiar", "1 Peter 2:9", "treasured, belonging to God"), ("halt", "Matthew 18:8", "lame, unable to walk well"), ("wist", "Mark 9:6", "knew"),
        ("twain", "Matthew 19:5", "two"), ("fain", "Luke 15:16", "gladly, willingly"), ("anon", "Mark 1:30", "right away"), ("leasing", "Psalm 4:2", "lies, falsehood"),
        ("froward", "Proverbs 4:24", "stubborn, contrary"), ("mete", "Matthew 7:2", "measure out"), ("carriage", "Acts 21:15", "baggage, things carried"),
        ("usury", "Matthew 25:27", "interest on money"), ("sore", "Matthew 17:6", "very much"), ("corn", "John 12:24", "a grain, like wheat"), ("meat", "Genesis 1:29", "food"),
        ("hearken", "Isaiah 55:3", "listen carefully"), ("tarry", "Luke 24:49", "wait, stay"), ("raiment", "Matthew 6:25", "clothing"), ("verily", "John 3:3", "truly"),
        ("firmament", "Genesis 1:6", "the sky, the expanse above"), ("wherefore", "Matthew 14:31", "why"), ("begat", "Matthew 1:2", "was the father of"), ("wot", "Genesis 39:8", "knows"),
        ("ambassage", "Luke 14:32", "a group sent to ask for peace"), ("bowels", "Philippians 1:8", "tender feelings, compassion")]

    static let factBase: [(q: String, a: String, ref: String)] = [
        ("Noah's ark came to rest on the mountains of ____.", "Ararat", "Genesis 8:4"), ("The first man to be killed in the Bible was ____.", "Abel", "Genesis 4:8"),
        ("David defeated Goliath with a stone and a ____.", "sling", "1 Samuel 17:50"), ("Jesus turned water into wine at a wedding in ____.", "Cana", "John 2:1"),
        ("Daniel was thrown into a den of ____.", "lions", "Daniel 6:16"), ("Moses' brother and spokesman was ____.", "Aaron", "Exodus 4:14"),
        ("The shortest verse in the Bible says, “Jesus ____.”", "wept", "John 11:35"), ("Zacchaeus climbed a ____ tree to see Jesus.", "sycomore", "Luke 19:4"),
        ("Joseph was sold by his brothers for twenty pieces of ____.", "silver", "Genesis 37:28"), ("Samson's great strength was in his ____.", "hair", "Judges 16:17"),
        ("Jesus fed five thousand with five loaves and two small ____.", "fishes", "John 6:9"), ("Paul was struck blind on the road to ____.", "Damascus", "Acts 9:3"),
        ("The walls of ____ fell down after the people marched around them.", "Jericho", "Joshua 6:20"), ("Jesus was baptized in the river ____.", "Jordan", "Matthew 3:13"),
        ("David was the youngest son of ____.", "Jesse", "1 Samuel 16:11"), ("The disciple who doubted until he saw the wounds was ____.", "Thomas", "John 20:24"),
        ("Jonah was sent to preach to the great city of ____.", "Nineveh", "Jonah 1:2"), ("Lot's wife became a pillar of ____.", "salt", "Genesis 19:26"),
        ("Joseph's father gave him a coat of many ____.", "colours", "Genesis 37:3"), ("Esther became queen of ____.", "Persia", "Esther 2:17"),
        ("Nephi was commanded to build a ____.", "ship", "1 Nephi 17:8"), ("Alma the Younger was visited by an ____.", "angel", "Mosiah 27:11"),
        ("King Benjamin spoke to his people from a ____.", "tower", "Mosiah 2:7"), ("Moroni invites us to ask God in the name of ____.", "Christ", "Moroni 10:4"),
        ("Peter began to sink when he walked on the ____.", "water", "Matthew 14:30")]

    static let quipBase = [
        "What Noah said when the animals started arguing on the ark", "A text message Jonah sent from inside the fish", "What should be on David's resume after Goliath",
        "A five-star review of Daniel's night in the lions' den", "The first thing the burning bush said to Moses", "A new theme-park ride based on the Tower of Babel",
        "What Balaam's donkey would post online", "Instructions for building an ark, written by a toddler", "A headline in the Galilee Gazette about the loaves and fishes",
        "What Zacchaeus shouted from the tree", "The weather report for the Red Sea that morning", "What Samson's hairdresser said first",
        "A bad name for a sheep in Psalm 23", "What the walls of Jericho said right before they fell", "The title of Elijah's autobiography", "A good slogan for the armor of God"]

    static let slideBase = [
        "A very confused sheep", "Grandma's kitchen", "A mountain at sunrise", "Your first bike", "A lighthouse in a storm", "A surprise party", "Lost car keys",
        "A rainy day at the lake", "A giant pizza", "The last day of school", "A tiny boat", "A friendly dragon", "A snowman in July"]

    static let archaicMore: [(word: String, ref: String, meaning: String)] = [
        ("ensample", "Philippians 3:17", "an example to follow"), ("bewray", "Matthew 26:73", "give away, reveal"), ("wax", "Luke 2:40", "grow, become"),
        ("ado", "Mark 5:39", "fuss, commotion"), ("divers", "Mark 8:3", "several, various"), ("publican", "Matthew 9:10", "a tax collector"), ("scrip", "Matthew 10:10", "a traveler's bag"),
        ("laden", "Matthew 11:28", "loaded down, burdened"), ("chode", "Genesis 31:36", "argued, quarreled"), ("kine", "Genesis 41:2", "cows"), ("sod", "Genesis 25:29", "boiled"),
        ("pottage", "Genesis 25:29", "a thick stew"), ("lucre", "1 Timothy 3:3", "money, gain"), ("wherewithal", "Matthew 6:31", "with what"), ("damsel", "Mark 5:41", "a young girl"),
        ("wroth", "Genesis 4:5", "angry"), ("sojourn", "Genesis 12:10", "stay for a while"), ("tidings", "Luke 2:10", "news"), ("alway", "Matthew 28:20", "always"),
        ("ere", "John 4:49", "before"), ("peradventure", "Genesis 18:24", "perhaps"), ("whence", "John 3:8", "from where"), ("straightway", "Matthew 4:20", "right away"),
        ("nigh", "Psalm 34:18", "near"), ("descry", "Judges 1:23", "spy out"), ("sundry", "Hebrews 1:1", "various"), ("haply", "Acts 17:27", "perhaps"),
        ("reprobate", "Romans 1:28", "rejected, unfit"), ("concupiscence", "Romans 7:8", "strong desire, lust"), ("reins", "Psalm 7:9", "the inner feelings, the kidneys"),
        ("habergeon", "Nehemiah 4:16", "a coat of armor"), ("turtle", "Song of Solomon 2:12", "a turtledove"), ("bolled", "Exodus 9:31", "formed seed pods")]

    static let factMore: [(q: String, a: String, ref: String)] = [
        ("Adam and Eve lived in the garden of ____.", "Eden", "Genesis 2:8"), ("Cain killed his brother Abel in a ____.", "field", "Genesis 4:8"),
        ("Noah sent out a raven and then a ____ to find dry land.", "dove", "Genesis 8:8"), ("God promised Abraham descendants like the ____ of heaven.", "stars", "Genesis 15:5"),
        ("Jacob dreamed of a ladder that reached to ____.", "heaven", "Genesis 28:12"), ("Baby Moses was hidden in an ark of ____.", "bulrushes", "Exodus 2:3"),
        ("Moses saw a bush that burned but was not ____.", "consumed", "Exodus 3:2"), ("God gave Moses the commandments on Mount ____.", "Sinai", "Exodus 19:20"),
        ("Ruth said to Naomi, “Whither thou goest, I will ____.”", "go", "Ruth 1:16"), ("Samuel heard the Lord calling at night in the ____.", "temple", "1 Samuel 3:3"),
        ("David soothed King Saul by playing the ____.", "harp", "1 Samuel 16:23"), ("Solomon asked God for an ____ to judge the people.", "understanding heart", "1 Kings 3:9"),
        ("Elijah went up to heaven in a chariot of ____.", "fire", "2 Kings 2:11"), ("Shadrach, Meshach and Abednego were thrown into a fiery ____.", "furnace", "Daniel 3:20"),
        ("Jesus was born in ____.", "Bethlehem", "Matthew 2:1"), ("The wise men brought gold, frankincense and ____.", "myrrh", "Matthew 2:11"),
        ("Jesus said, “Follow me, and I will make you fishers of ____.”", "men", "Matthew 4:19"), ("The wise man built his house upon a ____.", "rock", "Matthew 7:24"),
        ("Jesus said to the wind and sea, “Peace, be ____.”", "still", "Mark 4:39"), ("The Good Samaritan took the hurt man to an ____.", "inn", "Luke 10:34"),
        ("The prodigal son was sent to feed ____.", "swine", "Luke 15:15"), ("Jesus raised his friend ____ from the dead.", "Lazarus", "John 11:43"),
        ("Jesus said, “I am the way, the truth, and the ____.”", "life", "John 14:6"), ("At the Last Supper Jesus washed his disciples' ____.", "feet", "John 13:5"),
        ("Before Peter denied Jesus the third time, the ____ crowed.", "cock", "Matthew 26:74"), ("Paul and Silas sang praises in ____.", "prison", "Acts 16:25"),
        ("“And now abideth faith, hope, charity, these three; but the greatest of these is ____.”", "charity", "1 Corinthians 13:13"), ("The fruit of the Spirit is love, joy, ____.", "peace", "Galatians 5:22"),
        ("Lehi dreamed of a tree whose fruit was most ____.", "sweet", "1 Nephi 8:11"), ("The Lord prepared a compass called the ____.", "Liahona", "1 Nephi 16:10"),
        ("Ammon defended King Lamoni's ____.", "flocks", "Alma 17:27"), ("The sons of Helaman were called stripling ____.", "warriors", "Alma 53:20"),
        ("“By small and simple things are great things brought to ____.”", "pass", "Alma 37:6"), ("Captain Moroni raised a title of ____.", "liberty", "Alma 46:12"),
        ("“Men are, that they might have ____.”", "joy", "2 Nephi 2:25"), ("When ye are in the service of your fellow beings ye are only in the service of your ____.", "God", "Mosiah 2:17")]

    static let quipMore = [
        "What the fish said after swallowing Jonah", "A terrible name for a camel in the Nativity", "The Ten Commandments, rewritten for a sleepover", "What Goliath's mom said when David came home",
        "A reality show starring the twelve tribes", "Moses' packing list for the wilderness", "What the donkey thought while carrying Mary", "A GPS voice guiding the Israelites",
        "What Noah's family group chat looked like on day 40", "A cooking show about manna", "Elijah's review of the ravens' catering", "What Peter texted after walking on water",
        "A tourism poster for the Promised Land", "The Tower of Babel's group chat", "Samson's secret hair product", "What the lost sheep said when it was found",
        "A bumper sticker on the ark", "A superhero version of David", "A very polite plague of frogs", "What Zacchaeus put in his tree house"]

    static let slideMore = ["A llama in a raincoat", "Cereal for dinner", "An astronaut on a bike", "Your favorite blanket", "A snowy campfire", "A very tall giraffe", "A tiny house on a hill",
        "Fireworks over the lake", "A sleepy kitten", "A pirate ship in the bathtub", "A floating balloon", "A big birthday cake", "A rainy window"]

    static var archaicBank: [(word: String, ref: String, meaning: String)] { archaicBase + archaicMore }
    static var factBank: [(q: String, a: String, ref: String)] { factBase + factMore }
    static var quipBank: [String] { quipBase + quipMore }
    static var slideBank: [String] { slideBase + slideMore }

    static let popularRefs = ["John 3:16", "Psalms 23:1", "Genesis 1:1", "Proverbs 3:5", "Matthew 5:16", "Romans 8:28", "Isaiah 40:31", "Alma 32:21", "Moroni 10:4", "1 Nephi 3:7",
                              "Philippians 4:13", "Joshua 1:9", "James 1:5", "Matthew 6:33", "Mosiah 2:17"]

    // MARK: Helpers

    func nextBank(_ key: String, _ count: Int) -> Int {
        var used = bankUsed[key] ?? []
        if used.count >= count { used = [] }
        let i = (0..<count).filter { !used.contains($0) }.randomElement() ?? 0
        used.insert(i); bankUsed[key] = used
        return i
    }

    func creditVerse(_ p: Player, _ id: String) {
        let key = "\(p.id)|\(id)"
        if credited.insert(key).inserted { onCredit?(p, id) }
    }

    /// A few references to choose from: the right one, other picked verses, and well-known ones.
    func refChoices(correct: String, count: Int = 4, extra: [String] = []) -> [String] {
        var pool = Array(Set(verses.map(\.ref) + extra)).filter { $0 != correct }.shuffled()
        for r in Self.popularRefs.shuffled() where pool.count < count - 1 && r != correct && !pool.contains(r) { pool.append(r) }
        return (Array(pool.prefix(count - 1)) + [correct]).shuffled()
    }

    func waitScreen(_ title: String, _ prompt: String, score: Int? = nil) -> PlayerScreen { PlayerScreen(mode: .wait, title: title, prompt: prompt, score: score) }

    func setVerse(_ i: Int) -> GameVerse { verseIndex = i % max(1, verses.count); return verse }

    // MARK: Letter Jumble

    func setupJumble() {
        let w = words(verse.text)
        guard let unit = blankUnit(w, excluding: Set(hidden), allowPair: false), let t = unit.first else { finishGame(); return }
        hidden.append(t); hiddenTargets = [t]
        target = core(w[t]); targetShown = target
        var letters = Array(target).shuffled()
        var tries = 0
        while String(letters) == target && tries < 8 { letters.shuffle(); tries += 1 }
        let jumbled = String(letters)
        board.words = w.enumerated().map { TVWord(text: $0.offset == t ? jumbled : $0.element, state: $0.offset == t ? .jumbled : .shown) }
        board.detail = ""; board.reveal = false; board.headline = "Unscramble the word"
        choicesFor = [:]
        let text = w.enumerated().map { $0.offset == t ? "[ \(jumbled) ]" : $0.element }.joined(separator: " ")
        for p in players {
            var s = PlayerScreen(mode: .type, title: "Letter Jumble", prompt: "Unscramble the word in the brackets.", passage: text, speak: "", placeholder: "The word", action: "Check")
            if p.level != .reader {
                let all = (distractors(for: target, in: w, count: p.level.choiceCount - 1) + [target]).shuffled()
                choicesFor[p.id] = all; s.mode = .choose; s.choices = all; s.prompt = "Tap the word the letters spell."
            }
            screens[p.id] = s
        }
    }

    // MARK: Verse Quip, Archaic Words, Fake Fact (write, then vote)

    func setupBluffBank(_ g: GameKind) {
        isFake = g != .quip
        stage = .write; entries = [:]; optionList = []; votes = [:]; voteMap = [:]
        responders = players.map(\.id)
        board.words = []
        switch g {
        case .archaic:
            let e = Self.archaicBank[nextBank("archaic", Self.archaicBank.count)]
            realPhrase = e.meaning
            board.reference = e.ref
            board.headline = "What does “\(e.word)” mean?"; board.detail = "Write a fake meaning. Fool your friends."
            for p in players { screens[p.id] = PlayerScreen(mode: .type, title: "Archaic Words", prompt: "“\(e.word)” is in \(e.ref). Write a believable fake meaning.", placeholder: "Your fake meaning", action: "Lock it in") }
        case .fakeFact:
            let e = Self.factBank[nextBank("fact", Self.factBank.count)]
            realPhrase = e.a
            board.reference = e.ref
            board.headline = e.q; board.detail = "Write a fake answer. Fool your friends."
            for p in players { screens[p.id] = PlayerScreen(mode: .type, title: "Fake Fact", prompt: e.q.replacingOccurrences(of: "____", with: "[ ____ ]") + " Write a believable fake answer.", placeholder: "Your fake answer", action: "Lock it in") }
        default:
            let q = Self.quipBank[nextBank("quip", Self.quipBank.count)]
            realPhrase = ""
            board.reference = ""
            board.headline = q; board.detail = "Everyone is writing. Keep it kind."
            for p in players { screens[p.id] = PlayerScreen(mode: .type, title: "Verse Quip", prompt: q, placeholder: "Your answer", action: "Send it") }
        }
    }

    var writeLimit: Int { switch current { case .fakeVerse: 60; case .archaic: 90; case .fakeFact: 40; default: 140 } }
    var voteHeadline: String { switch current { case .archaic: "Which is the real meaning?"; case .fakeFact: "Which is the true answer?"; case .quip: "Which one is the best?"; default: isFake ? "Which one is real?" : "Which one is the best?" } }
    var votePrompt: String { switch current { case .archaic: "Pick the real meaning."; case .fakeFact: "Pick the true answer."; case .quip, .remix: "You can't vote for your own."; default: "Pick the real words from the verse." } }

    // MARK: Find the Faker

    func setupFaker() {
        fkStage = 0; fkWords = [:]; fkVotes = [:]; fkCaught = false; fkGuessed = nil
        let v = setVerse(round - 1)
        fkFaker = players.randomElement()?.id
        board.reference = v.ref; board.words = []
        board.headline = "One of you is the faker"; board.detail = "Type one word that shows you know the verse."
        for p in players {
            if p.id == fkFaker {
                screens[p.id] = PlayerScreen(mode: .type, title: "You're the faker", prompt: "You can't see the verse. It's from \(v.ref). Type one word that blends in.", placeholder: "One word", action: "Lock it in")
            } else {
                screens[p.id] = PlayerScreen(mode: .type, title: "Find the Faker", prompt: "Type one word from or about the verse. Show you know it, but don't make it too easy.", passage: v.text, placeholder: "One word", action: "Lock it in")
            }
        }
    }

    func fkBeginVote() {
        fkStage = 1; board.answered = []
        for p in players where fkWords[p.id] == nil { fkWords[p.id] = "…" }
        board.rows = players.map { TVRow(label: label($0), detail: "“\(fkWords[$0.id] ?? "…")”") }
        board.headline = "Who is the faker?"; board.detail = "Vote on your phone"
        GameSounds.play(.reveal)
        for p in players {
            let others = players.filter { $0.id != p.id }
            screens[p.id] = PlayerScreen(mode: .choose, title: "Who's the faker?", prompt: "Who doesn't know the verse?", choices: others.map { "\($0.emoji) \($0.name) said “\(fkWords[$0.id] ?? "…")”" })
        }
    }

    func fkResolve() {
        var tallies: [UUID: Int] = [:]
        for (_, t) in fkVotes { tallies[t, default: 0] += 1 }
        let top = tallies.max { $0.value < $1.value }?.value ?? 0
        let fakerVotes = fkFaker.flatMap { tallies[$0] } ?? 0
        fkCaught = fakerVotes > 0 && fakerVotes == top && tallies.filter { $0.value == top }.count == 1
        for (voter, t) in fkVotes {
            let ok = t == fkFaker
            note(voter, ok: ok)
            if ok { scores[voter, default: 0] += 10; if let pl = players.first(where: { $0.id == voter }) { credit(pl) } }
        }
        if fkCaught, let f = fkFaker {
            fkStage = 2
            fkChoices = refChoices(correct: verse.ref)
            board.headline = "Caught! \(name(f)) gets one guess"; board.detail = "What verse was it?"
            for p in players {
                screens[p.id] = p.id == f ? PlayerScreen(mode: .choose, title: "One last chance", prompt: "Guess which verse everyone else was looking at.", choices: fkChoices)
                                           : waitScreen("Caught him", "The faker gets one guess at the verse.")
            }
        } else {
            if let f = fkFaker { scores[f, default: 0] += 10 }
            reveal()
        }
    }

    func submitFaker(_ a: Answer) {
        guard let p = players.first(where: { $0.id == a.player }) else { return }
        switch fkStage {
        case 0:
            guard fkWords[p.id] == nil, let raw = a.text?.trimmingCharacters(in: .whitespacesAndNewlines), let first = raw.split(separator: " ").first else { return }
            fkWords[p.id] = String(first.prefix(20)); board.answered.insert(p.id)
            screens[p.id] = waitScreen("Locked in", "Waiting for the others. Send a reaction while you wait.")
            if fkWords.count >= players.count { fkBeginVote() }
        case 1:
            let others = players.filter { $0.id != p.id }
            guard fkVotes[p.id] == nil, let i = a.index, others.indices.contains(i) else { return }
            fkVotes[p.id] = others[i].id; board.answered.insert(p.id)
            screens[p.id] = waitScreen("Vote in", "Waiting for the others.")
            if fkVotes.count >= players.count { fkResolve() }
        default:
            guard p.id == fkFaker, fkGuessed == nil, let i = a.index, fkChoices.indices.contains(i) else { return }
            let ok = fkChoices[i] == verse.ref
            fkGuessed = ok; note(p.id, ok: ok)
            if ok { scores[p.id, default: 0] += 10 }
            reveal()
        }
    }

    func revealFaker() {
        var tallies: [UUID: Int] = [:]
        for (_, t) in fkVotes { tallies[t, default: 0] += 1 }
        board.rows = players.map { p in
            TVRow(label: label(p), detail: "“\(fkWords[p.id] ?? "…")” · \(tallies[p.id] ?? 0) \((tallies[p.id] ?? 0) == 1 ? "vote" : "votes")" + (p.id == fkFaker ? " · the faker" : ""), state: p.id == fkFaker ? .bad : .normal)
        }
        board.words = words(verse.text).map { TVWord(text: $0, state: .done) }
        let f = fkFaker.map(name) ?? ""
        board.headline = fkCaught ? (fkGuessed == true ? "Caught, but \(f) knew the verse!" : "Caught! It was \(f)") : "\(f) got away with it"
        board.detail = verse.ref
        for p in players {
            screens[p.id] = PlayerScreen(mode: .wait, title: p.id == fkFaker ? (fkCaught ? "Caught" : "You got away!") : ((fkVotes[p.id] == fkFaker) ? "You found them" : "Not this time"), prompt: "Look at the TV.",
                                         good: p.id == fkFaker ? !fkCaught : fkVotes[p.id] == fkFaker, score: scores[p.id])
        }
    }

    // MARK: Draw the Verse

    func setupDraw() {
        drawStage = 0; drawings = [:]; drawIndex = 0; drawGuessed = [:]; drawAssign = [:]; drawOrder = []
        let pool = verses.shuffled()
        for (i, p) in players.enumerated() { drawAssign[p.id] = pool[i % pool.count] }
        board.reference = ""; board.words = []; board.drawing = nil
        board.headline = "Draw your verse"; board.detail = "No letters or numbers"
        board.deadline = Date().addingTimeInterval(90)
        let token = roundToken
        for p in players {
            screens[p.id] = PlayerScreen(mode: .draw, title: "Draw the Verse", prompt: "Draw this verse so the others can tell which one it is. No letters or numbers.", passage: drawAssign[p.id]?.text, action: "Done", limit: 90)
        }
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 90_000_000_000)
            guard let self, self.roundToken == token, self.roundOpen, self.current == .drawVerse, self.drawStage == 0 else { return }
            self.drawBegin()
        }
    }

    func drawBegin() {
        board.deadline = nil; board.answered = []
        drawOrder = players.map(\.id).filter { drawings[$0] != nil }.shuffled(); drawIndex = 0
        if drawOrder.isEmpty { drawStage = 2; reveal(); return }
        drawStage = 1; drawNext()
    }

    func drawNext() {
        let drawer = drawOrder[drawIndex]
        drawGuessed = [:]; board.answered = []; board.reveal = false; board.drawing = drawings[drawer]
        board.headline = "Which verse is this?"; board.detail = "Drawn by \(name(drawer))"
        let right = drawAssign[drawer]?.ref ?? ""
        drawChoices = refChoices(correct: right, count: 5, extra: Array(drawAssign.values).map(\.ref))
        GameSounds.play(.reveal)
        for p in players {
            screens[p.id] = p.id == drawer ? waitScreen("Your drawing", "The others are guessing your verse.", score: scores[p.id])
                                           : PlayerScreen(mode: .choose, title: "Which verse?", prompt: "Which verse is this drawing of?", choices: drawChoices)
        }
    }

    func submitDraw(_ a: Answer) {
        guard let p = players.first(where: { $0.id == a.player }) else { return }
        if drawStage == 0 {
            guard drawings[p.id] == nil, let s = a.text, let d = Data(base64Encoded: s) else { return }
            drawings[p.id] = d; board.answered.insert(p.id)
            screens[p.id] = waitScreen("Handed in", "Waiting for the others.")
            if drawings.count >= players.count { drawBegin() }
        } else if drawStage == 1 {
            let drawer = drawOrder[drawIndex]
            guard p.id != drawer, drawGuessed[p.id] == nil, let i = a.index, drawChoices.indices.contains(i), let v = drawAssign[drawer] else { return }
            drawGuessed[p.id] = i
            let ok = drawChoices[i] == v.ref
            note(p.id, ok: ok)
            if ok { scores[p.id, default: 0] += 10; scores[drawer, default: 0] += 5; creditVerse(p, v.id); GameSounds.play(.right) } else { GameSounds.play(.wrong) }
            board.answered.insert(p.id)
            screens[p.id] = PlayerScreen(mode: .wait, title: ok ? "Yes!" : "Not quite", prompt: "Look at the TV.", good: ok, score: scores[p.id])
            if drawGuessed.count >= players.count - 1 { drawShowAnswer() }
        }
    }

    func drawShowAnswer() {
        guard drawStage == 1, drawOrder.indices.contains(drawIndex) else { return }
        let drawer = drawOrder[drawIndex]
        let index = drawIndex, token = roundToken
        board.reveal = true
        board.headline = "It was \(drawAssign[drawer]?.ref ?? "")"
        board.detail = "\(name(drawer)) drew it · \(drawGuessed.filter { drawChoices.indices.contains($0.value) && drawChoices[$0.value] == drawAssign[drawer]?.ref }.count) guessed it"
        for p in players { if drawGuessed[p.id] == nil, p.id != drawer { screens[p.id] = waitScreen("Time", "The answer is on the TV.") } }
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 3_500_000_000)
            guard let self, self.roundToken == token, self.roundOpen, self.current == .drawVerse, self.drawStage == 1, self.drawIndex == index else { return }
            self.drawAdvance()
        }
    }

    func drawAdvance() {
        drawIndex += 1
        if drawIndex >= drawOrder.count { drawStage = 2; board.drawing = nil; reveal() } else { drawNext() }
    }

    // MARK: Say It Without Saying It

    func forbiddenWords(_ v: GameVerse) -> [String] {
        var seen = Set<String>(), out: [String] = []
        for w in words(v.text).map(core) where w.count >= 4 && !Self.stop.contains(w) && seen.insert(w).inserted { out.append(w) }
        return out
    }

    func setupNoSay() {
        nsStage = 0; nsGuessed = [:]
        let v = setVerse(round - 1)
        let giver = players[(round - 1) % players.count]
        nsGiver = giver.id
        board.reference = ""; board.words = []
        board.headline = "\(name(giver.id)) is writing a clue"; board.detail = "The clue can't use the verse's main words."
        responders = [giver.id]
        for p in players {
            screens[p.id] = p.id == giver.id
                ? PlayerScreen(mode: .type, title: "Your clue", prompt: "Write a clue for this verse. You can't use: \(forbiddenWords(v).prefix(8).joined(separator: ", ")).", passage: v.text, placeholder: "Your clue", action: "Give the clue")
                : waitScreen("Get ready", "\(giver.name) is writing a clue. Then you'll guess the verse.")
        }
    }

    func submitNoSay(_ a: Answer) {
        guard let p = players.first(where: { $0.id == a.player }) else { return }
        if nsStage == 0 {
            guard p.id == nsGiver, var clue = a.text?.trimmingCharacters(in: .whitespacesAndNewlines), !clue.isEmpty else { return }
            clue = String(clue.prefix(90))
            let banned = Set(forbiddenWords(verse))
            if let hit = words(clue).map(core).first(where: { banned.contains($0) }) {
                screens[p.id]?.prompt = "You used “\(hit)”. Try a clue without it."
                return
            }
            nsStage = 1; nsGuessed = [:]; board.answered = []
            responders = players.filter { $0.id != p.id }.map(\.id)
            nsChoices = refChoices(correct: verse.ref, count: 5)
            board.headline = "“\(clue)”"; board.detail = "Which verse is it?"
            board.rows = []
            GameSounds.play(.reveal)
            for q in players {
                screens[q.id] = q.id == p.id ? waitScreen("Clue given", "The others are guessing.") : PlayerScreen(mode: .choose, title: "Which verse?", prompt: "“\(clue)”", choices: nsChoices)
            }
        } else if nsStage == 1 {
            guard responders.contains(p.id), nsGuessed[p.id] == nil, let i = a.index, nsChoices.indices.contains(i) else { return }
            nsGuessed[p.id] = i
            let ok = nsChoices[i] == verse.ref
            note(p.id, ok: ok)
            if ok { scores[p.id, default: 0] += 10; if let g = nsGiver { scores[g, default: 0] += 5 }; credit(p); GameSounds.play(.right); meter += 1 } else { GameSounds.play(.wrong) }
            board.answered.insert(p.id)
            screens[p.id] = PlayerScreen(mode: .wait, title: ok ? "Yes!" : "Not quite", prompt: "Look at the TV.", good: ok, score: scores[p.id])
            if nsGuessed.count >= responders.count { reveal() }
        }
    }

    func revealNoSay() {
        board.words = words(verse.text).map { TVWord(text: $0, state: .done) }
        board.reveal = true
        board.headline = "It was \(verse.ref)"
        let right = nsGuessed.filter { nsChoices.indices.contains($0.value) && nsChoices[$0.value] == verse.ref }.count
        board.detail = nsStage == 0 ? "No clue this time" : "\(right) of \(responders.count) guessed it"
        for p in players { screens[p.id] = PlayerScreen(mode: .wait, title: "Look at the TV", prompt: "It was \(verse.ref).", score: scores[p.id]) }
    }

    // MARK: Ark Escape

    var arkAlive: [Player] { players.filter { (arkLives[$0.id] ?? 0) > 0 } }

    func arkHearts(_ id: UUID) -> String {
        let n = arkLives[id] ?? 0
        return String(repeating: "❤️", count: n) + String(repeating: "🌊", count: max(0, 3 - n))
    }

    func arkRows() {
        board.rows = players.map { TVRow(label: label($0), detail: arkHearts($0.id), state: (arkLives[$0.id] ?? 0) > 0 ? .active : .out) }
    }

    func setupArk() {
        if round == 1 { arkLives = Dictionary(uniqueKeysWithValues: players.map { ($0.id, 3) }) }
        let alive = arkAlive
        if round > 1 && alive.count <= 1 {
            if let w = alive.first { scores[w.id, default: 0] += 15 }
            finishGame(); return
        }
        arkGiven = [:]; arkGhost = [:]
        let v = setVerse(round - 1)
        let w = words(v.text)
        board.reference = ""
        responders = alive.map(\.id)
        if round % 2 == 1 {
            arkChoices = refChoices(correct: v.ref, count: 4)
            arkAnswer = arkChoices.firstIndex(of: v.ref) ?? 0
            board.words = w.map { TVWord(text: $0) }
            board.headline = "Where is this verse from?"
            for p in players { screens[p.id] = arkScreen(p, PlayerScreen(mode: .choose, title: "Stay aboard", prompt: "Where is this verse from?", passage: v.text, choices: arkChoices, speak: v.text)) }
        } else {
            guard let unit = blankUnit(w, excluding: [], allowPair: false), let t = unit.first else { finishGame(); return }
            let tgt = core(w[t])
            arkChoices = (distractors(for: tgt, in: w, count: 3) + [tgt]).shuffled()
            arkAnswer = arkChoices.firstIndex(of: tgt) ?? 0
            board.words = w.enumerated().map { TVWord(text: $0.element, state: $0.offset == t ? .glow : .shown) }
            board.headline = "What is the missing word?"
            let text = w.enumerated().map { $0.offset == t ? "[ ____ ]" : $0.element }.joined(separator: " ")
            for p in players { screens[p.id] = arkScreen(p, PlayerScreen(mode: .choose, title: "Stay aboard", prompt: "Tap the missing word.", passage: text, choices: arkChoices)) }
        }
        board.detail = "\(alive.count) aboard"
        arkRows()
    }

    /// Someone swept away still plays along, just for fun: a right answer is worth a few points but no lives.
    func arkScreen(_ p: Player, _ s: PlayerScreen) -> PlayerScreen {
        guard (arkLives[p.id] ?? 0) <= 0 else { return s }
        var t = s; t.title = "Swept away · for fun"; t.prompt = "No lives left, but play along for +3. " + s.prompt; return t
    }

    func arkOutScreen(_ p: Player) -> PlayerScreen { PlayerScreen(mode: .info, title: "Swept away", prompt: "The flood got you. Cheer on the others with reactions.", score: scores[p.id]) }

    func submitArk(_ a: Answer) {
        if !responders.contains(a.player), roundOpen, arkGhost[a.player] == nil, let i = a.index, arkChoices.indices.contains(i) {
            arkGhost[a.player] = i
            screens[a.player] = waitScreen("Locked in", "Just for fun. The answer is coming.")
            return
        }
        guard responders.contains(a.player), arkGiven[a.player] == nil, let i = a.index, arkChoices.indices.contains(i) else { return }
        arkGiven[a.player] = i; board.answered.insert(a.player)
        screens[a.player] = waitScreen("Locked in", "Waiting for the others.")
        if arkGiven.count >= responders.count { reveal() }
    }

    func revealArk() {
        for (id, i) in arkGhost where arkChoices.indices.contains(i) && i == arkAnswer { scores[id, default: 0] += 3 }
        for p in players where !responders.contains(p.id) {
            screens[p.id] = PlayerScreen(mode: .wait, title: arkGhost[p.id] == arkAnswer && arkGhost[p.id] != nil ? "+3" : "Look at the TV", prompt: "Just for fun.", score: scores[p.id])
        }
        for id in responders {
            guard let p = players.first(where: { $0.id == id }) else { continue }
            let ok = arkGiven[id] == arkAnswer
            note(id, ok: ok)
            if ok { scores[id, default: 0] += 8; credit(p); meter += 1 } else { arkLives[id, default: 0] -= 1 }
        }
        arkRows()
        board.reveal = true
        board.headline = "It was “\(arkChoices.indices.contains(arkAnswer) ? arkChoices[arkAnswer] : "")”"
        let out = players.filter { responders.contains($0.id) && (arkLives[$0.id] ?? 0) <= 0 }
        board.detail = out.isEmpty ? "\(arkAlive.count) still aboard" : "Swept away: " + out.map(label).joined(separator: ", ")
        GameSounds.play(out.isEmpty ? .right : .wrong)
        for p in players where responders.contains(p.id) {
            let ok = arkGiven[p.id] == arkAnswer
            screens[p.id] = PlayerScreen(mode: .wait, title: ok ? "Yes!" : ((arkLives[p.id] ?? 0) > 0 ? "Not quite" : "Swept away"), prompt: "\(arkHearts(p.id)) Look at the TV.", good: ok, score: scores[p.id])
        }
    }

    // MARK: Top Verse Bracket

    var bracketSize: Int { let n = min(8, verses.count); return n >= 8 ? 8 : (n >= 4 ? 4 : (n >= 2 ? 2 : 0)) }

    func setupBracket() {
        if round == 1 { brPool = Array(verses.shuffled().prefix(bracketSize)); brNext = [] }
        if brPool.count < 2 { brPool = brNext; brNext = [] }
        guard brPool.count >= 2 else { finishGame(); return }
        brPair = [brPool.removeFirst(), brPool.removeFirst()]
        brVotes = [:]
        let final = round == roundsFor(.bracket)
        board.reference = ""; board.words = []
        board.headline = final ? "The final" : "Which verse do you like more?"; board.detail = "Vote on your phone"
        board.options = brPair.map { TVOption(text: "\($0.ref): \(String($0.text.prefix(100)))") }
        for p in players {
            screens[p.id] = PlayerScreen(mode: .choose, title: final ? "The final" : "Pick a favorite", prompt: "Which verse do you like more?",
                                         passage: brPair.map { "\($0.ref)\n\($0.text)" }.joined(separator: "\n\n"), choices: brPair.map(\.ref))
        }
    }

    func submitBracket(_ a: Answer) {
        guard brVotes[a.player] == nil, let i = a.index, brPair.indices.contains(i) else { return }
        brVotes[a.player] = i; board.answered.insert(a.player)
        screens[a.player] = waitScreen("Vote in", "Waiting for the others.")
        if brVotes.count >= players.count { reveal() }
    }

    func revealBracket() {
        var count = [0, 0]
        for (_, i) in brVotes where count.indices.contains(i) { count[i] += 1 }
        let win = count[0] == count[1] ? Int.random(in: 0...1) : (count[0] > count[1] ? 0 : 1)
        brNext.append(brPair[win])
        for (id, i) in brVotes where i == win { scores[id, default: 0] += 3 }
        board.options = brPair.enumerated().map { i, v in TVOption(text: "\(v.ref): \(String(v.text.prefix(100)))", state: i == win ? .real : .normal, votes: count[i], author: i == win ? "Winner" : "") }
        let final = round == roundsFor(.bracket)
        board.headline = final ? "Family favorite: \(brPair[win].ref)" : "\(brPair[win].ref) moves on"
        board.detail = ""
        for p in players { screens[p.id] = waitScreen(final ? "Family favorite" : "The votes are in", "\(brPair[win].ref) won.", score: scores[p.id]) }
    }

    // MARK: Two-Minute Talk

    func setupTalk() {
        talkStage = 0; talkRatings = [:]
        let v = setVerse(round - 1)
        let pres = players[(round - 1) % players.count]
        talkPresenter = pres.id
        talkSlides = Array(Self.slideBank.shuffled().prefix(3))
        talkToken = UUID(); let tok = talkToken
        board.reference = v.ref; board.words = words(v.text).map { TVWord(text: $0) }
        board.headline = "\(name(pres.id)) gives a talk on \(v.ref)"
        board.detail = "Slide 1 of 3: \(talkSlides[0])"
        board.deadline = Date().addingTimeInterval(60)
        responders = [pres.id]
        for p in players {
            screens[p.id] = p.id == pres.id
                ? PlayerScreen(mode: .choose, title: "Your talk", prompt: "Talk about this verse for a minute. Work in whatever the slides show on the TV.", passage: v.text, choices: ["I'm finished"])
                : waitScreen("Listen", "\(pres.name) is giving a talk. You'll rate it after.")
        }
        Task { [weak self] in
            for (n, delay) in [(1, 20.0), (2, 20.0)] {
                try? await Task.sleep(nanoseconds: UInt64(delay * 1_000_000_000))
                guard let self, self.talkToken == tok, self.roundOpen, self.current == .talk, self.talkStage == 0, self.talkSlides.indices.contains(n) else { return }
                self.board.detail = "Slide \(n + 1) of 3: \(self.talkSlides[n])"
                GameSounds.play(.reveal)
            }
            try? await Task.sleep(nanoseconds: 20_000_000_000)
            guard let self, self.talkToken == tok, self.roundOpen, self.current == .talk, self.talkStage == 0 else { return }
            self.talkRate()
        }
    }

    func talkRate() {
        talkStage = 1; talkToken = UUID(); board.deadline = nil; board.answered = []
        guard let pres = talkPresenter else { reveal(); return }
        responders = players.filter { $0.id != pres }.map(\.id)
        board.headline = "How was \(name(pres))'s talk?"; board.detail = "Rate it on your phone"
        for p in players {
            screens[p.id] = p.id == pres ? waitScreen("Well done", "The others are rating your talk.")
                                         : PlayerScreen(mode: .choose, title: "Rate the talk", prompt: "How was \(players.first { $0.id == pres }?.name ?? "their") talk?", choices: ["⭐ Needs work", "⭐⭐ Good", "⭐⭐⭐ Amazing!"])
        }
    }

    func submitTalk(_ a: Answer) {
        if talkStage == 0 {
            guard a.player == talkPresenter else { return }
            talkRate()
        } else {
            guard responders.contains(a.player), talkRatings[a.player] == nil, let i = a.index, (0...2).contains(i) else { return }
            talkRatings[a.player] = i + 1; board.answered.insert(a.player)
            screens[a.player] = waitScreen("Rated", "Waiting for the others.")
            if talkRatings.count >= responders.count { reveal() }
        }
    }

    func revealTalk() {
        board.deadline = nil
        guard let pres = talkPresenter else { return }
        let stars = talkRatings.values.reduce(0, +)
        scores[pres, default: 0] += stars
        for id in talkRatings.keys { scores[id, default: 0] += 2 }
        if let pl = players.first(where: { $0.id == pres }), stars > 0 { credit(pl) }
        let avg = talkRatings.isEmpty ? 0 : Double(stars) / Double(talkRatings.count)
        board.headline = "\(name(pres)): \(String(repeating: "⭐", count: Int(avg.rounded())))"
        board.detail = "\(stars) stars from \(talkRatings.count) \(talkRatings.count == 1 ? "person" : "people")"
        board.reveal = true
        for p in players { screens[p.id] = waitScreen(p.id == pres ? "+\(stars)" : "+2", "Look at the TV.", score: scores[p.id]) }
    }

    // MARK: Routing

    /// Submissions for the multi-step games.
    func submitMore(_ a: Answer, _ g: GameKind) {
        switch g {
        case .findFaker: submitFaker(a)
        case .drawVerse: submitDraw(a)
        case .noSay: submitNoSay(a)
        case .ark: submitArk(a)
        case .bracket: submitBracket(a)
        case .talk: submitTalk(a)
        default: break
        }
    }

    func setupMore(_ g: GameKind) {
        switch g {
        case .jumble: setupJumble()
        case .quip, .archaic, .fakeFact: setupBluffBank(g)
        case .findFaker: setupFaker()
        case .drawVerse: setupDraw()
        case .noSay: setupNoSay()
        case .ark: setupArk()
        case .bracket: setupBracket()
        case .talk: setupTalk()
        default: break
        }
    }

    /// The host's "Next" can move a multi-step game on a step before it would finish by itself. True if it did.
    func advanceStage(_ g: GameKind) -> Bool {
        switch g {
        case .findFaker:
            if fkStage == 0 { fkBeginVote(); return true }
            if fkStage == 1 { fkResolve(); return true }
            return false
        case .drawVerse:
            if drawStage == 0 { drawBegin(); return true }
            if drawStage == 1 { drawAdvance(); return true }
            return false
        case .noSay:
            if nsStage == 0 { nsStage = 2 }
            return false
        case .talk:
            if talkStage == 0 { talkRate(); return true }
            return false
        default: return false
        }
    }

    func revealMore(_ g: GameKind) {
        switch g {
        case .findFaker: revealFaker()
        case .drawVerse:
            board.drawing = nil; board.headline = "Great drawing night"; board.detail = ""
            for p in players { screens[p.id] = waitScreen("All guessed", "Look at the TV.", score: scores[p.id]) }
        case .noSay: revealNoSay()
        case .ark: revealArk()
        case .bracket: revealBracket()
        case .talk: revealTalk()
        default: break
        }
    }

    func roundsForMore(_ g: GameKind) -> Int {
        switch g {
        case .jumble: min(4, max(1, eligible(words(verse.text)).count))
        case .quip, .archaic, .fakeFact: players.count >= g.minPlayers ? 3 : 0
        case .findFaker: players.count >= g.minPlayers ? 2 : 0
        case .drawVerse: players.count >= g.minPlayers ? 1 : 0
        case .noSay: players.count >= g.minPlayers ? min(3, players.count) : 0
        case .ark: players.count >= g.minPlayers ? 8 : 0
        case .bracket: bracketSize == 0 ? 0 : bracketSize - 1
        case .talk: players.count >= g.minPlayers ? min(3, players.count) : 0
        default: 0
        }
    }

    /// For the self-test: a right (or acceptable) answer for the new games.
    func debugMore(_ p: Player, _ g: GameKind) -> Answer? {
        switch g {
        case .jumble:
            if let c = choicesFor[p.id], let i = c.firstIndex(where: { norm($0) == norm(target) }) { return Answer(player: p.id, index: i) }
            return Answer(player: p.id, text: target)
        case .quip, .archaic, .fakeFact:
            if stage == .write { return entries[p.id] == nil ? Answer(player: p.id, text: "a surely fake answer by \(p.name)") : nil }
            guard votes[p.id] == nil, let map = voteMap[p.id] else { return nil }
            let want = isFake ? map.firstIndex { optionList[$0].real } : map.indices.first
            return want.map { Answer(player: p.id, index: $0) }
        case .findFaker:
            switch fkStage {
            case 0: return fkWords[p.id] == nil ? Answer(player: p.id, text: "shepherd") : nil
            case 1:
                guard fkVotes[p.id] == nil else { return nil }
                let others = players.filter { $0.id != p.id }
                return others.firstIndex { $0.id == fkFaker }.map { Answer(player: p.id, index: $0) }
            default:
                guard p.id == fkFaker, fkGuessed == nil else { return nil }
                return fkChoices.firstIndex(of: verse.ref).map { Answer(player: p.id, index: $0) }
            }
        case .drawVerse:
            if drawStage == 0 { return drawings[p.id] == nil ? Answer(player: p.id, text: Self.tinyPNG) : nil }
            guard drawStage == 1, drawOrder.indices.contains(drawIndex), p.id != drawOrder[drawIndex], drawGuessed[p.id] == nil,
                  let ref = drawAssign[drawOrder[drawIndex]]?.ref, let i = drawChoices.firstIndex(of: ref) else { return nil }
            return Answer(player: p.id, index: i)
        case .noSay:
            if nsStage == 0 { return p.id == nsGiver ? Answer(player: p.id, text: "an easy clue about this passage") : nil }
            guard nsStage == 1, responders.contains(p.id), nsGuessed[p.id] == nil, let i = nsChoices.firstIndex(of: verse.ref) else { return nil }
            return Answer(player: p.id, index: i)
        case .ark: return arkGiven[p.id] == nil && responders.contains(p.id) ? Answer(player: p.id, index: arkAnswer) : nil
        case .bracket: return brVotes[p.id] == nil ? Answer(player: p.id, index: 0) : nil
        case .talk:
            if talkStage == 0 { return p.id == talkPresenter ? Answer(player: p.id, index: 0) : nil }
            return responders.contains(p.id) && talkRatings[p.id] == nil ? Answer(player: p.id, index: 2) : nil
        default: return nil
        }
    }

    /// A 1x1 transparent PNG, for the self-test.
    static let tinyPNG = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg=="
}
