"""Make the Dev app icons: the normal icons with an orange DEV band, so a build installed from Xcode
is easy to tell from the TestFlight one.   uv run --with pillow python ios/Tools/make_devicons.py
Debug builds use these; Release (TestFlight) builds use the plain icons."""
import shutil, glob, os
from PIL import Image, ImageDraw, ImageFont
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
FONT = "/System/Library/Fonts/Helvetica.ttc"

def band(im, frac=0.2, label="DEV"):
    im = im.convert("RGBA"); w, h = im.size
    bh = int(h * frac); d = ImageDraw.Draw(im)
    d.rectangle([0, h - bh, w, h], fill=(232, 112, 30, 255))
    f = ImageFont.truetype(FONT, int(bh * 0.7), index=1)
    box = d.textbbox((0, 0), label, font=f)
    d.text(((w - (box[2] - box[0])) / 2 - box[0], h - bh + (bh - (box[3] - box[1])) / 2 - box[1]), label, font=f, fill=(255, 255, 255, 255))
    return im

# iPhone: copy the icon set and put a band on the bottom of all three variants.
src = f"{ROOT}/MemoryVerse/Assets.xcassets/AppIcon.appiconset"; dst = f"{ROOT}/MemoryVerse/Assets.xcassets/AppIconDev.appiconset"
shutil.rmtree(dst, ignore_errors=True); shutil.copytree(src, dst)
for f in glob.glob(dst + "/*.png"):
    im = Image.open(f); band(im.convert("RGBA")).convert("RGB").save(f)

# Apple TV: copy the brand assets and put the band on the front layer, the one that sits on top.
base = f"{ROOT}/MemoryVerseTV/Assets.xcassets"
src = f"{base}/App Icon & Top Shelf Image.brandassets"; dst = f"{base}/App Icon & Top Shelf Image Dev.brandassets"
shutil.rmtree(dst, ignore_errors=True); shutil.copytree(src, dst)
# Stack names must differ from the plain icon's, or the asset compiler can't tell the two apart.
for size in ("Large", "Small"):
    os.rename(f"{dst}/App Icon - {size}.imagestack", f"{dst}/App Icon Dev - {size}.imagestack")
c = open(f"{dst}/Contents.json").read().replace("App Icon - ", "App Icon Dev - ")
open(f"{dst}/Contents.json", "w").write(c)
for f in glob.glob(dst + "/**/front*.png", recursive=True):
    im = Image.open(f).convert("RGBA"); w, h = im.size
    out = band(Image.new("RGBA", (w, h), (0, 0, 0, 0)), 0.2)
    out = Image.alpha_composite(im, out); out.save(f)
print("dev icons written")
