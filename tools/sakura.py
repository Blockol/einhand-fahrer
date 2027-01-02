"""Malt den Atlas der Kirschbäume (art/sakura.webp) aus den Laubbäumen in art/forest.webp. Aufruf: python tools/sakura.py"""
import numpy as np
from PIL import Image, ImageFilter

rng = np.random.default_rng(7)
src = Image.open("art/forest.webp").convert("RGBA")
out = Image.new("RGBA", (2048, 2048), (0, 0, 0, 0))


def petal(size, col, turn):
    """Eine kleine Blüte aus fünf Blättern."""
    n = 4
    s = size * n
    y, x = np.mgrid[0:s, 0:s] / (s - 1) * 2 - 1
    a = np.arctan2(y, x) + turn
    r = np.hypot(x, y)
    edge = 0.62 + 0.34 * np.abs(np.cos(a * 2.5)) ** 0.7
    alpha = np.clip((edge - r) * s * 0.3, 0, 1)
    shade = 0.80 + 0.28 * np.clip(r, 0, 1)
    rgb = np.clip(np.asarray(col)[None, None] * shade[..., None], 0, 255)
    heart = r < 0.17
    rgb[heart] = rgb[heart] * 0.55 + np.array((176, 74, 98)) * 0.45
    im = np.dstack([rgb, alpha * 255]).astype(np.uint8)
    return Image.fromarray(im, "RGBA").resize((size, size), Image.LANCZOS)


def tree(box, size, tones, count, low=0.66):
    im = src.crop(box).resize(size, Image.LANCZOS)
    a = np.asarray(im).astype(float)
    r, g, b, al = [a[..., i] for i in range(4)]
    h, w = al.shape
    yy = np.arange(h)[:, None] / h
    leaf = np.clip((g - r * 0.99) / 9.0 + 0.5, 0, 1) * (yy < low + 0.06)
    light = (r * 0.3 + g * 0.6 + b * 0.1) / 255.0
    # Rinde: dunkel, leicht grau-violett
    bark = light[..., None] * np.array([150, 122, 120]) * 0.95
    lo, mid, hi = [np.array(t, float) for t in tones]
    t = np.clip((light - 0.10) / 0.42, 0, 1)[..., None]
    pink = np.where(t < 0.5, lo + (mid - lo) * t * 2, mid + (hi - mid) * (t * 2 - 1))
    rgb = bark + (pink - bark) * leaf[..., None]
    base = Image.fromarray(np.dstack([np.clip(rgb, 0, 255), al]).astype(np.uint8), "RGBA")
    # Dichte Blütenwolken: viele kleine Blüten, unten im Schatten zuerst, oben hell zuletzt.
    mask = Image.fromarray((leaf * al).astype(np.uint8)).filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(7))
    m = np.asarray(mask).astype(float) / 255.0
    m[:, :14] = m[:, -14:] = 0
    m[:14] = 0
    m[int(h * low):] = 0
    ys, xs = np.nonzero(m > 0.32)
    pick = rng.choice(len(ys), count)
    blur = np.asarray(Image.fromarray((t[..., 0] * al).astype(np.uint8)).filter(ImageFilter.GaussianBlur(10))).astype(float) / 255.0
    spots = sorted(zip(ys[pick], xs[pick]), key=lambda q: blur[q[0], q[1]] + rng.normal() * 0.12)
    for y, x in spots:
        k = np.clip(blur[y, x] * 1.25 + rng.normal() * 0.13 + 0.38 - y / h * 0.85, 0, 1)
        col = lo + (mid - lo) * k * 2 if k < 0.5 else mid + (hi - mid) * (k * 2 - 1)
        d = int(rng.integers(12, 23))
        base.alpha_composite(petal(d, col, rng.random() * 6.28), (int(np.clip(x - d / 2, 0, w - d)), int(np.clip(y - d / 2, 0, h - d))))
    return base


PINK = ((150, 62, 98), (236, 140, 172), (255, 218, 228))
PALE = ((168, 92, 122), (244, 176, 198), (255, 238, 242))
out.paste(tree((0, 1030, 720, 1790), (970, 1024), PINK, 5200), (0, 0))
out.paste(tree((720, 1030, 1440, 1790), (970, 1024), PINK, 5200), (1000, 0))
out.paste(tree((720, 1030, 1440, 1790), (900, 950), PALE, 4600), (0, 1040))
out.paste(tree((1440, 1030, 1940, 1450), (700, 588), PINK, 1700, 0.86), (1000, 1040))
out.save("art/sakura.webp", quality=90, method=4, exact=True)
bg = Image.new("RGB", out.size, (120, 150, 170))
bg.paste(out, (0, 0), out)
import sys
if len(sys.argv) > 1:
    bg.resize((1000, 1000)).save(sys.argv[1])
