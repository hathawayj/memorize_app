# Recommended verse sets and chapters

Written for: the app's maintainer, and anyone checking where the lists came from.

Data: [`ios/MemoryVerse/Resources/Recommended.json`](../ios/MemoryVerse/Resources/Recommended.json). Shown in the app under Library → Recommended.

## What it holds

200 verse sets (OT 40, NT 50, Book of Mormon 50, D&C 35, Pearl of Great Price 25), ordered strongest-first within each volume. Each has a theme line and the sources that back it. Plus top chapters: 25 each for OT, NT, Book of Mormon and D&C. The Pearl of Great Price has only 15 chapters in all (Moses 1, 3–8; Abraham 1–5; JS–Matthew 1; JS–History 1; Articles of Faith 1), so all 15 are listed.

## What "usage" means here (read this first)

No dataset of how often people memorize or read each passage, across all five volumes, exists. These lists are built from proxies:

| Source tag | What it is | Covers |
|---|---|---|
| `sm2018` | Seminary 100 Doctrinal Mastery passages (2018 edition, archived) | All volumes |
| `sm2003` | Older Scripture Mastery list, 25 per course (2003) | All volumes |
| `conference` | Most-cited verses in General Conference: BYU *Religious Educator* 17:3 (BoM citations by the First Presidency and Twelve, 1965–2014: Mosiah 3:19, 3 Ne 27:27, Moro 10:32, 2 Ne 31:20, Alma 41:10…); a blog tally of "most quoted" (Moses 1:39, Matt 11:28, Mosiah 18:9, JS–H 1:17…); a 2015 post on the Scripture Citation Index (1971–2013) | Mostly BoM, NT, PoGP, D&C 20/121 |
| `popular` | Bible Gateway 2025 top 100 read, Memverse top verses, BibleMemory.com top-10 memorized | Bible only |

Tag counts: sm2018 86, sm2003 86, popular 53, conference 20. 36 sets have no tag. These are editorial picks (well-loved passages the sources miss) and rank below tagged ones.

## Method

1. Candidate pool of about 240 passages from the sources above plus my own picks.
2. Within each volume, rank by how many sources back it; ties keep canonical order. Cut to the quota.
3. Chapters are an editorial pick informed by the same sources (chapters containing many set verses, plus well-known story chapters). They are **not** counted from data.
4. Every set and chapter was checked against the real text (bundled KJV and the Church EPUB packs) and exists there.

## Limits

- Conference counts come from different date ranges and methods (quotes vs references) and cannot be added together. I did not invent or merge counts, and the file has none.
- The D&C and Pearl of Great Price have the thinnest data. I found no per-verse ranking for them beyond the mastery lists and a few conference favorites. A reported ranking (D&C 88 most cited chapter) was not confirmed.
- The 2018 Seminary list is archived; I did not find the Church's current list. Swap it in if you have one.
- The Bible lists use NIV or ESV wording for popularity. The app uses KJV.
- Bundled KJV is missing 14 verses against the standard 31,102, including Malachi 4:6 (the set "Malachi 4:5-6" needs the imported KJV 2013 pack or a fix to the bundle).

## In the app

Library → Recommended lists each loaded volume's sets and chapters. Tap to choose, then add. Items whose text is not in a loaded pack are hidden, and a set missing a verse in one edition falls back to another loaded edition. Cards remember how they were added ("Recommended set", "Library · whole chapter" and so on), shown in Box → Edit box.
