#!/usr/bin/env python3
"""Vẽ giấy sổ tay và kẹp giấy cho Sổ manh mối (art/ui/). Không dùng asset ngoài.
Chạy: python3 tools/make_ui_art.py   (cần numpy, Pillow)
"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art", "ui")
os.makedirs(OUT, exist_ok=True)
W, H = 516, 596


def smooth(t):
    return t * t * (3 - 2 * t)


def tnoise(h, w, cy, cx, seed):
    rng = np.random.default_rng(seed)
    g = rng.random((cy + 1, cx + 1))
    ys = np.arange(h) / h * cy
    xs = np.arange(w) / w * cx
    y0 = np.floor(ys).astype(int)
    x0 = np.floor(xs).astype(int)
    fy = smooth(ys - y0)[:, None]
    fx = smooth(xs - x0)[None, :]
    a = g[np.ix_(y0, x0)]
    b = g[np.ix_(y0, x0 + 1)]
    c = g[np.ix_(y0 + 1, x0)]
    d = g[np.ix_(y0 + 1, x0 + 1)]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def fbm(h, w, cy, cx, seed, octaves=4):
    out = np.zeros((h, w))
    amp, tot = 1.0, 0.0
    for o in range(octaves):
        out += amp * tnoise(h, w, cy * 2 ** o, cx * 2 ** o, seed + o * 13)
        tot += amp
        amp *= 0.5
    return out / tot


def page(side: str, seed: int):
    """side = 'left' (gáy ở mép phải) hoặc 'right' (gáy ở mép trái)."""
    base = np.array([0.935, 0.895, 0.78])
    n = fbm(H, W, 3, 3, seed, 5)
    fib = tnoise(H, W, 220, 160, seed + 5)
    img = base[None, None, :] * (0.93 + 0.10 * n + 0.04 * (fib - 0.5))[..., None]
    yy, xx = np.mgrid[0:H, 0:W]
    # ố vàng dần về mép giấy
    ex = np.minimum(xx, W - 1 - xx) / (W / 2)
    ey = np.minimum(yy, H - 1 - yy) / (H / 2)
    edge = np.clip(np.minimum(ex, ey) * 5.0, 0, 1)
    tint = np.array([0.80, 0.66, 0.42])
    img = img * (1 - (1 - edge[..., None]) * 0.10) + tint[None, None, :] * (1 - edge[..., None]) * 0.10
    # bóng ở gáy sách: tối dần về phía gáy
    d = (W - 1 - xx) if side == "left" else xx
    gutter = np.clip(1 - d / 78.0, 0, 1) ** 2
    img = img * (1 - 0.34 * gutter[..., None])
    # vài đốm ố
    rng = np.random.default_rng(seed + 9)
    spots = np.zeros((H, W))
    for _ in range(9):
        cx, cy = int(rng.integers(30, W - 30)), int(rng.integers(30, H - 30))
        r = int(rng.integers(5, 17))
        spots += np.exp(-(((xx - cx) ** 2 + (yy - cy) ** 2) / (2 * r * r))) * rng.uniform(0.04, 0.10)
    img = img * (1 - spots[..., None]) + np.array([0.55, 0.38, 0.2])[None, None, :] * spots[..., None]
    pil = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8), "RGB").convert("RGBA")
    # vòng cà phê mờ ở góc ngoài phía dưới
    ring = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    rd = ImageDraw.Draw(ring)
    cx = 120 if side == "left" else W - 130
    cy = H - 110
    for k, a in enumerate((70, 40, 20)):
        rd.ellipse([cx - 52 + k, cy - 50 + k, cx + 52 - k, cy + 50 - k], outline=(112, 74, 38, a), width=4 - k)
    ring = ring.filter(ImageFilter.GaussianBlur(1.1))
    pil = Image.alpha_composite(pil, ring)
    # mép cuốn giấy: vài đường mảnh sát mép ngoài tạo cảm giác xếp nhiều trang
    dr = ImageDraw.Draw(pil)
    for k, a in enumerate((60, 40, 25)):
        x = (3 + k * 2) if side == "left" else (W - 4 - k * 2)
        dr.line([(x, 4), (x, H - 5)], fill=(90, 70, 45, a), width=1)
    dr.line([(4, H - 4 - 2), (W - 5, H - 4 - 2)], fill=(90, 70, 45, 35), width=1)
    pil.convert("RGB").save(os.path.join(OUT, f"paper_{side}.png"), optimize=True)
    print("wrote", f"paper_{side}.png")


def paperclip():
    s = 4
    w, h = 44 * s, 118 * s
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    col = (150, 156, 168, 255)
    hi = (214, 220, 232, 255)
    lw = 4 * s

    def loop(x0, y0, x1, y1, color, width):
        r = (x1 - x0) / 2
        d.arc([x0, y0, x1, y0 + 2 * r], 180, 360, fill=color, width=width)
        d.line([(x0, y0 + r), (x0, y1 - r)], fill=color, width=width)
        d.line([(x1, y0 + r), (x1, y1 - r)], fill=color, width=width)
        d.arc([x0, y1 - 2 * r, x1, y1], 0, 180, fill=color, width=width)

    # ba vòng lồng nhau của kẹp giấy
    loop(6 * s, 4 * s, 38 * s, 100 * s, col, lw)           # vòng ngoài
    loop(13 * s, 20 * s, 31 * s, 112 * s, col, lw)         # vòng trong
    d.line([(31 * s, 40 * s), (31 * s, 108 * s)], fill=col, width=lw)
    # ánh kim
    loop(6 * s + lw // 3, 4 * s, 38 * s - lw // 3, 100 * s, hi, max(2, lw // 4))
    im = im.resize((w // s, h // s), Image.LANCZOS)
    # đổ bóng nhẹ xuống giấy
    sh = Image.new("RGBA", im.size, (0, 0, 0, 0))
    alpha = im.split()[3].point(lambda v: int(v * 0.35))
    sh.paste((20, 14, 8, 255), (0, 0), alpha)
    sh = sh.filter(ImageFilter.GaussianBlur(2.2))
    canvas = Image.new("RGBA", (im.size[0] + 8, im.size[1] + 8), (0, 0, 0, 0))
    canvas.alpha_composite(sh, (5, 6))
    canvas.alpha_composite(im, (0, 0))
    canvas.save(os.path.join(OUT, "paperclip.png"), optimize=True)
    print("wrote paperclip.png", canvas.size)


if __name__ == "__main__":
    page("left", 101)
    page("right", 202)
    paperclip()
