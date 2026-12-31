"""Innenraum-Oberflächen nach art/cabin.webp: Leder, Wurzelholz, Sitzstoff, Himmel, Teppich, genähtes Vinyl.
Ein Kanal: Helligkeit, die der Shader zugleich als Höhe für das Relief nutzt. Aufruf im Projektordner: python tools/blender/cabin.py"""
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as blur, map_coordinates
from scipy.spatial import cKDTree
N = 1024
rng = np.random.default_rng(7)
Y, X = np.mgrid[0:N, 0:N].astype(float)
def noise(s, sx=None):
    a = blur(rng.standard_normal((N, N)), (s, sx or s), mode='wrap')
    return a / a.std()
def fbm(s, n=5):
    return sum(noise(max(s / 2**k, .5)) * .55**k for k in range(n))
def cells(count, k=2):
    p = rng.random((count, 2)) * N
    d, i = cKDTree(p, boxsize=N).query(np.stack([Y.ravel(), X.ravel()], 1), k=k, workers=2)
    return d.reshape(N, N, k), i.reshape(N, N, k)[..., 0]
def warp(a, dx, dy):
    return map_coordinates(a, [(Y + dy) % N, (X + dx) % N], order=1, mode='wrap')
def norm(a, contrast):
    a = (a - a.mean()) / a.std()
    return np.clip(.5 + a * contrast, .04, .98)
def leather():
    d, i = cells(15000)
    grain = np.clip((d[..., 1] - d[..., 0]) / 3.4, 0, 1) ** .6
    grain = warp(grain, noise(3) * 1.2, noise(3) * 1.2) * (.85 + .3 * rng.random(15000)[i])
    f, _ = cells(240)
    fold = np.exp(-((f[..., 1] - f[..., 0]) / 2.2) ** 2)
    fold = warp(fold, noise(14) * 9, noise(14) * 9) * (noise(60) > .3)
    return norm(grain * 1.0 - blur(fold, 1.2) * 1.0 + fbm(90) * .13, .105)
def burl():
    # Ruhige Maserung mit dichten, feinen Jahresringen und wenigen Augen statt breiter Streifen
    f = X / N * 7 + fbm(120, 4) * .62
    eyes, _ = cells(26, 1)
    f += np.exp(-(eyes[..., 0] / 30) ** 2) * 1.6
    rings = .5 + .5 * np.sin(f * 2 * np.pi * 2)
    fine = .5 + .5 * np.sin(f * 2 * np.pi * 9 + noise(5) * .5)
    pores = np.clip(noise(5, .7) - 1.7, 0, 1)
    a = blur(rings, 1.0) * .42 + fine * .17 + fbm(70) * .09 + noise(1, 1) * .02
    return norm(a - pores * .35 - np.exp(-(eyes[..., 0] / 6) ** 2) * .7, .125)
def tweed():
    p = 8
    a, b = X / p, Y / p
    w = ((np.floor(a) + np.floor(b)) % 4 < 2)
    warpy = np.sin((a % 1) * np.pi) ** .6
    wefty = np.sin((b % 1) * np.pi) ** .6
    t = np.where(w, warpy, wefty)
    tint = np.where(w, rng.standard_normal(N // p)[(X // p).astype(int)], rng.standard_normal(N // p)[(Y // p).astype(int)])
    return norm(t * 1.0 + tint * .11 + noise(.8) * .13 + fbm(80) * .10 + np.where(w, .18, -.18), .13)
def felt():
    a = noise(.7, 2.2) + noise(2.2, .7)
    p = 32
    hole = np.exp(-(((X + (Y // p % 2) * p / 2) % p - p / 2) ** 2 + (Y % p - p / 2) ** 2) / 7.0)
    return norm(a * .10 - hole * 1.5 + fbm(110) * .05, .075)
def carpet():
    d, i = cells(26000)
    loop = np.clip(1 - d[..., 0] / 5.2, 0, 1) ** .7
    return norm(loop + rng.standard_normal(26000)[i] * .16 + fbm(70) * .22, .15)
def vinyl():
    p = N // 8
    u = (X % p) / p
    roll = np.sin(u * np.pi) ** .42
    d, _ = cells(17000)
    grain = np.clip((d[..., 1] - d[..., 0]) / 3.2, 0, 1)
    seam = np.minimum(u, 1 - u) * p
    stitch = np.exp(-((seam - 7) / 1.7) ** 2) * (np.sin(Y / N * 2 * np.pi * 42) > -.35)
    return norm(roll * 1.25 + grain * .20 + stitch * .55 + fbm(90) * .10 + noise(26, 3) * .04, .085)
im = np.concatenate([f() for f in (leather, burl, tweed, felt, carpet, vinyl)])
Image.fromarray((im * 255).astype('uint8')).convert('RGB').save('art/cabin.webp', quality=82, method=6)
