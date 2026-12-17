#!/usr/bin/env python3
"""Convert the web app's .scripturepack archives into compact JSON the iOS app bundles.

Usage: python3 ios/Tools/convert_packs.py
Each pack becomes ios/MemoryVerse/Resources/Packs/<id>.json:
  {"id","title","abbreviation","books":[{"code","name","verses":[[chapter,verse,text],...]}]}
Text is cleaned exactly like the web app does (footnote marks, small caps, italics).
"""
import json, re, zipfile, pathlib

root = pathlib.Path(__file__).resolve().parents[2]
out = root / "ios/MemoryVerse/Resources/Packs"
out.mkdir(parents=True, exist_ok=True)

def clean(text):
    text = re.sub(r"\{n\|[^}]*\}", "", text)
    text = re.sub(r"\{(?:sc|i)\|([^{}]*)\}", r"\1", text)
    return re.sub(r"\\([{}\\])", r"\1", text)

for path in sorted((root / "assets").glob("*.scripturepack")):
    with zipfile.ZipFile(path) as z:
        meta = json.loads(z.read("manifest.json"))
        books = []
        for b in meta["books"]:
            name = f"books/{b['code']}.jsonl"
            if name not in z.namelist():
                continue
            verses = []
            for line in z.read(name).decode().splitlines():
                if not line.strip():
                    continue
                row = json.loads(line)
                if row.get("c") and row.get("v") and isinstance(row.get("text"), str):
                    verses.append([int(row["c"]), int(row["v"]), clean(row["text"])])
            books.append({"code": b["code"], "name": b["name"], "verses": verses})
    pack = {"id": meta["id"], "title": meta["title"], "abbreviation": meta.get("abbreviation") or meta["title"], "books": books}
    target = out / f"{meta['id']}.json"
    target.write_text(json.dumps(pack, ensure_ascii=False, separators=(",", ":")))
    print(target.name, sum(len(b["verses"]) for b in books), "verses", target.stat().st_size // 1024, "KB")
