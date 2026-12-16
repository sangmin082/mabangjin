#!/usr/bin/env python3
"""앱 아이콘(1024×1024)을 그린다: 한지 빛 종이 위에 찍힌 붉은 도장, 도장 안은 3×3 마방진(낙서).
앱 안의 LogoSeal과 같은 그림이다."""
import pathlib
from PIL import Image, ImageDraw, ImageFont

S = 4  # 슈퍼샘플링
N = 1024 * S
PAPER, SEAL = (243, 238, 228), (184, 58, 42)

img = Image.new("RGB", (N, N), PAPER)
d = ImageDraw.Draw(img)

# 도장: 아이콘의 약 74%, 살짝 둥근 사각형
side = int(N * 0.74)
x0 = (N - side) // 2
y0 = (N - side) // 2
d.rounded_rectangle([x0, y0, x0 + side, y0 + side], radius=int(side * 0.1), fill=SEAL)

font = None
for path in ["/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf",
             "/System/Library/Fonts/Supplemental/Georgia Bold.ttf"]:
    if pathlib.Path(path).exists():
        font = ImageFont.truetype(path, int(side * 0.2))
        break

cell = side * 0.26
start = x0 + (side - 3 * cell) / 2
square = [4, 9, 2, 3, 5, 7, 8, 1, 6]
for i, value in enumerate(square):
    cx = start + (i % 3 + 0.5) * cell
    cy = y0 + (side - 3 * cell) / 2 + (i // 3 + 0.5) * cell
    d.text((cx, cy), str(value), fill=PAPER, font=font, anchor="mm")

# 도장 안쪽의 가는 테두리
inset = int(side * 0.055)
d.rounded_rectangle([x0 + inset, y0 + inset, x0 + side - inset, y0 + side - inset],
                    radius=int(side * 0.06), outline=PAPER, width=int(side * 0.012))

out = pathlib.Path(__file__).resolve().parent.parent / "Mabangjin/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
img.resize((1024, 1024), Image.LANCZOS).save(out)
print(out)
