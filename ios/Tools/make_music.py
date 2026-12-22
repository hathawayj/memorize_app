#!/usr/bin/env python3
"""Makes the quiet background music for game night: soft harp-like plucks over a slow pad, in the modal, hymn-like
chords of a psalter. Four loops (lobby, focus, pulse, wrap). Everything is synthesised here, so there is nothing to license.

Run:  uv run --with numpy python ios/Tools/make_music.py
Writes ios/TVShared/Music/*.m4a (needs macOS afconvert)."""
import subprocess, sys, tempfile, wave
from pathlib import Path
import numpy as np

SR = 44100
OUT = Path(__file__).resolve().parent.parent / "TVShared" / "Music"

def hz(m): return 440.0 * 2 ** ((m - 69) / 12)

def pluck(m, dur, vel=1.0):
    t = np.arange(int(SR * dur)) / SR
    f = hz(m)
    y = np.zeros_like(t)
    for k in range(1, 8):
        amp = 1.0 / k ** 1.35
        decay = 1.6 + 1.1 * k          # higher partials die sooner, like a string
        y += amp * np.exp(-decay * t / max(dur, 0.1) * 2.2) * np.sin(2 * np.pi * f * k * (1 + 0.0004 * k * k) * t)
    y *= np.minimum(1, t / 0.004)     # soft attack
    y *= np.exp(-t * 0.9)             # ring out
    return vel * y / 2.2

def pad(notes, dur, vel=1.0):
    t = np.arange(int(SR * dur)) / SR
    y = np.zeros_like(t)
    for i, m in enumerate(notes):
        f = hz(m)
        for det in (-0.0015, 0.0, 0.0015):
            y += np.sin(2 * np.pi * f * (1 + det) * t + i) * 0.5
        y += 0.15 * np.sin(2 * np.pi * f * 2 * t)
    env = np.minimum(1, t / (dur * 0.35)) * np.minimum(1, (dur - t) / (dur * 0.35))
    return vel * y * env / max(1, len(notes)) * 0.6

def reverb(x, seconds=2.8, mix=0.34, seed=1):
    rng = np.random.default_rng(seed)
    n = int(SR * seconds)
    ir = rng.standard_normal((2, n)) * np.exp(-np.arange(n) / (SR * seconds / 5.5))
    ir[:, :int(SR * 0.02)] *= np.linspace(0, 1, int(SR * 0.02))
    out = np.zeros_like(x)
    size = 1 << int(np.ceil(np.log2(x.shape[1] + n)))
    for c in range(2):
        wet = np.fft.irfft(np.fft.rfft(x[c], size) * np.fft.rfft(ir[c], size), size)[: x.shape[1]]
        out[c] = (1 - mix) * x[c] + mix * wet * (np.abs(x[c]).max() / (np.abs(wet).max() + 1e-9)) * 1.4
    return out

def render(name, chords, bar, melody_rate, pad_gain, pluck_gain, scale, seed, bars_repeat=2, tail=4.0, loop=True, root_bass=True):
    rng = np.random.default_rng(seed)
    total = bar * len(chords) * bars_repeat
    n = int(SR * (total + tail))
    x = np.zeros((2, n))
    def put(sig, at, pan=0.0):
        i = int(SR * at); j = min(n, i + len(sig))
        if i >= n: return
        x[0, i:j] += sig[: j - i] * (1 - pan) ** 0.5
        x[1, i:j] += sig[: j - i] * (1 + pan) ** 0.5
    for r in range(bars_repeat):
        for ci, (bass, tones) in enumerate(chords):
            start = (r * len(chords) + ci) * bar
            put(pad(tones + [bass - 12], bar + 1.8, pad_gain), start - 0.9 if start > 0 else start)
            if root_bass: put(pluck(bass - 12, bar, 0.55 * pluck_gain), start, -0.15)
            # a rolled chord, then wandering notes of the scale
            for k, m in enumerate(tones):
                put(pluck(m, 2.2, 0.5 * pluck_gain), start + 0.08 * k + 0.05, rng.uniform(-0.5, 0.5))
            t = start + bar * 0.25
            note = rng.choice(tones) + 12
            while t < start + bar - 0.4:
                if rng.random() < melody_rate:
                    cand = [s for s in scale if abs(s - note) <= 5] or scale
                    note = int(rng.choice(cand))
                    put(pluck(note, 2.0, rng.uniform(0.35, 0.75) * pluck_gain), t, rng.uniform(-0.6, 0.6))
                t += bar / 8
    x = reverb(x)
    if loop:  # fold the reverb tail back onto the start so the loop has no seam
        body = int(SR * total)
        x[:, : n - body] += x[:, body:]
        x = x[:, :body]
        fade = int(SR * 0.01); x[:, :fade] *= np.linspace(0, 1, fade); x[:, -fade:] *= np.linspace(1, 0, fade)
    else:
        x[:, -int(SR * 2.5):] *= np.linspace(1, 0, int(SR * 2.5))
    x *= 0.55 / (np.abs(x).max() + 1e-9)
    OUT.mkdir(parents=True, exist_ok=True)
    pcm = (x.T * 32767).astype("<i2")
    with tempfile.TemporaryDirectory() as d:
        wav = Path(d) / f"{name}.wav"
        with wave.open(str(wav), "wb") as w:
            w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
        subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", "112000", str(wav), str(OUT / f"{name}.m4a")], check=True)
    print(name, f"{total:.0f}s", (OUT / f"{name}.m4a").stat().st_size // 1024, "KB")

def scale_from(root, steps, lo=60, hi=88):
    return [m for m in range(lo, hi) if (m - root) % 12 in steps]

MAJ_PENT = [0, 2, 4, 7, 9]
DORIAN = [0, 2, 3, 5, 7, 9, 10]
LYDIAN = [0, 2, 4, 6, 7, 9, 11]

# (bass, [chord tones]) in MIDI
D_MAJ = [(50, [62, 66, 69]), (47, [62, 66, 71]), (43, [62, 67, 71]), (45, [61, 64, 69])]          # D  Bm  G  A
G_MAJ = [(43, [59, 62, 67]), (52, [59, 64, 67]), (48, [60, 64, 67]), (50, [62, 66, 69])]          # G  Em  C  D
D_DOR = [(50, [62, 65, 69]), (43, [62, 67, 71]), (46, [62, 65, 70]), (48, [60, 64, 67])]          # Dm G Bb C
C_MAJ = [(48, [60, 64, 67]), (41, [60, 65, 69]), (43, [59, 62, 67]), (48, [60, 64, 67, 72])]      # C  F  G  C

if __name__ == "__main__":
    render("music-lobby", D_MAJ, 6.0, 0.55, 0.8, 1.0, scale_from(62, [m % 12 for m in [0, 2, 4, 7, 9]]), seed=7, bars_repeat=3)
    render("music-focus", G_MAJ, 8.0, 0.22, 1.0, 0.7, scale_from(67, MAJ_PENT), seed=21, bars_repeat=3)
    render("music-pulse", D_DOR, 5.0, 0.7, 0.7, 0.9, scale_from(62, DORIAN), seed=33, bars_repeat=4)
    render("music-wrap", C_MAJ, 6.5, 0.45, 0.9, 1.0, scale_from(60, MAJ_PENT), seed=44, bars_repeat=1, loop=False, tail=5.0)
