# Library: KJV only, and import your own scriptures

Status: **design, with the converter tried.** Drafted December 2026. It follows word-aligned's
`plans/ebook-import.md` and its Library, adapted for memorizing.

## Decisions

- **Bundle only the King James Version** (public domain). The 1920 Book of Mormon and 1921 D&C come out of the app.
- **Import the rest:** `.scripturepack` files, and the Latter-day Saint e-books (EPUB), directly in the app.
- **Nothing is downloaded by the app.** The person saves the file from the publisher and hands it to MemoryVerse
  (Choose file, or Share from Files and Safari). The app converts it on the phone and keeps it. Nothing is
  uploaded.
- **Cards keep their own text.** A card stores its verse, so removing or replacing a pack never blanks a card or a
  widget. Existing cards from the old bundled packs keep working.

## What was tried (17 December 2026)

The four Latter-day Saint EPUBs download without sign-in from `media.ldscdn.org`, and word-aligned's
`lds2biblepack.js` converted them in Node in about two seconds:

| File | Size | Result |
| --- | --- | --- |
| Book of Mormon | 5 MB | 15 books, 6,604 verses → `lds-bom-2013-en` |
| Doctrine and Covenants and Pearl of Great Price | 2 MB | 2 + 5 books, 3,693 + 635 verses → `lds-dc-2013-en`, `lds-pogp-2013-en` |
| Old Testament | 3 MB | 39 books ┐ 66 books, 31,102 verses → `bible-kjv-2013-en` (KJV with LDS footnotes) |
| New Testament | 1 MB | 27 books ┘ |

Notes for the build:

- **Footnote markers.** Verse text carries markers such as `{n|1NE.1.1.a}`. The app must strip them for the card and
  the game, and keep them only if we later show footnotes.
- **The 2013 Bible text is the KJV.** It is the same words as the bundled KJV with footnotes and the church's
  spelling choices; the pack has its own id so it never replaces the bundled one.
- **Rights.** The text and footnotes are © Intellectual Reserve, Inc., for personal use. Another reason to bundle
  nothing: each person imports their own copy.
- **Links break.** Keep the links in one list in the code and test them now and then. The download page is
  `churchofjesuschrist.org/study/manual/translations-and-downloads/languages/english`.
