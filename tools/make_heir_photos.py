#!/usr/bin/env python3
"""Vẽ 4 ảnh cho case ba người con trai (hình tự vẽ, không dùng asset ngoài). Cần Pillow.

Đặc điểm không đổi để suy luận: chiều cao (vạch thước), tai vểnh, sẹo đứt lông mày trái ảnh.
Đặc điểm đổi theo thời gian (bẫy): độ mập, màu da, kiểu tóc.
"""
from pathlib import Path
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent / "art" / "heirs"
INK = (40, 30, 22)


def draw(name, height, ears_out, scar, width, skin, long_hair):
    img = Image.new("RGB", (400, 600), (226, 214, 184))
    d = ImageDraw.Draw(img)
    for i in range(10):
        y = 60 + i * 50
        d.line([(0, y), (400, y)], fill=(178, 164, 132), width=3 if i % 2 == 0 else 1)
    top, floor, cx = 570 - height, 570, 200
    hw, hh = 62, 150
    shirt = (78, 96, 112)
    d.rectangle([cx - width, top + hh, cx + width, top + hh + 170], fill=shirt, outline=INK, width=4)
    for s in (-1, 1):
        x = cx + s * width // 2
        d.rectangle([x - 22, top + hh + 170, x + 22, floor], fill=(70, 62, 52), outline=INK, width=4)
        ex = cx + s * (hw + (14 if ears_out else -4))
        d.ellipse([ex - (22 if ears_out else 9), top + 52, ex + (22 if ears_out else 9), top + 108], fill=skin, outline=INK, width=4)
    d.ellipse([cx - hw, top + 10, cx + hw, top + hh], fill=skin, outline=INK, width=4)
    hair = (34, 26, 20)
    d.chord([cx - hw - 4, top, cx + hw + 4, top + (110 if long_hair else 70)], 180, 360, fill=hair)
    if long_hair:
        for s in (-1, 1):
            d.rectangle([cx + s * hw - 10, top + 40, cx + s * hw + 10, top + 75], fill=hair)
    for s in (-1, 1):
        d.line([(cx + s * 38, top + 66), (cx + s * 12, top + 66)], fill=INK, width=7)
        d.ellipse([cx + s * 25 - 6, top + 78, cx + s * 25 + 6, top + 90], fill=INK)
    if scar:
        d.line([(cx - 29, top + 55), (cx - 21, top + 77)], fill=skin, width=6)
    d.line([(cx, top + 88), (cx - 6, top + 112), (cx + 4, top + 114)], fill=INK, width=3)
    d.line([(cx - 20, top + 130), (cx + 20, top + 130)], fill=INK, width=4)
    d.rectangle([0, 0, 399, 599], outline=INK, width=8)
    img.save(OUT / f"{name}.png")


OUT.mkdir(parents=True, exist_ok=True)
FAIR, TAN = (238, 196, 160), (190, 136, 98)
draw("old", 460, True, True, 92, FAIR, True)
draw("a", 410, False, True, 92, FAIR, True)   # giống ảnh cũ nhất, nhưng thấp hơn và tai áp
draw("b", 460, True, True, 66, TAN, False)    # con trai thật: gầy, đen, tóc ngắn
draw("c", 510, True, False, 90, FAIR, True)   # cao hơn, không có sẹo
