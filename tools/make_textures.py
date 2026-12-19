#!/usr/bin/env python3
"""Sinh các texture lát được (seamless) cho môi trường nhà phố. Không dùng asset ngoài,
nên không dính giấy phép: mọi ảnh trong art/textures/ đều do script này vẽ ra.

Chạy:  python3 tools/make_textures.py      (cần numpy, Pillow)
Mỗi ảnh ghi rõ nó phủ bao nhiêu mét ở HouseDecor (scripts/house_decor.gd).
"""
import os
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art", "textures")
os.makedirs(OUT, exist_ok=True)
S = 256


def smooth(t):
    return t * t * (3 - 2 * t)


def tnoise(h, w, cy, cx, seed):
    """Value noise lát được: lưới cy x cx ô, nội suy mượt, bọc vòng."""
    rng = np.random.default_rng(seed)
    g = rng.random((cy, cx))
    ys = np.arange(h) / h * cy
    xs = np.arange(w) / w * cx
    y0 = np.floor(ys).astype(int)
    x0 = np.floor(xs).astype(int)
    fy = smooth(ys - y0)[:, None]
    fx = smooth(xs - x0)[None, :]
    y1 = (y0 + 1) % cy
    x1 = (x0 + 1) % cx
    y0 %= cy
    x0 %= cx
    a = g[np.ix_(y0, x0)]
    b = g[np.ix_(y0, x1)]
    c = g[np.ix_(y1, x0)]
    d = g[np.ix_(y1, x1)]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def fbm(h, w, cy, cx, seed, octaves=4):
    out = np.zeros((h, w))
    amp, total = 1.0, 0.0
    for o in range(octaves):
        out += amp * tnoise(h, w, cy * 2 ** o, cx * 2 ** o, seed + o * 17)
        total += amp
        amp *= 0.5
    return out / total


def save(name, arr):
    arr = np.clip(arr, 0, 1)
    Image.fromarray((arr * 255 + 0.5).astype(np.uint8), "RGB").save(os.path.join(OUT, name), optimize=True)
    print("wrote", name)


def col(r, g, b):
    return np.array([r, g, b], dtype=float)


def floor_wood():
    """Ván sàn dọc, 6 tấm ngang qua 2 m."""
    img = np.zeros((S, S, 3))
    rng = np.random.default_rng(3)
    n = 6
    edges = [round(i * S / n) for i in range(n + 1)]
    base = col(0.50, 0.32, 0.18)
    for i in range(n):
        x0, x1 = edges[i], edges[i + 1]
        # mỗi tấm gồm 2 đoạn nối đầu, lệch nhau theo tấm
        joint = int(rng.integers(40, S - 40))
        for seg, (y0, y1) in enumerate([(0, joint), (joint, S)]):
            tone = 1.0 + (rng.random() - 0.5) * 0.22
            tint = col(1.0 + (rng.random() - 0.5) * 0.06, 1.0, 1.0 - (rng.random() - 0.5) * 0.08)
            w = x1 - x0
            grain = fbm(S, w, 3, 18, int(rng.integers(1, 9999)), 3)[y0:y1]
            fine = tnoise(S, w, 2, 60, int(rng.integers(1, 9999)))[y0:y1]
            shade = 0.82 + 0.30 * grain + 0.10 * (fine - 0.5)
            img[y0:y1, x0:x1] = (base * tone * tint)[None, None, :] * shade[..., None]
            if y0 > 0:
                img[y0:y0 + 2, x0:x1] *= 0.45
        img[:, x0:x0 + 2] *= 0.40
        img[:, x1 - 1:x1] *= 1.12
        # vài vết đinh
        for _ in range(2):
            ny = int(rng.integers(10, S - 10))
            img[ny:ny + 2, x0 + 4:x0 + 6] *= 0.5
    img[:, S - 2:] *= 0.4
    save("floor_wood.png", img)


def floor_tile():
    """Gạch men caro 2x2 (mỗi ô 1 m), kem và xanh ngọc, có vữa và vết mòn."""
    img = np.zeros((S, S, 3))
    cream = col(0.52, 0.47, 0.38)
    teal = col(0.13, 0.29, 0.31)
    half = S // 2
    for j in range(2):
        for i in range(2):
            c = cream if (i + j) % 2 == 0 else teal
            img[j * half:(j + 1) * half, i * half:(i + 1) * half] = c
    n1 = fbm(S, S, 4, 4, 11, 4)
    n2 = tnoise(S, S, 64, 64, 12)
    img *= (0.88 + 0.22 * n1 + 0.06 * (n2 - 0.5))[..., None]
    # bóng loáng nhẹ ở góc trên-trái mỗi ô
    yy, xx = np.mgrid[0:S, 0:S]
    ly = (yy % half) / half
    lx = (xx % half) / half
    img *= (1.0 + 0.10 * (1 - (lx + ly) / 2) - 0.05)[..., None]
    grout = col(0.30, 0.28, 0.25)
    for k in (0, half):
        img[k:k + 3, :] = grout
        img[:, k:k + 3] = grout
    # một vết nứt mảnh
    rng = np.random.default_rng(5)
    x, y = 150, 20
    for _ in range(70):
        img[y % S, x % S] *= 0.45
        x += int(rng.integers(-1, 2))
        y += 1
    save("floor_tile.png", img)


