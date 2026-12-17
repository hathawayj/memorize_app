# MemoryVerse design review

**MemoryVerse · Scripture memory for families**  
Review the experience of someone learning one verse today, returning to it months later, and finding a verse to practice with someone they love. The intended platform is Apple devices, with iPhone as the primary screen. The current implementation is a mobile-first web app.

![Three phone views from the one-year demo, left to right: today's hand, the card box and Friends & Family](images/phone-views.png)

## Guiding principles

1. **Keep a verse for years.** Add one new verse per day. The schedule determines when it returns. An entire chapter can be selected at once and filed one verse per available day.
2. **Give the scripture the most space.** Lead with the reference, then the verse itself. Put recall tools within reach on the side. Keep study dates, marks and counts at the foot, where a person would pencil them on a physical card.
3. **Make a full year feel tangible.** A box should communicate the weight of hundreds of cards, while tabs and search make any one of them easy to find. Paper edges, layered stock, dividers and rubber bands each identify something the user can act on.
4. **Make returning easy.** A brief foreground reading session records a review automatically. The interface shows what has been practiced today. A recorded review measures time spent with the verse. It makes no claim about mastery.
5. **Let people study together on their own terms.** A familiar name on a box or hand should be enough to find someone. Shared verses can prompt taking turns reciting. Each person chooses what to disclose, keeps their own schedule, and imports their own scripture packs.

## Interaction patterns to preserve

| Surface | Expected behavior |
|---|---|
| Hand | Keep card dimensions steady within a given viewport. Fit verse type to the available space and paginate long passages at the reading-size floor. Tap the left or right edge to move through pages and cards. Show position at lower right. Offer Read, Blanks, Initials and Recall on the side. |
| Timeline | Study daily on days 0–6, then on days 7, 14, 21 and 28. After day 35, return on the original day of the month, clamped to the last day in shorter months. Ten seconds of visible, focused reading records at most one review per card per day in the personal hand. |
| Box | Use a dimensional filing box, month tabs and date subtabs. Search above the box should help answer both “Where is that verse?” and “Which books and chapters have I studied?” Historical hands appear as dated, rubber-banded bundles. |
| Library and Quiz | Library imports and switches scripture packs. Filing a verse saves the text, reference and edition independently of its pack. Quiz draws from verses already reviewed and supports a first-word hint and reveal. |
| Friends & Family | Choose hands or boxes on one shelf. Selecting a hand opens the study card with its owner’s name at upper right. Selecting a box uses the familiar box layout with summary cards below. Selecting a summary reveals its table. **In common → Practice together** opens overlapping verses. |

## Sharing boundaries

| Choice | Recipient experience |
|---|---|
| Share my week | A one-time snapshot or an ongoing weekly hand. Includes cards actually practiced since Monday, with scripture text and edition. |
| Share my box | The selected cards, with no personal start dates or review log. A recipient can file an independent copy and start a fresh schedule. |
| Share my box and progress | Adds start dates and recorded review days. Recipients can explore weekly hands, reviews and verses in common. |

**Implemented today.** Local profiles, self-contained share files and revocable weekly links. A weekly link can be read by anyone holding it. The sender publishes updates while the app runs. Sample family boxes demonstrate the experience with simulated history.

**Proposed for native iPhone.** A private, read-only CloudKit invitation per recipient, delivered through Messages or the system share sheet. Accept once to put a named box or hand on the shelf. Save study locally and reconcile it across devices. Review invitation acceptance, offline freshness, permission downgrades and revocation as future design work. The prototype does not implement native iCloud sync.

## Brand references

![MemoryVerse icon with three cream ruled cards and one diagonal coral rubber band on deep indigo](images/apple-touch-icon.png)

| Element | Direction |
|---|---|
| Name and wordmark | Write **MemoryVerse**, with capital M and V. The wordmark uses a semibold system serif and italic *Verse*. Use “Scripture memory for families” as the subtitle. |
| Icon | Three offset cream index cards, one diagonal coral rubber band and a full-bleed indigo field. Preserve the band and silhouette at small sizes. The band recurs on dated and family hands. |
| Palette | Interface indigo `#292550` signals the active view or tool. Coral rubber bands use `#B94B43`, `#F38A76` and `#CF594F`. Warm paper keeps the verse in the foreground. |
| Study history | Paper deepens by **recorded study days**. Ivory `#FFFDF5` = 0, cream `#F8EFCF` = 1–6, honey `#F0DFA9` = 7–11, amber `#E6C78B` = 12+. Keep a written count and legend so color is optional. |
| Typography | Sorts Mill Goudy for scripture and editorial headings. Apple system sans for actions, navigation and metadata. Use tabular numbers for counts. Long references, long family names and large text must leave room for the passage. |
| Voice | Use everyday words such as Hand, Box, Filed and In common. Describe the next action, who will receive a share, and which details it contains. Keep praise and comparison gentle. |

**Included artwork.** [1024 px icon master](images/memoryverse.png), [180 px Home Screen icon](images/apple-touch-icon.png), [32 px favicon](images/favicon.png), [Hand illustration](images/hand.svg), [Box illustration](images/box.svg), and [full-size phone reference sheet](images/phone-views.png). The phone views are browser captures at 390 × 844 from the demo. Production assets live in the project’s assets directory.

## Brief for the reviewing AI

Review the phone sheet and artwork before proposing changes. Walk through four tasks if you have the app: read the long verse, find a previously studied verse, open a family member’s hand, and decide exactly what that person can see when you share. Inspect the space around edge taps and side tools, text sizing, color-independent cues, screen-reader names and focus, and the legibility of a filled box on a small screen. Verify whether someone can discover how to turn a card without coaching.

Return the five highest-impact findings in order. For each, identify the screen, what the user is trying to do, evidence, a concrete change, and how to test it. Identify what already works and which findings require a physical iPhone, VoiceOver, or a future native build. Treat recommendations about CloudKit as proposals.

**Run locally with the full repository.** From the project root run `python3 share_server.py`. Open `http://127.0.0.1:4173/?demo=six-months` for a personal hand including a long verse, or `http://127.0.0.1:4173/?demo=family-year#friends` for four simulated year-long profiles with Book of Mormon and Doctrine and Covenants cards. With only this review folder, use the included images and flag interaction claims that require testing.
