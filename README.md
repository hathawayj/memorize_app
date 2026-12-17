# MemoryVerse

This `main` branch is the redesign (modern card stack: bottom tab bar, tools under the card, swipe to turn, month/date chips for the box, dark mode). The original Codex build is on the `codex-original` branch.

Also on `main`: a Done button and completion banner for the daily hand, a first-run welcome, "Needs work" recall ratings that bring a card back the next day, a Blanks difficulty stepper, search results that jump straight to the card, card Manage (move or remove), month stepper with a collapsible divider tray, a plainer sharing summary, turn-taking prompts in Practice together, and Settings for text size and light/dark.

Run the local app with `python3 share_server.py`, then open `http://127.0.0.1:4173/`. Keep using the same origin to retain profiles, boxes and imported packs. Each profile imports its own packs. Cards include the scripture text and edition.

## Sharing

Open the initials button and choose **Sharing & received cards**. Send a snapshot to another local profile or use **Another device** to send a self-contained `.memoryverse` file. Recipients open the file under **Received cards**. Copying a card starts a new practice record.

Weekly shares contain verses practiced from Monday through Sunday. Box shares contain scripture, and box-and-progress shares also contain start dates and recorded study dates. The original six-month example contains simulated practice history.

**Always share my week** gives another local profile a live view, or creates a revocable bearer link for another device. Anyone holding the link can read that week's update. Each active sender publishes changes while MemoryVerse is running. Recipients can reopen the weekly entry for the latest update. Stopping the link prevents further reads. Previously saved copies are independent.

For cross-device weekly links, host the app and `/api/week` together on a reachable HTTPS origin. The local preview binds to loopback. A deployment needs persistent storage for the SQLite database, HTTPS termination and request limits appropriate to the host. Use `--store` to choose the database path and `--bind` and `--port` to configure the listener. The weekly link service uses random read and write tokens. It stores the current weekly payload and token hashes. Profile libraries, boxes and full-history shares remain on the device unless explicitly sent.
