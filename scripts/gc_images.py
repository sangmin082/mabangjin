#!/usr/bin/env python3
"""Game Center 업적 그림(512×512 PNG)을 그린다. store/gamecenter/<art>.png

    python3 scripts/gc_images.py
"""
import json
import math
import pathlib

from PIL import Image, ImageDraw, ImageFont

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "store" / "gamecenter"
S = 512
NIGHT = (24, 27, 38)
SLATE = (38, 42, 58)
GOLD = (222, 178, 92)
GOLD_LIGHT = (246, 216, 140)
GOLD_DARK = (164, 120, 52)
RED = (214, 92, 72)
GREEN = (108, 168, 102)
PAPER = (240, 228, 200)
WOOD = (130, 84, 52)
WOOD_DARK = (92, 58, 36)


def font(size):
    for name in ("DejaVuSans-Bold.ttf", "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"):
        try:
            return ImageFont.truetype(name, size)
        except OSError:
            pass
    return ImageFont.load_default()


def base():
    img = Image.new("RGB", (S, S), NIGHT)
    d = ImageDraw.Draw(img)
    # 은은한 원판과 금테
    for r in range(230, 0, -6):
        t = r / 230
        color = tuple(int(SLATE[i] * (1 - t * 0.35) + NIGHT[i] * t * 0.35) for i in range(3))
        d.ellipse([S / 2 - r, S / 2 - r, S / 2 + r, S / 2 + r], fill=color)
    d.ellipse([26, 26, S - 26, S - 26], outline=GOLD_DARK, width=10)
    d.ellipse([40, 40, S - 40, S - 40], outline=GOLD, width=4)
    return img, d


def star(d, cx, cy, r, fill, inner=0.42):
    pts = []
    for k in range(10):
        a = k * math.pi / 5 - math.pi / 2
        rr = r if k % 2 == 0 else r * inner
        pts.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
    d.polygon(pts, fill=fill)


def label(d, text, y=340, size=74, fill=GOLD_LIGHT):
    f = font(size)
    w = d.textlength(text, font=f)
    d.text(((S - w) / 2 + 3, y + 4), text, font=f, fill=(0, 0, 0))
    d.text(((S - w) / 2, y), text, font=f, fill=fill)


def path(d, number):
    # 구불구불한 점선 길과 깃발
    pts = [(130, 400), (200, 330), (300, 360), (360, 280), (300, 210), (330, 150)]
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        steps = 6
        for i in range(steps):
            t = i / steps
            x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
            d.ellipse([x - 9, y - 9, x + 9, y + 9], fill=PAPER)
    d.ellipse([110, 380, 150, 420], fill=GREEN)
    d.line([(330, 160), (330, 70)], fill=WOOD_DARK, width=10)
    d.polygon([(335, 70), (410, 95), (335, 120)], fill=RED)
    # 왼쪽 위 빈 곳에 숫자
    f = font(92 if number < 100 else 76)
    text = str(number)
    w = d.textlength(text, font=f)
    x = 175 - w / 2
    d.text((x + 3, 104), text, font=f, fill=(0, 0, 0))
    d.text((x, 100), text, font=f, fill=GOLD_LIGHT)


def crown(d):
    d.polygon([(130, 330), (110, 180), (190, 250), (256, 150), (322, 250), (402, 180), (382, 330)], fill=GOLD)
    d.polygon([(256, 150), (322, 250), (402, 180), (382, 330), (256, 330)], fill=GOLD_DARK)
    d.rectangle([130, 330, 382, 372], fill=GOLD_DARK)
    for x, c in ((180, RED), (256, (110, 150, 230)), (332, GREEN)):
        d.ellipse([x - 18, 334, x + 18, 368], fill=c)
    for x, y in ((110, 180), (256, 150), (402, 180)):
        d.ellipse([x - 16, y - 16, x + 16, y + 16], fill=GOLD_LIGHT)