def floor_yard():
    """Nền sân: tấm bê tông 1.5 m, rêu và cỏ trong khe, phủ 3 m."""
    rng = np.random.default_rng(21)
    conc = col(0.33, 0.33, 0.31)
    grass = col(0.22, 0.38, 0.22)
    grass2 = col(0.16, 0.29, 0.18)
    soil = col(0.30, 0.24, 0.18)
    n1 = fbm(S, S, 3, 3, 31, 4)
    n2 = tnoise(S, S, 48, 48, 32)
    img = conc[None, None, :] * (0.86 + 0.26 * n1 + 0.08 * (n2 - 0.5))[..., None]
    half = S // 2
    gap = np.zeros((S, S))
    for k in (0, half):
        gap[k - 5:k + 5, :] = 1
        gap[:, k - 5:k + 5] = 1
    gap = np.clip(gap * (0.6 + 0.8 * tnoise(S, S, 10, 10, 33)), 0, 1)
    patch = np.clip((fbm(S, S, 3, 3, 34, 4) - 0.50) * 6, 0, 1)
    green = np.clip(gap * 1.2 + patch, 0, 1)
    gmix = grass[None, None, :] * (0.8 + 0.4 * tnoise(S, S, 32, 32, 35))[..., None]
    gmix = gmix * 0.7 + grass2[None, None, :] * 0.3 * (n2[..., None])
    img = img * (1 - green[..., None]) + gmix * green[..., None]
    img = img * (1 - 0.35 * gap[..., None]) + soil[None, None, :] * 0.35 * gap[..., None]
    save("floor_yard.png", img)


def wall_paper():
    """Giấy dán tường sọc kem ố vàng, phủ 1 m."""
    w = 128
    img = np.zeros((w, w, 3))
    a = col(0.74, 0.60, 0.44)
    b = col(0.69, 0.55, 0.40)
    xs = np.arange(w)
    stripe = ((xs // 16) % 2)[None, :].repeat(w, 0)
    img = np.where(stripe[..., None] == 0, a, b)
    # đường chỉ mảnh và hoạ tiết thoi nhỏ
    for x in range(0, w, 16):
        img[:, x] = col(0.55, 0.42, 0.30)
    yy, xx = np.mgrid[0:w, 0:w]
    dx = np.abs((xx % 16) - 8)
    dy = np.abs((yy % 32) - 16)
    diamond = (dx + dy * 0.5 < 3.2)
    img = np.where(diamond[..., None], img * 0.90, img)
    n = fbm(w, w, 2, 2, 41, 3)
    img = img * (0.92 + 0.16 * n)[..., None]
    Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8), "RGB").save(os.path.join(OUT, "wall_paper.png"), optimize=True)
    print("wrote wall_paper.png")


def wall_plaster():
    """Vữa tường loang ố, có vệt nước chảy từ trên xuống; trung tính để nhuộm theo phòng, phủ 2 m."""
    base = col(0.86, 0.84, 0.78)
    n1 = fbm(S, S, 3, 3, 51, 4)
    n2 = tnoise(S, S, 80, 80, 52)
    streak = fbm(S, S, 1, 14, 53, 3)
    v = 0.84 + 0.22 * n1 + 0.06 * (n2 - 0.5) - 0.16 * np.clip((streak - 0.55) * 3, 0, 1)
    img = base[None, None, :] * v[..., None]
    rng = np.random.default_rng(54)
    for _ in range(2):  # vết nứt chân chim
        x, y = int(rng.integers(0, S)), int(rng.integers(0, S))
        for _ in range(60):
            img[y % S, x % S] *= 0.55
            x += int(rng.integers(-1, 2))
            y += int(rng.integers(0, 2))
    save("wall_plaster.png", img)


def wall_tile():
    """Gạch ốp men xanh ngọc 8x8 viên, phủ 1 m."""
    teal = col(0.24, 0.46, 0.46)
    n = 8
    t = S // n
    rng = np.random.default_rng(61)
    img = np.zeros((S, S, 3))
    for j in range(n):
        for i in range(n):
            tone = 0.92 + rng.random() * 0.16
            img[j * t:(j + 1) * t, i * t:(i + 1) * t] = teal * tone
    yy, xx = np.mgrid[0:S, 0:S]
    ly = (yy % t) / t
    lx = (xx % t) / t
    img *= (1.0 + 0.16 * np.clip(1 - (lx + ly) * 1.1, 0, 1))[..., None]
    img *= (0.94 + 0.10 * fbm(S, S, 3, 3, 62, 3))[..., None]
    grout = col(0.62, 0.62, 0.56)
    for k in range(n):
        img[k * t:k * t + 2, :] = grout
        img[:, k * t:k * t + 2] = grout
    save("wall_tile.png", img)


def wall_wood():
    """Ván ốp chân tường gỗ tối, 8 tấm dọc trên 1 m."""
    img = np.zeros((S, S, 3))
    rng = np.random.default_rng(71)
    n = 8
    edges = [round(i * S / n) for i in range(n + 1)]
    base = col(0.34, 0.20, 0.11)
    for i in range(n):
        x0, x1 = edges[i], edges[i + 1]
        tone = 0.9 + rng.random() * 0.2
        w = x1 - x0
        grain = fbm(S, w, 2, 10, int(rng.integers(1, 9999)), 3)
        img[:, x0:x1] = (base * tone)[None, None, :] * (0.82 + 0.34 * grain)[..., None]
        img[:, x0:x0 + 3] *= 0.35
        img[:, x1 - 1:x1] *= 1.15
    save("wall_wood.png", img)


if __name__ == "__main__":
    floor_wood()
    floor_tile()
    floor_yard()
    wall_paper()
    wall_plaster()
    wall_tile()
    wall_wood()
