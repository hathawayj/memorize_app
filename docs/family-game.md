# Family game: memorize and discuss together

Status: **first version built** (December 2026): Blank Out, Scramble, Where Is It?, Chain Recite, Say It and Discuss; reading levels;
scoring Off / Team / Individual / Both per game; the TV board; phones joining over the local network; mementos. Checked with a headless
self-test (a full session at all three levels) and in the simulator. **Not yet tried on real phones together or on a real TV.**
Still to build: Whose Word?, Draw it / Act it, Defend the Box, Say It with speech recognition, an Apple TV app.
Code: `ios/MemoryVerse/Game/` (`GameEngine` = rules, `GameTV` = the TV, `GameNet` = phones, `GameViews` = host and player screens).

## What it is

A 10 to 15 minute family session around the verses we are working on. The **TV is the board** (shown by
AirPlay from one phone) and **every phone is a private controller**. The session ends with the family
having read, practiced, said and talked about the verse together.

Three rules shape everything:

1. **Every game works for all-good-readers, mixed ages, and new readers.** Reading level is set per person,
   not per game (see [Reading levels](#reading-levels)).
2. **Scoring is optional, per game.** Off, team, or individual (see [Scoring](#scoring)).
3. **Playing counts.** A right answer is that person's review for the day, so the game is another way to do
   the Hand, not extra homework.

## A session

| Step | Minutes | What happens |
| --- | --- | --- |
| Gather | 1 | Host starts, others join. TV shows who is in and the verse for the session. |
| Read it | 1 | Everyone reads the verse aloud together. The TV highlights word by word; read-aloud audio is optional. |
| Game round | 5 | One or two games from the list below, on that verse. |
| Discuss | 3 | A Discuss card appears on the TV (see game 6). |
| Say it | 2 | Everyone says the verse once, with the words fading. |
| Wrap | 1 | Team meter, optional scores, and a **memento** for the attic shelf. |

The verse is the family's current verse (a Hand verse, the weekly family verse, or a pick from anyone's box).
The host can change it, or play a short run of several verses.

## Reading levels

Each person has a level, kept on their profile and changeable at any time. The game adapts to the person,
so a seven-year-old and a parent can play the same round on the same TV.

| Level | Who | What changes on their phone |
| --- | --- | --- |
| **Reader** | Reads fluently | Typing answers allowed, whole-verse text, normal timers. |
| **Learning** | Reads with effort | Larger type, tap-to-choose answers (3 or 4 choices) instead of typing, phrases instead of single words, extra time (×2), a **Read to me** button. |
| **Listener** | Does not read yet | Verse is read aloud first (the phone's speech voice), answers are picture or colour tiles or "say it out loud" with a grown-up tapping Got it, no timer. Can be paired with a buddy. |

Other rules for all levels:

- **Buddy mode.** A Listener or Learning player can be paired with another person. They answer together and
  the points go to both.
- **Read to me** is on every screen at every level, and it is the same voice the TV uses.
- **No game is won by reading speed alone.** Where a game is a race, points come from accuracy first, and
  speed is a small bonus that is scaled by level (see Scoring).
- **Verses are chosen per person for individual rounds.** In a game where everyone gets a different verse, each
  person gets one of their own, so a child on a short verse is not on the same verse as a parent on a long one.
  Games that use one shared verse scale the *difficulty* instead: fewer blanks, fewer choices.
- **Difficulty follows the person's stage.** A card on day 2 gets a few easy blanks; a monthly card gets many.

## Scoring

Scoring matters and is **a setting on each game**, chosen by the host before the round:

| Setting | What it does |
| --- | --- |
| **Off** | No points anywhere. The TV shows who answered, never who was first. |
| **Team** | Everyone fills one family meter toward a goal. No individual numbers. This is the default. |
| **Individual** | Each person earns points, shown on the TV after each round. |
| **Both** | The meter and the scoreboard. |

Fairness rules for **Individual**:

- Points are for **accuracy** (right answer, no hint) and a **streak**, not for being first. A speed bonus is
  small and **capped by level**: Reader up to +2, Learning up to +1, Listener none.
- **Personal best** is shown beside the score, so the winner is not always the oldest.
- A **handicap** option scales points by the stage of the card: a harder card (monthly) is worth more than a new
  one.
- The TV shows scores only between rounds, never during, so nobody watches a number instead of the verse.
- Points are for the session. Nothing is ranked across weeks unless the family turns that on.

## The games

Each game is a small module. It declares what it shows on the TV, what the phones do at each level, and which
scoring settings it supports.

### 1. Blank Out
The TV shows the verse and words vanish round by round. Each phone gets the missing word.
- **Reader:** type or tap the word. **Learning:** pick from 3 or 4. **Listener:** a grown-up taps a colour tile after
  they say the word, or they point at the TV.
- **Scoring:** Off / Team / Individual. Accuracy first.

### 2. Scramble
Each phone gets the verse's phrases in the wrong order and rebuilds them by dragging or tapping.
- **Reader:** whole verse, short phrases. **Learning:** fewer, bigger phrases with the first one placed. **Listener:**
  two or three big chunks, picture cue, read aloud on tap.
- **Scoring:** order of finishing is shown only with Individual. Team counts the number of correct rebuilds.

### 3. Where Is It?
The TV shows a verse and players guess the book and chapter. Or reversed: the TV shows a reference and phones
choose the real verse from decoys taken from the same chapter.
- **Learning and Listener** get fewer choices and read-aloud. Decoys are never from the same book for the
  youngest.
- **Scoring:** all four settings.

### 4. Chain Recite (co-op)
The family says the verse one phrase each. The TV highlights the next phrase and the speaker's name. The goal is
the whole table, no hints.
- Phrases are assigned to fit the level: a Listener gets a short, repeated phrase, with the grown-up saying it first.
- **Scoring:** Team by nature. Individual is off here; the family earns a streak together.

### 5. Say It
One person recites aloud. The app listens on that phone (on-device speech recognition, with consent) and the TV
marks the words that landed. A grown-up can tap **Got it** instead of using the microphone.
- **Reader:** whole verse. **Learning:** with the first words showing. **Listener:** a short phrase, echoed
  after the grown-up.
- **Scoring:** words right, never a rank for the youngest.

### 6. Discuss card
After each verse, the TV shows one prompt and everyone talks. The round's best player picks who answers (or the
youngest picks, which is more fun). No AI needed: a set of templates fills in with words from the verse.
- Prompts: *What is the promise? What is the command? Who is speaking, and to whom? Pick a word and explain it.
  When did you need this last week? What would you tell a friend about it?*
- A Listener gets the picture prompt ("Which one is the happiest part?").
- **Scoring:** none. This is the point of the session, so it never has points.

### 7. Whose Word? (later)
The TV shows a line and phones pick the speaker or the audience from a short list. Good for narrative passages.

### 8. Draw it / Act it (no screen)
The TV shows the verse to one phone and a timer. That person draws or acts it and the family guesses. It's a
break from screens.
- Works for every level. Listeners can be the guessers or the actors. **Scoring:** Team.

### 9. Defend the Box (the whole box)
The family plays through verses that are due across everyone's boxes. Each person answers on their own cards
and the meter fills together. Because a right answer is a review, this is the Hand by another route.
- **Scoring:** Team, or Individual with the stage handicap.

## The family meter and the attic

The team meter fills across a session and toward a weekly goal. When a session reaches its goal, the verse
becomes a **memento** on the Family attic shelf: a small card with the verse, the date, who played, and a line
the family can edit ("Dad did the voices"). The attic shelf is the family's history, not a leaderboard.

## Scripture games and reverence

Games around scripture should keep the verse central:

- The TV always shows the verse reference and, between rounds, the verse in full text.
- Sounds are soft. There is no "wrong answer" buzzer: a missed answer shows the right word and moves on.
- No one is ranked in front of others on a missed answer. Scores show between rounds.
- The host can set **Gentle mode**: no scoring, no timers, no streaks, so a session feels like a conversation.

## How it works, and the AirPlay choice

**Decision: AirPlay from the host phone.** A TV (or Apple TV) on the same network receives the host phone's
second screen, as word-aligned does. See [AirPlay: what we give up](#airplay-what-we-give-up).

### Pieces

| Piece | Job |
| --- | --- |
| **GameHost** (host phone) | Holds the game state and the rules. One source of truth. |
| **GameDisplay** | A SwiftUI view that draws the state on the TV, in the app's second window scene. It only draws. |
| **Player phones** | Join the host over the local network (MultipeerConnectivity). They send answers and receive private prompts. |
| **Game modules** | Each game: rules, TV view, phone view per level, scoring options. |

- The TV view is a pure function of the game state, so a later **Apple TV app** can reuse it unchanged. Keep the
  game rules and views in a shared Swift package so that stays possible.
- Players do not need accounts. The host shows a code; players join from the Family tab.
- **Fairness.** The host timestamps answers on its own clock. Players do not need their clocks in sync.
  Accuracy-first scoring means a 0.5 second AirPlay delay never decides a game.
- **Reviews.** A player's phone records the review on their own profile, so their schedule updates no matter
  who hosted.
- **Resume.** The host saves state after every round. If the host leaves the app, or the TV drops, the game
  can pick up on the same round.

### AirPlay: what we give up

| What | The cost | The fix |
| --- | --- | --- |
| **The host phone is tied up** | It must stay in the app and awake. A call or a swipe out of the app can end the TV picture. | Keep the screen awake; suggest Do Not Disturb at the start. The host can still play from the same phone. |
| **Setup every time** | Screen Mirroring in Control Center, and the TV must be on and on the same Wi-Fi. | A "How to connect" card, and a Connected tick on the host screen. HDMI cable works too. |
| **Delay** | About half a second to a second on the TV. | Accuracy-first scoring; no reaction-timed games. |
| **Guest or school Wi-Fi** | Many block device-to-device traffic, which breaks AirPlay and phone joining. | Same router at home is fine. Elsewhere, use a hotspot. |
| **No remote** | No Siri Remote or TV remote navigation. | Not needed: phones are the controllers. |
| **A lost host** | If the host's battery dies, the TV goes dark. | State is saved each round; another phone can take over and resume. |
| **TV discovery** | Only TVs and boxes that support AirPlay, or one with an HDMI adapter. | Most TVs made in the last few years work. |

What an Apple TV app would add, and the reasons it is later: it stays on without a host phone, the host phone is
free, and it can be started from the couch. It is also a separate app to build, review and put on TestFlight. The
design above leaves the door open to it.

## Build order

1. **Pack import and KJV-only** (see [library-and-import.md](library-and-import.md)) so the family has the same
   scripture to play with.
2. **Second screen:** an external-display scene that draws a test card, and the keep-awake behavior.
3. **Host and join:** a GameHost, MultipeerConnectivity, a join code, and the lobby on the TV.
4. **Reading levels and Read to me**, because every game depends on them.
5. **Blank Out** as the first game, with Team and Individual scoring.
6. **Discuss card** and the **session flow** (read, game, discuss, say it, wrap).
7. **Scramble, Where Is It?, Chain Recite, Say It**, one at a time.
8. **Memento and the attic shelf.**
9. Later: Whose Word?, Draw it / Act it, Defend the Box, and an Apple TV app.

## Open questions

- Ages and reading levels for each family member (to choose defaults).
- Should the weekly family verse be set by one person, or voted on?
- How does a profile who is not in the room (a grandparent by phone) join? Not for the first version.
- Say It uses speech recognition. Is on-device recognition acceptable for the children? It would be opt-in per
  profile.

## Party games (second build)

Six more games for 3 to 8 players, played on phones with the board on the TV: **Fake Verse** (write a believable fake, vote for the real one), **Verse Duel** (two race, winner stays on), **Cover Me** (teams; your phone shows a word your teammate is missing), **Say It Your Way** (rewrite the verse in a silly-but-kind voice, vote), **Last Word Standing** (elimination, timed) and **Beat the Clock** (60 seconds). Also: emoji faces, reaction buttons that float up the TV, haptics and sounds, awards at the end, and Quick picks in setup. Not built: Whose Word (needs paraphrases), Chapter Heist (needs rules).

## Apple TV app

`ios/MemoryVerseTV` is a small tvOS app. The host phone still runs the game. It finds the Apple TV over the local network (Multipeer service `mvtv`) and sends only what to draw (`TVState`, see `ios/TVShared`). The TV draws it with the same `GameTVView` the phone uses for AirPlay and the full-screen board, so the two stay identical. The AirPlay and mirroring options are unchanged.

Install on a paired Apple TV from Xcode (scheme MemoryVerseTV). The TV shows its name, and the phone lists it under Family › Host a game › Big screen › Apple TV app. The TV used last time connects by itself.
