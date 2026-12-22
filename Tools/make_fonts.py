"""Cut the two display fonts down to the characters the app shows and put them in Mezame/Resources.

Reads every Swift file, scenarios.json and the art script, so re-run it after changing any text.
Both fonts are under the SIL Open Font License 1.1 (Mezame/Resources/OFL.txt).
Run: python3 Tools/make_fonts.py   (needs fonttools; downloads the full fonts from Google Fonts)
"""
from pathlib import Path
import re, subprocess
from fontTools import subset
from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parents[1]
CACHE = ROOT / "build/fonts"
FONTS = {"ShipporiMinchoB1-ExtraBold": "Shippori+Mincho+B1:wght@800", "GrenzeGotisch-ExtraBold": "Grenze+Gotisch:wght@800"}


def curl(*args): return subprocess.run(["curl", "-sfS", *args], check=True, capture_output=True).stdout


CACHE.mkdir(parents=True, exist_ok=True)
sources = [*(ROOT / "Mezame").rglob("*.swift"), ROOT / "Mezame/Resources/scenarios.json", ROOT / "Tools/make_art.py"]
used = set("".join(p.read_text(encoding="utf-8") for p in sources)) | {chr(c) for c in range(0x20, 0x7F)}
used |= {chr(c) for c in range(0x3041, 0x30FF)} | set("、。「」『』〜ー…！？・（）　￥¥★─０１２３４５６７８９〇一二三四五六七八九十百千")
for name, family in FONTS.items():
    full = CACHE / f"{name}.ttf"
    if not full.exists():
        css = curl(f"https://fonts.googleapis.com/css2?family={family}").decode()
        full.write_bytes(curl(re.search(r"https://fonts\.gstatic\.com[^)]+", css).group()))
    font = TTFont(full)
    options = subset.Options(layout_features=["*"], name_IDs=["*"], notdef_outline=True, hinting=False)
    sub = subset.Subsetter(options)
    sub.populate(text="".join(sorted(used)) if "Mincho" in name else "0123456789:/ MEZAMEmezame")
    sub.subset(font)
    out = ROOT / "Mezame/Resources" / f"{name}.ttf"
    font.save(out)
    print(name, out.stat().st_size // 1024, "KB", len(font.getBestCmap()), "characters")
