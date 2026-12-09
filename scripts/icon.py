#!/usr/bin/env python3
"""앱 아이콘(1024×1024)을 그린다: 밤빛 석판 위의 3×3 마방진, 가운데 5만 금빛."""
import pathlib
from PIL import Image, ImageDraw, ImageFont

S = 4  # 슈퍼샘플링
N = 1024 * S
NIGHT, SLATE = (22, 25, 35), (38, 42, 56)
PARCHMENT, GOLD, INK = (238, 227, 200), (227, 174, 74), (30, 28, 34)

img = Image.new("RGB", (N, N), NIGHT)
d = ImageDraw.Draw(img)

margin = int(N * 0.13)
gap = int(N * 0.028)
tile = (N - 2 * margin - 2 * gap) // 3
pad = int(N * 0.035)
d.rounded_rectangle([margin - pad, margin - pad, N - margin + pad, N - margin + pad], radius=int(N * 0.06), fill=SLATE)

font = None
for path in ["/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
             "/System/Library/Fonts/Supplemental/Arial Bold.ttf"]:
    if pathlib.Path(path).exists():
        font = ImageFont.truetype(path, int(tile * 0.58))
        break

square = [4, 9, 2, 3, 5, 7, 8, 1, 6]
for i, value in enumerate(square):
    x = margin + (i % 3) * (tile + gap)
    y = margin + (i // 3) * (tile + gap)
    d.rounded_rectangle([x, y + 10 * S, x + tile, y + tile + 10 * S], radius=int(tile * 0.16), fill=(12, 13, 20))
    d.rounded_rectangle([x, y, x + tile, y + tile], radius=int(tile * 0.16), fill=GOLD if value == 5 else PARCHMENT)
    d.text((x + tile / 2, y + tile / 2), str(value), fill=INK, font=font, anchor="mm")

out = pathlib.Path(__file__).resolve().parent.parent / "Mabangjin/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
img.resize((1024, 1024), Image.LANCZOS).save(out)
print(out)
