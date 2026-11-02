"""Draw the 1024px app icon: night ink, a thin magic circle, the gold horizon and a rising dot.

Run: uv run --no-project --with pillow python -I Tools/make_icon.py
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "Mezame" / "Resources" / "Assets.xcassets" / "AppIcon.appiconset" / "AppIcon.png"
S = 4  # supersample
W = 1024 * S
NIGHT = (11, 14, 26)
GOLD = (227, 190, 116)

img = Image.new("RGB", (W, W), NIGHT)
d = ImageDraw.Draw(img)
cx, cy = W // 2, int(W * 0.5)

# faint stars
for x, y, r, a in [(0.18, 0.2, 5, 120), (0.8, 0.16, 6, 150), (0.86, 0.36, 4, 90), (0.3, 0.12, 4, 80), (0.12, 0.42, 4, 70)]:
    c = tuple(int(NIGHT[i] + (238 - NIGHT[i]) * a / 255) for i in range(3))
    d.ellipse([x * W - r * S, y * W - r * S, x * W + r * S, y * W + r * S], fill=c)

# magic circle: outer ring + dashed inner ring
R = int(W * 0.33)
d.ellipse([cx - R, cy - R, cx + R, cy + R], outline=GOLD, width=5 * S)
import math
r2 = int(R * 0.82)
for k in range(60):
    a0 = k * 6
    d.arc([cx - r2, cy - r2, cx + r2, cy + r2], a0, a0 + 2.2, fill=tuple(int(v * 0.8) for v in GOLD), width=4 * S)

# horizon line through the centre, with the rising dot
hy = cy + int(R * 0.18)
left, right = int(W * 0.12), int(W * 0.88)
dot_x = cx + int(R * 0.34)
gap = 34 * S
d.line([left, hy, dot_x - gap, hy], fill=GOLD, width=5 * S)
d.line([dot_x + gap, hy, right, hy], fill=GOLD, width=5 * S)

# glow under the dot
glow = Image.new("RGB", (W, W), (0, 0, 0))
gd = ImageDraw.Draw(glow)
gr = 120 * S
gd.ellipse([dot_x - gr, hy - gr, dot_x + gr, hy + gr], fill=(90, 72, 36))
glow = glow.filter(ImageFilter.GaussianBlur(60 * S))
img = Image.composite(img, img, Image.new("L", (W, W), 255))
img = Image.blend(img, Image.fromarray(__import__("numpy").clip(
    __import__("numpy").asarray(img, dtype="int32") + __import__("numpy").asarray(glow, dtype="int32"), 0, 255).astype("uint8")), 1.0)
d = ImageDraw.Draw(img)
dr = 20 * S
d.ellipse([dot_x - dr, hy - dr, dot_x + dr, hy + dr], fill=GOLD)

img = img.resize((1024, 1024), Image.LANCZOS)
OUT.parent.mkdir(parents=True, exist_ok=True)
img.save(OUT)
print("wrote", OUT)
