"""Malt den Geldschein (art/bill.webp): oben der Schein, darunter Papierkanten und Banderole. Aufruf im Projektordner."""
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from scipy.ndimage import gaussian_filter as blur
rng = np.random.default_rng(7); S = 2; W, H, N = 1024, 1024, 544
def fbm(h, w, s):
    o = np.zeros((h, w))
    for k in range(5):
        a = blur(rng.standard_normal((h, w)), max(s / 2 ** k, .6)); o += a / a.std() * .55 ** k
    return o
ink = Image.new('L', (W * S, N * S), 0); d = ImageDraw.Draw(ink); w, h = W * S, N * S
font = lambda n, z: ImageFont.truetype('C:/Windows/Fonts/' + n, z * S)
def rect(m, t, v=255): d.rectangle([m * S, m * S, w - m * S, h - m * S], outline=v, width=t * S)
rect(26, 7); rect(40, 2); rect(82, 3)
def curve(f, n, v=150, t=2):
    p = [f(q) for q in np.linspace(0, 1, n)]; d.line([(x * S, y * S) for x, y in p], fill=v, width=t)
# Guillochen im Rahmen und als Grund
for ph in np.linspace(0, 2 * np.pi, 5, endpoint=False):
    for y in (61, N - 61): curve(lambda t: (46 + t * (W - 92), y + 15 * np.sin(t * 74 + ph)), 1500, 190)
    for x in (61, W - 61): curve(lambda t: (x + 15 * np.sin(t * 38 + ph), 46 + t * (N - 92)), 900, 190)
for k in range(26):
    curve(lambda t: (90 + t * (W - 180), N / 2 + (k - 13) * 14 + 13 * np.sin(t * 21 + k * .55)), 600, 46)
for cx in (212, W - 212):
    for a in np.linspace(0, np.pi, 18, endpoint=False):
        curve(lambda t: (cx + np.cos(t * 2 * np.pi) * 84 * np.cos(a) - np.sin(t * 2 * np.pi) * 34 * np.sin(a), N / 2 + np.cos(t * 2 * np.pi) * 84 * np.sin(a) + np.sin(t * 2 * np.pi) * 34 * np.cos(a)), 160, 170)
    d.ellipse([(cx - 46) * S, (N / 2 - 46) * S, (cx + 46) * S, (N / 2 + 46) * S], fill=0, outline=230, width=5)
    d.text((cx * S, N / 2 * S), '1', font=font('ROCKB.TTF', 74), fill=255, anchor='mm')
