#!/usr/bin/env python3
"""Hymn tunes for the Apple TV music page. The notes come from public-domain hymn settings in the Mutopia Project
(https://www.mutopiaproject.org, each marked Public Domain). They are played here by the same synthesised harp as the
background loops, so nothing but the notes is borrowed. Also writes MemoryVerseTV/SongCatalog.swift.

Run:  uv run --with numpy --with mido python ios/Tools/make_hymns.py"""
import subprocess, sys, tempfile, wave, urllib.request
from pathlib import Path
import numpy as np, mido
sys.path.insert(0, str(Path(__file__).resolve().parent))
import make_music as mm

SR = mm.SR
ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "TVShared" / "Music"
CACHE = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(tempfile.gettempdir()) / "mv-hymn-midi"
CACHE.mkdir(parents=True, exist_ok=True)
BASE = "https://www.mutopiaproject.org/ftp/"

# id, title, tune line, mutopia path
HYMNS = [
    ("amazing-grace", "Amazing Grace", "Tune: New Britain, 1831", "Anonymous/new_britain/new_britain.mid"),
    ("come-thou-fount", "Come, Thou Fount of Every Blessing", "Tune: Nettleton, J. Wyeth, 1813", "WyethJ/nettleton/nettleton.mid"),
    ("abide-with-me", "Abide with Me", "Tune: Eventide, W. H. Monk, 1861", "MonkWH/eventide/eventide.mid"),
    ("holy-holy-holy", "Holy, Holy, Holy", "Tune: Nicaea, J. B. Dykes, 1861", "DykesJB/nicaea/nicaea.mid"),
    ("spirit-of-god", "The Spirit of God", "W. W. Phelps, 19th-century tune", "Anonymous/spirit-of-god-bellow-falls/spirit-of-god-bellow-falls.mid"),
    ("joy-to-the-world", "Joy to the World", "Tune: Antioch, after G. F. Handel", "HandelGF/antioch/antioch.mid"),
    ("silent-night", "Silent Night", "F. X. Gruber, 1818", "GruberFX/stille_nacht/stille_nacht.mid"),
    ("praise-to-the-lord", "Praise to the Lord, the Almighty", "Tune: Lobe den Herren, 1665", "Anonymous/lobe_den_Herren/lobe_den_Herren.mid"),
    ("nearer-my-god", "Nearer, My God, to Thee", "Tune: Bethany, L. Mason, 1856", "MasonL/nmgtt/nmgtt.mid"),
    ("blessed-assurance", "Blessed Assurance", "P. P. Knapp, 1873", "KnappPP/blessed_assurance/blessed_assurance.mid"),
    ("joyful-joyful", "Joyful, Joyful, We Adore Thee", "Tune: Hymn to Joy, Beethoven", "BeethovenLv/ode/ode.mid"),
    ("rock-of-ages", "Rock of Ages", "Tune: Toplady, T. Hastings", "HastingsT/TopLady/TopLady.mid"),
    ("trust-and-obey", "Trust and Obey", "D. B. Towner, 1887", "TownerDB/TrustAndObey/TrustAndObey.mid"),
    ("o-come-emmanuel", "O Come, O Come, Emmanuel", "Tune: Veni Emmanuel, 1856", "Traditional/veniemma/veniemma.mid"),
    ("shall-we-gather", "Shall We Gather at the River", "R. Lowry, 1864", "LowryR/hanson_place/hanson_place.mid"),
    ("redeemer-lives", "I Know That My Redeemer Lives", "Tune: Duke Street, J. Hatton", "HattonJ/DukeSt/DukeSt.mid"),
    ("o-god-our-help", "O God, Our Help in Ages Past", "Tune: St. Anne, W. Croft, 1708", "CroftW/st_anne/st_anne.mid"),
    ("how-firm", "How Firm a Foundation", "Tune: Foundation, c. 1787. Setting: Mutopia Project, CC BY-SA 2.0", "Traditional/Foundation/Foundation.mid"),
    ("come-almighty-king", "Come, Thou Almighty King", "Tune: Italian Hymn, F. de Giardini", "GiardiniFd/italian_hymn/italian_hymn.mid"),
]

