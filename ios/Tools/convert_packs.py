#!/usr/bin/env python3
"""Convert the web app's .scripturepack archives into compact JSON the iOS app bundles.

Usage: python3 ios/Tools/convert_packs.py [pack-file-stem ...]   (only the KJV ships: pass "kjv")
A verse whose row has "blocks" instead of "text" (the last verse of 14 Bible books, which carries a colophon such as
"The End of the Prophets") takes its first block as the verse and drops the rest.
Each pack becomes ios/MemoryVerse/Resources/Packs/<id>.json:
  {"id","title","abbreviation","books":[{"code","name","verses":[[chapter,verse,text],...]}]}
Text is cleaned exactly like the web app does (footnote marks, small caps, italics).
"""
import json, re, sys, zipfile, pathlib

root = pathlib.Path(__file__).resolve().parents[2]
out = root / "ios/MemoryVerse/Resources/Packs"
out.mkdir(parents=True, exist_ok=True)

def clean(text):
    text = re.sub(r"\{n\|[^}]*\}", "", text)
    text = re.sub(r"\{(?:sc|i)\|([^{}]*)\}", r"\1", text)
    return re.sub(r"\\([{}\\])", r"\1", text)

for path in sorted((root / "assets").glob("*.scripturepack")):
    if sys.argv[1:] and path.stem not in sys.argv[1:]:
        continue
    with zipfile.ZipFile(path) as z:
        meta = json.loads(z.read("manifest.json"))
        books = []
        for b in meta["books"]:
            name = f"books/{b['code']}.jsonl"
            if name not in z.namelist():
                continue
            rows = [json.loads(line) for line in z.read(name).decode().splitlines() if line.strip()]
            rows = [r for r in rows if r.get("c") and r.get("v")]
            verses = [[int(r["c"]), int(r["v"]), clean(r["text"])] for r in rows if isinstance(r.get("text"), str)]
            have = {(v[0], v[1]) for v in verses}
            for r in rows:
                key = (int(r["c"]), int(r["v"]))
                blocks = [x for x in r.get("blocks") or [] if x.get("type") == "prose" and x.get("text")]
                # Psalm 119 letter headings also arrive as block rows beside the real verse, so only fill gaps.
                if not isinstance(r.get("text"), str) and blocks and key not in have:
                    verses.append([key[0], key[1], clean(blocks[0]["text"])]); have.add(key)
            verses.sort(key=lambda v: (v[0], v[1]))
            books.append({"code": b["code"], "name": b["name"], "verses": verses})
    pack = {"id": meta["id"], "title": meta["title"], "abbreviation": meta.get("abbreviation") or meta["title"], "books": books}
    target = out / f"{meta['id']}.json"
    target.write_text(json.dumps(pack, ensure_ascii=False, separators=(",", ":")))
    print(target.name, sum(len(b["verses"]) for b in books), "verses", target.stat().st_size // 1024, "KB")
