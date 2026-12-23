"""אייקון: שתי בועות שיחה, שאלה ותשובה. שימוש: python tools/icon.py"""
from pathlib import Path
from PIL import Image, ImageDraw
S = 2
W = 1024 * S
im = Image.new("RGB", (W, W))
d = ImageDraw.Draw(im)
for y in range(W):
    t = y / W
    d.line([(0, y), (W, y)], fill=tuple(int(a + (b - a) * t) for a, b in zip((59, 13, 143), (209, 14, 110))))
def bubble(box, color, tail):
    d.rounded_rectangle([v * S for v in box], 130 * S, fill=color)
    d.polygon([(x * S, y * S) for x, y in tail], fill=color)
bubble((110, 150, 700, 540), (255, 210, 63), [(210, 500), (190, 670), (380, 530)])
bubble((330, 500, 914, 830), (255, 255, 255), [(720, 790), (840, 930), (840, 790)])
for x in (270, 405, 540):
    d.ellipse([(x-42)*S, 303*S, (x+42)*S, 387*S], fill=(59, 13, 143))
for x0, x1, h in ((440, 480, 60), (520, 560, 140), (600, 640, 200), (680, 720, 120), (760, 800, 70)):
    d.rounded_rectangle([x0*S, (665-h/2)*S, x1*S, (665+h/2)*S], 20*S, fill=(209, 14, 110))
im.resize((1024, 1024), Image.LANCZOS).save(Path(__file__).resolve().parent.parent / "Assets.xcassets/AppIcon.appiconset/icon.png")