# Mitte: Straße in die Berge, Kaktus, Sonne
cx, cy, rx, ry = W / 2, N / 2 + 6, 158, 150
v = Image.new('L', ink.size, 0); q = ImageDraw.Draw(v); P = lambda *a: [(x * S, y * S) for x, y in a]
q.rectangle([(cx - rx) * S, (cy - ry) * S, (cx + rx) * S, (cy + ry) * S], fill=26)
for i in range(22): y = cy - ry + i * 8; q.line(P((cx - rx, y), (cx + rx, y)), fill=70, width=2)
q.ellipse([(cx + 22) * S, (cy - 98) * S, (cx + 92) * S, (cy - 28) * S], fill=0, outline=160, width=4)
q.polygon(P((cx - rx, cy + 14), (cx - 104, cy - 62), (cx - 66, cy - 30), (cx - 22, cy - 84), (cx + 34, cy - 14), (cx + 84, cy - 48), (cx + rx, cy + 14)), fill=190)
for i in range(16): q.line(P((cx - 104 + i * 14, cy - 50), (cx - 128 + i * 16, cy + 14)), fill=90, width=3)
q.rectangle([(cx - rx) * S, (cy + 14) * S, (cx + rx) * S, (cy + ry) * S], fill=62)
for i in range(18): y = cy + 18 + i * 7.6; q.line(P((cx - rx, y), (cx + rx, y + 5 * np.sin(i))), fill=112, width=2)
q.polygon(P((cx - 5, cy + 14), (cx + 7, cy + 14), (cx + 74, cy + ry), (cx - 70, cy + ry)), fill=225)
for a, b in ((22, 32), (44, 62), (80, 110), (128, 150)): q.line(P((cx + 1, cy + a), (cx + 1.5, cy + b)), fill=20, width=int(3 + a / 12))
c = lambda x, y0, y1, t: q.line(P((x, y0), (x, y1)), fill=255, width=int(t * S), joint='curve')
c(cx - 98, cy - 34, cy + 74, 17); c(cx - 124, cy - 8, cy + 26, 11); c(cx - 74, cy - 20, cy + 14, 11)
q.line(P((cx - 124, cy + 24), (cx - 98, cy + 30)), fill=255, width=11 * S); q.line(P((cx - 74, cy + 12), (cx - 98, cy + 18)), fill=255, width=11 * S)
m = Image.new('L', ink.size, 0); ImageDraw.Draw(m).ellipse([(cx - rx) * S, (cy - ry) * S, (cx + rx) * S, (cy + ry) * S], fill=255)
ink.paste(v, (0, 0), m); d.ellipse([(cx - rx) * S, (cy - ry) * S, (cx + rx) * S, (cy + ry) * S], outline=255, width=7 * S // 2); d.ellipse([(cx - rx - 9) * S, (cy - ry - 9) * S, (cx + rx + 9) * S, (cy + ry + 9) * S], outline=200, width=3)
for x in (-1, 1):
    for y in (-1, 1):
        px, py = W / 2 + x * (W / 2 - 74), N / 2 + y * (N / 2 - 74)
        d.ellipse([(px - 38) * S, (py - 38) * S, (px + 38) * S, (py + 38) * S], fill=235); d.text((px * S, py * S), '1', font=font('ROCKB.TTF', 56), fill=0, anchor='mm')
b = font('LibreBaskerville-Bold.ttf', 25)
for x, t in ((212, 'EIN DOLLAR'), (W - 212, 'STRASSENGELD')): d.text((x * S, 146 * S), t, font=b, fill=245, anchor='mm')
for x, t in ((212, 'A 0419 K'), (W - 212, 'A 0419 K')): d.text((x * S, (N - 140) * S), t, font=font('ROCK.TTF', 24), fill=230, anchor='mm')
I = np.asarray(ink.resize((W, N), Image.LANCZOS)) / 255.0
y, x = np.mgrid[0:N, 0:W]
I = I * np.clip(.86 + .16 * fbm(N, W, 26), .35, 1)          # abgegriffener Druck
paper = np.array([.615, .585, .44]) * (1 + .05 * fbm(N, W, 60) + .025 * fbm(N, W, 3))[..., None]
stain = np.clip(fbm(N, W, 70) - .7, 0, 1)[..., None]; paper = paper * (1 - stain * .22 * np.array([.5, .8, 1.2]))
col = paper * (1 - I[..., None]) + np.array([.135, .20, .155]) * I[..., None]
for fx in (.27, .52, .76):
    e = np.exp(-((x / W - fx + .003 * np.sin(y * .03)) * W / 2.2) ** 2); col *= (1 - .22 * e)[..., None]; col += (np.exp(-((x / W - fx) * W / 2.2 - 2) ** 2) * .05)[..., None]
f = np.exp(-((y - N * .5) / 2.2) ** 2); col *= (1 - .14 * f)[..., None]
edge = np.minimum(np.minimum(x, W - x), np.minimum(y, N - y)); col *= (1 - .38 * np.exp(-edge / 16) * np.clip(.7 + .4 * fbm(N, W, 14), 0, 1.4))[..., None]
out = np.zeros((H, W, 3)); out[:N] = col
# Kanten: viele Lagen Papier
n = 200; l = rng.random(n)[:, None] * .45 + .5; l[::2] *= .72
out[N:N + n] = (np.array([.60, .57, .44]) * (l * (1 + .06 * fbm(n, W, 9)))[..., None])
n2 = H - N - n; k = fbm(n2, W, 30)
band = np.array([.44, .285, .17]) * (1 + .07 * k + .04 * fbm(n2, W, 2))[..., None]; yy = np.arange(n2)[:, None] / n2
band *= (1 - .35 * (np.exp(-yy / .05) + np.exp(-(1 - yy) / .05)))[..., None]
out[N + n:] = band
Image.fromarray((np.clip(out, 0, 1) * 255).astype('uint8')).save('art/bill.webp', quality=90, method=6)