- Pack files from `hathawayj.github.io/lds-aligned` and `bible-aligned` use the same `.scripturepack` format (a zip
  with `manifest.json` and `books/<CODE>.jsonl`; see word-aligned's `biblepack/FORMAT.md`), so reading one is
  simple and does not need the EPUB converter.

## Import

### Ways in
1. **Library → Add scripture.** Choose file (`.scripturepack` or `.epub`).
2. **Share / Open in.** From Files, Safari downloads, or Messages, tap Share → MemoryVerse. The app registers the
   `.scripturepack` and `.epub` types.
3. **Drag and drop** on iPad is not in scope (iPhone only).

### Flow

| Step | Screen |
| --- | --- |
| 1 | **Add scripture**: sources with an Open button each (see Sources), and Choose file. |
| 2 | **Reading…** a progress bar: "Book of Mormon, 6,604 verses". It runs in the background so the app stays usable. |
| 3 | **Check** (see below). |
| 4 | **Added**: "Book of Mormon (2013) added. Open it" or "Add D&C and Pearl of Great Price too". |

### Sources (links, shown as Open buttons)

| Source | Offers | Starts |
| --- | --- | --- |
| Church of Jesus Christ (churchofjesuschrist.org) | Book of Mormon, D&C and Pearl of Great Price, Old Testament, New Testament (EPUB) | Off until the person turns it on, or imports one |
| hathawayj.github.io/lds-aligned | `.scripturepack` files | Off |
| hathawayj.github.io/bible-aligned | `.scripturepack` files | Off |
| Your own file | Any `.scripturepack` | Always |

Open launches Safari; Safari saves the file; the person chooses it or shares it back. One source per row, with its
rights line ("© Intellectual Reserve, Inc. For your own use.") shown under the buttons.

### Checks (from word-aligned)

1. It is a pack or an EPUB the app recognises.
2. It is a book on record (or any valid `.scripturepack`).
3. Every expected book is present (extras are left out).
4. Verses per chapter match the canon's numbering (for LDS packs, the 2013 numbering).
5. The finished pack passes the pack validator.

If a check fails, the app says what is wrong ("This looks like the Old Testament, but Genesis is cut off") and adds
nothing. Never replace a pack that came with the app.

### Where packs live

`Application Support/Packs/<id>.scripturepack`, read on demand and cached. They are excluded from backup if large
and are **not** stored in iCloud (the rights allow your own use only). The settings page lists installed packs with
size, verse count and a Remove button; removing keeps all cards.

## The Library view

The current Library is a pack menu plus book and chapter menus over a flat verse list. It works, but it has no
sense of place and too many taps. The new Library follows word-aligned's shelf idea, in the app's paper look.

### Home: the shelf

- **Your scriptures** as a row of book spines (one per installed pack), tinted by canon: King James (included),
  then anything imported. Tap to open.
- **Continue** at the top: the last place you were reading (book, chapter, scroll) so you resume in one tap.
- **Add scripture** is the last spine, dashed, opening the import flow.
- A **search box** at the top: type a reference ("Alma 32:21", "Ps 23") to jump there, or words to search the text of
  every installed pack.

### Pack: books
A grid of books grouped by section (Old Testament, New Testament; Book of Mormon, D&C, Pearl of Great Price),
with a chapter count under each name. Big tap targets, no pickers.

### Book: chapters
A grid of chapter numbers. A dot marks chapters that have a verse in your box. Long books scroll smoothly.

### Chapter: verses
- Verse text in the paper face, one verse per row, large enough to read at a glance.
- **Select a range**: tap one verse, tap another to extend, and the range highlights. A sticky bar at the bottom
  says **Add 3 verses** (or **Add 1 verse**), with the start date shown ("starts today").
- **In your box** is marked on each filed verse, replacing the Add button, so the list is not a wall of buttons.
- **Chapter** is one tap: "Add the whole chapter" with a confirmation of how many verses and over how many days.
- **Read-aloud** (the phone's voice) for a verse, and **Translations** (a segmented control or menu) when the same
  book is in two packs, so you can compare and add from either.
- Next and previous chapter with a swipe, and the same buttons.

### Smoothness checklist
- Remember the last place, per pack.
- Never show an empty state: with only the KJV installed, the shelf has one spine and a clear Add scripture.
- Lazy-load books and chapters; the whole Bible must open in under a second.
- Dynamic Type everywhere; every control has an accessibility label and at least 44 pt.
- Haptic tick on select, a soft one on add.
- Offline always: no network calls in the Library.
- Add scripture progress can be left; it completes in the background and a banner confirms.

## Build order

1. **KJV only**: remove the 1920 BOM and 1921 D&C from the bundle and `PackLibrary.ids`; make `PackLibrary` read
   from the bundle *and* `Application Support/Packs`.
2. **Read a `.scripturepack`** (zip + manifest + jsonl) and strip note markers. Add the document types.
3. **The Library shelf, books, chapters, verses and range select.**
4. **Add scripture screen** with Choose file, Share-in, progress, the checks and the results.
5. **EPUB conversion** by running word-aligned's converters in a hidden web view, so we reuse them unchanged.
   Time and memory need measuring on a real phone (Node used about 260 to 290 MB for all four).
6. **Sources list** with the links and rights lines; installed-packs list with Remove.
7. A test with the four EPUBs from 17 December 2026 and a `.scripturepack` from each site.

## Open questions

- Do the Church EPUBs open in Books on iPhone when tapped in Safari? If so, Share from Books must offer
  MemoryVerse. Try this first on a real phone (word-aligned has this as an untried step too).
- Footnotes: not shown in the first version. Show them later as a long-press on a word?
- Should the game and cards use the 2013 LDS text or the bundled 1769 KJV for the Bible when both are present? The
  person chooses per card (edition is on the card).
