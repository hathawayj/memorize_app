# MemoryVerse for iPhone

Native SwiftUI app plus WidgetKit widgets. The web app in the parent folder is the design reference.

## Build and run

```sh
brew install xcodegen          # once
cd ios
xcodegen generate              # creates MemoryVerse.xcodeproj from project.yml
open MemoryVerse.xcodeproj     # pick an iPhone simulator, press Run
```

Launch arguments (Scheme → Run → Arguments) for quick looks: `-sampleData` fills a year of simulated history, `-tab box` opens a tab (`hand`, `box`, `quiz`, `library`), `-widgetGallery` shows every widget layout inside the app.

To run on a device, set your Team under Signing & Capabilities for both targets. The App Group `group.com.hathawayj.memoryverse` must be available to your team (change it in `project.yml`, `Shared/Store.swift` if you use another id).

## What is here

| Piece | Notes |
|---|---|
| Hand | Swipe cards, wrap for more rounds, Read / Blanks / Initials / Recall, Done button, 10-second auto review, "Needs work" returns tomorrow |
| Box | Walnut tray, month dividers and date strip, stack depth that grows with your cards, search, manage (move or remove) |
| Quiz | Reviewed verses, needs-work first, first-word hint, reveal and rate |
| Library | KJV, Book of Mormon (1920) and D&C (1921) bundled as JSON, add a verse or a chapter (one verse per day) |
| Profiles | Several on one device, appearance override |
| Widgets | Today's verse (small, medium, large, Lock Screen rectangular and inline, with an interactive Done button on medium and large), Hand progress (small ring, Lock Screen circular gauge) |

The app and the widgets share one JSON file in the App Group container (`Shared/Store.swift`). The widget's Done button runs `CountCardIntent`, which updates that file and reloads the timelines. Scheduling lives in `Shared/Schedule.swift`, a port of `schedule.mjs`.

Scripture packs are generated from the web app's `.scripturepack` files with `python3 ios/Tools/convert_packs.py`.

## Not done yet

Family sharing (boxes, hands, share files, weekly links), iCloud sync, reminders, iPad layouts and an Apple Watch app.