def notes_of(path, slow=1.12, cap=105.0):
    mid = mido.MidiFile(str(path))
    t = 0.0; on = {}; notes = []
    for msg in mid:
        t += msg.time * slow
        if msg.type == "note_on" and msg.velocity > 0: on[(msg.channel, msg.note)] = t
        elif msg.type in ("note_off", "note_on"):
            k = (msg.channel, msg.note)
            if k in on: notes.append((on.pop(k), t, msg.note)); 
    notes.sort()
    # keep a single run of the tune: stop at the cap, then end on the next phrase gap
    if notes and notes[-1][1] > cap:
        cut = max((n[1] for n in notes if n[1] <= cap), default=cap)
        notes = [n for n in notes if n[0] < cut]
    return notes

def render(hid, notes):
    end = max(n[1] for n in notes)
    n = int(SR * (end + 5.0))
    x = np.zeros((2, n))
    def put(sig, at, pan):
        i = int(SR * at); j = min(n, i + len(sig))
        if i >= n: return
        x[0, i:j] += sig[: j - i] * (1 - pan) ** 0.5
        x[1, i:j] += sig[: j - i] * (1 + pan) ** 0.5
    starts = {}
    for s, e, m in notes: starts.setdefault(round(s, 2), []).append(m)
    for s, e, m in notes:
        top = m == max(starts[round(s, 2)])
        low = m == min(starts[round(s, 2)])
        vel = 0.95 if top else (0.62 if low else 0.45)
        dur = max(0.5, min(3.2, e - s + 0.5))
        pan = -0.25 + 0.5 * (m - 36) / 48
        put(mm.pluck(m, dur, vel), s, max(-0.5, min(0.5, pan)))
    x = mm.reverb(x, seconds=2.4, mix=0.3, seed=5)
    x[:, -int(SR * 3.5):] *= np.linspace(1, 0, int(SR * 3.5))
    x *= 0.5 / (np.abs(x).max() + 1e-9)
    pcm = (x.T * 32767).astype("<i2")
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as d:
        wav = Path(d) / f"{hid}.wav"
        with wave.open(str(wav), "wb") as w:
            w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
        subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", "64000", str(wav), str(OUT / f"hymn-{hid}.m4a")], check=True)
    return end + 3.5

def main():
    entries = []
    for hid, title, tune, path in HYMNS:
        f = CACHE / (hid + ".mid")
        if not f.exists():
            req = urllib.request.Request(BASE + path, headers={"User-Agent": "Mozilla/5.0"})
            f.write_bytes(urllib.request.urlopen(req, timeout=30).read())
        notes = notes_of(f)
        secs = render(hid, notes)
        print(hid, len(notes), "notes", f"{secs:.0f}s", (OUT / f"hymn-{hid}.m4a").stat().st_size // 1024, "KB")
        entries.append((hid, title, tune, int(secs)))
    loops = [("music-lobby", "Still Waters", "Gentle harp in D major. Plays while you pick games.", 54),
             ("music-focus", "Green Pastures", "Slow and spacious, for remembering.", 96),
             ("music-pulse", "Walking Together", "A little more movement, for timed rounds.", 80),
             ("music-wrap", "Evening Rest", "A short, warm ending.", 31)]
    sw = ["// Generated by ios/Tools/make_hymns.py. Do not edit by hand.", "import Foundation", "",
          "extension TVSong {", "    static let loops: [TVSong] = ["]
    for fid, t, d, s in loops: sw.append(f'        TVSong(id: "{fid}", file: "{fid}", title: "{t}", detail: "{d}", seconds: {s}, hymn: false),')
    sw += ["    ]", "    /// Public-domain hymn tunes (notes from the Mutopia Project), played on a synthesised harp.", "    static let hymns: [TVSong] = ["]
    for hid, t, tune, s in entries: sw.append(f'        TVSong(id: "hymn-{hid}", file: "hymn-{hid}", title: "{t}", detail: "{tune}", seconds: {s}, hymn: true),')
    sw += ["    ]", "}", ""]
    (ROOT / "MemoryVerseTV" / "SongCatalog.swift").write_text("\n".join(sw))

if __name__ == "__main__":
    main()