def stars(d, count):
    if count == 1:
        star(d, 256, 250, 150, GOLD)
        star(d, 256, 250, 70, GOLD_LIGHT)
    elif count == 2:
        star(d, 190, 270, 100, GOLD_DARK)
        star(d, 320, 230, 120, GOLD)
        for x, y in ((150, 140), (380, 380), (120, 360)):
            star(d, x, y, 18, GOLD_LIGHT)
    else:
        star(d, 160, 300, 90, GOLD_DARK)
        star(d, 352, 300, 90, GOLD_DARK)
        star(d, 256, 220, 120, GOLD)
        star(d, 256, 220, 50, GOLD_LIGHT)


def flame(d, days):
    d.polygon([(256, 80), (350, 220), (360, 320), (300, 400), (212, 400), (152, 320), (170, 210), (220, 250)], fill=RED)
    d.polygon([(256, 190), (310, 280), (300, 360), (256, 390), (212, 360), (205, 290)], fill=GOLD)
    label(d, str(days), y=290, size=80, fill=PAPER)


def hourglass(d):
    d.rectangle([150, 100, 362, 130], fill=WOOD)
    d.rectangle([150, 382, 362, 412], fill=WOOD)
    d.rectangle([160, 130, 176, 382], fill=WOOD_DARK)
    d.rectangle([336, 130, 352, 382], fill=WOOD_DARK)
    d.polygon([(190, 135), (322, 135), (266, 256), (322, 377), (190, 377), (246, 256)], fill=(205, 225, 235))
    d.polygon([(215, 170), (297, 170), (256, 250)], fill=GOLD)
    d.polygon([(256, 300), (310, 370), (202, 370)], fill=GOLD)
    d.line([(256, 250), (256, 330)], fill=GOLD, width=5)


def versus(d):
    d.rounded_rectangle([90, 170, 240, 320], 22, fill=PAPER)
    d.rounded_rectangle([272, 170, 422, 320], 22, fill=RED)
    f = font(100)
    d.text((136, 186), "1", font=f, fill=NIGHT)
    d.text((314, 186), "2", font=f, fill=PAPER)
    d.polygon([(275, 90), (220, 260), (262, 260), (232, 420), (308, 230), (266, 230), (300, 90)], fill=GOLD_LIGHT)


def medal(d):
    d.polygon([(170, 70), (230, 70), (290, 230), (230, 230)], fill=RED)
    d.polygon([(342, 70), (282, 70), (222, 230), (282, 230)], fill=(170, 70, 56))
    d.ellipse([136, 190, 376, 430], fill=GOLD)
    d.ellipse([170, 224, 342, 396], fill=GOLD_DARK)
    d.ellipse([180, 234, 332, 386], fill=GOLD)
    label(d, "10", y=262, size=80, fill=NIGHT)


def weekly(d):
    # 깃발과 다섯 칸 판
    d.line([(256, 250), (256, 80)], fill=WOOD_DARK, width=12)
    d.polygon([(262, 80), (380, 115), (262, 152)], fill=RED)
    d.rounded_rectangle([96, 250, 416, 390], 22, fill=WOOD)
    d.rounded_rectangle([96, 350, 416, 390], 16, fill=WOOD_DARK)
    for i in range(5):
        x = 116 + i * 60
        d.rounded_rectangle([x, 272, x + 50, 340], 10, fill=GOLD if i < 5 else PAPER)
        d.rounded_rectangle([x, 272, x + 50, 290], 8, fill=GOLD_LIGHT)
    star(d, 256, 205, 30, GOLD_LIGHT)


def draw(art):
    img, d = base()
    if art.startswith("path"):
        path(d, int(art[4:]))
    elif art == "crown":
        crown(d)
    elif art.startswith("star"):
        stars(d, int(art[4:]))
    elif art.startswith("flame"):
        flame(d, int(art[5:]))
    elif art == "hourglass":
        hourglass(d)
    elif art == "vs":
        versus(d)
    elif art == "medal":
        medal(d)
    elif art == "weekly":
        weekly(d)
    else:
        raise SystemExit(f"그림 없음: {art}")
    return img


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    data = json.load(open(ROOT / "store" / "gamecenter.json"))
    for item in data["achievements"]:
        draw(item["art"]).save(OUT / f"{item['art']}.png", dpi=(72, 72))
    print(f"{len(data['achievements'])}개 그림을 그렸습니다")


if __name__ == "__main__":
    main()
