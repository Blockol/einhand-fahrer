"""Handschuhe: weiche Form aus Abstandsfeldern mit Gelenkgewichten, dazu gemalte Farbe und Höhe.
Aufruf im Projektordner: python tools/blender/gloves.py <ordner>, danach godot --headless -s tools/gloves.gd -- <ordner>
Texturen landen in art/, die Rohform je Stil in <ordner>."""
import sys, numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as blur, map_coordinates
from scipy.spatial import cKDTree
from skimage.measure import marching_cubes
OUT = sys.argv[1]
# Zeige-, Mittel-, Ring-, kleiner Finger, Daumen: x, y, Spreizung, Länge, Dicke (wie in scripts/hand.gd)
F = [(-.0295, .032, .13, .034, .0102), (-.0105, .038, .035, .039, .0106), (.0095, .037, -.055, .036, .0102), (.028, .029, -.17, .028, .009), (-.033, -.012, .78, .034, .0122)]
STY = {'brown': dict(fat=1.02, end=-.114), 'black': dict(fat=.95, end=-.066), 'wool': dict(fat=1.12, end=-.112)}
sst = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def smin(a, b, k):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)
def local(i, x, y):
    fx, fy, a, L, r = F[i]
    c, s = np.cos(a), np.sin(a)
    return (x - fx) * c + (y - fy) * s, -(x - fx) * s + (y - fy) * c
def finger(i, x, y, z, fat):
    lx, ly = local(i, x, y); L, r = F[i][3], F[i][4]; end = L * 1.88
    t = np.clip(ly, -.016, end)
    rad = r * fat * (1.06 - .10 * np.exp(-((t - L * .5) / (L * .28)) ** 2) - .06 * np.exp(-((t - L * 1.42) / (L * .2)) ** 2) - .16 * sst(L * 1.4, end, t))
    zz = z * (1.0 + .10 * sst(L, end, t)) - .0012 * np.sin(t * 60)
    return np.sqrt(lx ** 2 + (ly - t) ** 2 + zz ** 2) - rad
def palm(x, y, z, style):
    fat = STY[style]['fat']; end = STY[style]['end']
    ky = [-.13, -.112, -.085, -.064, -.054, -.040, -.015, .012, .032, .046]
    a = {'brown': [.040, .039, .0345, .0290, .0285, .031, .0385, .0420, .0405, .036], 'black': [.027, .027, .027, .0275, .0275, .030, .0375, .0410, .0395, .035], 'wool': [.034, .0335, .0310, .0285, .0285, .031, .0390, .0425, .0410, .036]}[style]
    b = {'brown': [.034, .033, .0285, .0225, .0215, .0205, .0205, .0195, .0165, .0125], 'black': [.0205, .0205, .0205, .0205, .0203, .0198, .0200, .0190, .0160, .012], 'wool': [.029, .0285, .0255, .0225, .0215, .0210, .0212, .0202, .0172, .0132]}[style]
    A = np.interp(y, ky, a); B = np.interp(y, ky, b)
    d = (np.sqrt((x / A) ** 2 + (z / B) ** 2) - 1) * np.minimum(A, B)
    if style == 'brown':
        d -= .0021 * sst(-.0665, -.0655, y) * sst(-.0505, -.0515, y)
    d = -smin(-d, -(y - .046), .010)
    d = np.maximum(d, end - y)
    # Daumenballen und Ballen außen
    lx, ly = local(4, x, y)
    th = np.sqrt((lx / .0165) ** 2 + ((ly + .010) / .027) ** 2 + ((z + .004) / .017) ** 2)
    return smin(d, (th - 1) * .0150, .010)
def field(x, y, z, style):
    d = palm(x, y, z, style); fat = STY[style]['fat']; out = None
    for i in range(5):
        q = finger(i, x, y, z, fat)
        out = q if out is None else smin(out, q, .0016)
    d = smin(d, out, .0075)
    # Leder wirft an den Gelenken weiche Falten
    if style != 'wool':
        d = d + .0006 * np.sin(y * 480 + x * 90 + np.sin(x * 130) * 1.3) * np.exp(-((y + .046) / .010) ** 2)
        if style == 'brown':
            d = d + .0010 * np.sin(np.arctan2(z, x) * 7 + y * 60) * sst(-.070, -.095, y)
    return d
W, H, MM = 832, 1312, 5.0
X0, Y1 = -.105, .1312
def mesh(style):
    h = .0022
    xs, ys, zs = np.arange(-.108, .062, h), np.arange(-.122, .134, h), np.arange(-.043, .043, h)
    G = np.meshgrid(xs, ys, zs, indexing='ij')
    v, f, _, _ = marching_cubes(field(*G, style), 0.0, spacing=(h, h, h))
    v = v + [xs[0], ys[0], zs[0]]
    e = .0009
    n = np.stack([field(*(v + e * np.eye(3)[i]).T, style) - field(*(v - e * np.eye(3)[i]).T, style) for i in range(3)], 1)
    n /= np.linalg.norm(n, axis=1, keepdims=True) + 1e-12
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    if (fn * n[f[:, 0]]).sum() < 0: f = f[:, ::-1]
    # Gewichte: Knochen 0 Hand, 1+2i Grundglied, 2+2i Endglied
    x, y, z = v.T
    bone = np.zeros((len(v), 11)); share = []
    for i in range(5):
        share.append(finger(i, x, y, z, 1.0))
    share = np.array(share); w = np.exp(-(share - share.min(0)) / .0009); w /= w.sum(0)
    for i in range(5):
        lx, ly = local(i, x, y); L, r = F[i][3], F[i][4]
        lo = sst(-r * .7, r * 1.0, ly) * sst(.006, .002, share[i]); hi = sst(L - r * .85, L + r * .85, ly)
        bone[:, 1 + 2 * i] = w[i] * lo * (1 - hi); bone[:, 2 + 2 * i] = w[i] * lo * hi
    bone[:, 0] = np.clip(1 - bone.sum(1), 0, 1)
    # Vorder- und Rückseite haben eigene Bilder: an der Grenze Ecken verdoppeln
    side = (n[f].mean(1)[:, 2] < 0).astype(int)
    key = f + side[:, None] * len(v); uni, inv = np.unique(key, return_inverse=True)
    src, sd = uni % len(v), uni // len(v); f = inv.reshape(-1, 3)
    v, n, bone = v[src], n[src], bone[src]
    uv = np.stack([((v[:, 0] - X0) * 1000 * MM / W + sd) * .5, (Y1 - v[:, 1]) * 1000 * MM / H], 1)
    idx = np.argsort(-bone, 1)[:, :4]; wt = np.take_along_axis(bone, idx, 1); wt /= wt.sum(1, keepdims=True)
    # Im Bild rechts ist im Raum immer +x
    t = np.array([1., 0, 0]) - n * n[:, :1]; t /= np.linalg.norm(t, axis=1, keepdims=True) + 1e-9
    with open(f'{OUT}/{style}.bin', 'wb') as o:
        np.array([len(v), len(f)], '<i4').tofile(o)
        for a in (v, n, np.c_[t, np.where(sd == 0, 1., -1.)], uv, wt): a.astype('<f4').tofile(o)
        idx.astype('<i4').tofile(o); f[:, ::-1].astype('<i4').tofile(o)
    print(style, len(v), 'Ecken', len(f), 'Dreiecke')
rng = np.random.default_rng(3)
def noise(sy, sx=None):
    a = blur(rng.standard_normal((H, W)), (sy, sx or sy), mode='wrap'); return a / a.std()
def fbm(s, n=5): return sum(noise(max(s / 2 ** k, .5)) * .55 ** k for k in range(n))
def cells(step):
    p = rng.random((int(W * H / step ** 2), 2)) * [H, W]
    Y, X = np.mgrid[0:H, 0:W]
    d, _ = cKDTree(p).query(np.stack([Y.ravel(), X.ravel()], 1), k=2, workers=2)
    return ((d[:, 1] - d[:, 0]) / step).reshape(H, W)
def paint(style):
    sides = []
    py, px = np.mgrid[0:H, 0:W]; x = X0 + px / MM / 1000; y = Y1 - py / MM / 1000
    g = lambda d, w: np.exp(-(d / w) ** 2)
    for back in (True, False):
        loc = [local(i, x, y) for i in range(5)]
        fd = np.array([finger(i, x, y, 0 * x, 1.0) for i in range(5)])
        k = fd.argmin(0); near = np.sort(fd, 0)
        lx = np.choose(k, [l[0] for l in loc]); ly = np.choose(k, [l[1] for l in loc])
        L = np.choose(k, [f[3] for f in F]); r = np.choose(k, [f[4] for f in F])
        on = sst(.0012, -.0012, near[0]) * sst(-.004, .004, ly)     # auf einem Finger
        u = lx / r; mm = .001
        gap = sst(0, .0042, near[1] - near[0]) * on + (1 - on)      # dunkel zwischen den Fingern
        h = np.zeros_like(x); shade = np.ones_like(x); light = np.zeros_like(x); gloss = np.full_like(x, .5); metal = np.zeros_like(x); thread = np.zeros_like(x)
        if style == 'wool':
            cx, cy = np.where(on > .5, lx, x) * 1000 / 2.1, np.where(on > .5, ly, y) * 1000 / 1.75
            cuff = sst(-.058, -.061, y); 
            q = cx - np.floor(cx) - .5; row = cy + np.abs(q) * 1.7
            strand = np.abs(np.sin(row * np.pi)) ** .7 * (1 - .75 * g(np.abs(q) - .5, .13)) * (1 - .35 * g(q, .09))
            col = np.floor(cx).astype(int); rw = np.floor(row).astype(int)
            val = rng.random((97, 89))[rw % 97, col % 89]
            rib = np.cos(x * 1000 / 4.2 * 2 * np.pi)
            fib = noise(.6, 2.6) + noise(2.6, .6) + noise(.7) * .6
            h = strand * .55 + fib * .10 + cuff * rib * .75 + fbm(40) * .05
            shade = (.50 + .62 * strand) * (.80 + .40 * val) * (1 + .16 * fib) * (1 + cuff * rib * .30) * (1 + .06 * fbm(60))
            light = np.clip(noise(.5, 1.8) - 1.75, 0, 1) * .9 + np.clip(noise(1.8, .5) - 1.75, 0, 1) * .9
            shade *= .30 + .70 * gap; gloss[:] = .02
            colr = np.array([.200, .198, .205])[None, None] * shade[..., None] + light[..., None] * np.array([.20, .20, .20])
        else:
            brown = style == 'brown'
            grain = np.clip(cells(4.6 if brown else 3.6), 0, .5) * 2
            h += grain * (.12 if brown else .07) + fbm(26) * .06
            shade *= 1 + .10 * fbm(90) + .05 * fbm(22) + (grain - .6) * .10
            # Querfalten an den Fingergelenken
            crease = np.zeros_like(x); wob = noise(14) * .5 * mm
            for j, spread, num in ((L * 0 + .001, 5.5, 5), (L, 5.5, 6), (L * 1.55, 3.0, 3)):
                for q in range(num):
                    off = (q - (num - 1) / 2) * spread / num * 1.35 * mm
                    bow = (1 if back else -1) * lx ** 2 * 26 * np.sign(off + 1e-9)
                    crease += g(ly - j - off - bow - wob, .33 * mm) * g(off, spread * mm) * (.45 + .55 * sst(-.6, .9, noise(16, 26)))
            crease *= on
            # Falten auf Handrücken, Daumenwurzel und Handgelenk
            ridge = np.clip(1 - np.abs(noise(9, 34)) * 2.6, 0, 1) * g(y + .044, .012) * .9 + np.clip(1 - np.abs(noise(16, 22)) * 3.2, 0, 1) * .28
            tx, ty = loc[4]
            ridge += np.clip(1 - np.abs(noise(22, 9)) * 2.4, 0, 1) * g(tx - .010, .010) * g(ty + .004, .014) * .7
            crease += blur(ridge, .8) * (1 - on)
            h -= crease * (.62 if brown else .42); shade *= 1 - np.clip(crease, 0, 1) * (.38 if brown else .30)
            light += blur(crease, 2.2) * .10
            def seam(d, s, mask, pin=0.0, stitch=True):
                """d Abstand zur Naht, s Weg daran entlang (m)"""
                nonlocal h, shade, thread
                h += mask * (g(d, .95 * mm) * .55 * pin - g(d, .24 * mm) * .75 + g(np.abs(d) - .8 * mm, .5 * mm) * .22)
                shade *= 1 - mask * g(d, .32 * mm) * .55
                if stitch:
                    st = g(np.abs(d) - 1.15 * mm, .22 * mm) * sst(-.25, .15, np.sin(s * 2 * np.pi / (2.0 * mm))) * mask
                    thread = np.maximum(thread, st); h += st * .30
            for sg in (-1, 1):
                seam(lx - sg * r * .70, ly, on * sst(-.004, .001, ly) * sst(L * 1.95, L * 1.80, ly), stitch=brown)
            # Kuppennaht über die Fingerspitze
            if back:
                for x0, x1, top in ((-.0195, -.0150, .024), (-.0005, .0, .026), (.0185, .0145, .022)):
                    t = np.clip((top - y) / (top + (.034 if brown else .060)), 0, 1)
                    line = x0 + (x1 - x0) * t
                    seam(x - line, y, sst(top + .001, top - .001, y) * sst(-.036, -.033, y) if brown else sst(top + .008, top + .004, y) * sst(-.0615, -.060, y), 1.0 if brown else .25, brown)
            # Daumen ist eingesetzt
            seam(np.hypot(tx, (ty + .010) * .62) - .0165, np.arctan2(ty, tx) * .016, (1 - on) * sst(-.036, -.030, y) * sst(.020, .012, y), .3, brown)
            if back:
                for fx, fy, *_ in F[:4]: light += g(x - fx, .0060) * g(y - fy + .001, .0055) * (.16 if brown else .05) * (.6 + .4 * sst(-1, 1, noise(7)))
            light += on * sst(L * 1.5, L * 1.9, ly) * (.07 if brown else .03) * (1 + .5 * noise(9))
            edge = np.zeros_like(x)
            if brown:
                strap = sst(-.0662, -.0656, y) * sst(-.0508, -.0514, y); below = sst(-.0655, -.0668, y)
                edge = g(y + .0655, .5 * mm) + g(y + .0515, .5 * mm)
                shade *= 1 - (g(y + .0676, 1.3 * mm) + g(y + .0494, 1.3 * mm)) * .55
                h = h * (1 - strap * .6) + strap * (.5 - edge * .4)
                for yy in (-.0532, -.0638):
                    st = g(y - yy, .26 * mm) * sst(-.2, .2, np.sin(x * 2 * np.pi / (2.3 * mm))) * strap; thread = np.maximum(thread, st); h += st * .3
                if back:
                    d = np.hypot(x - .010, y + .0586); metal = sst(.0050, .0046, d); h = h * (1 - metal) + metal * (.9 + .5 * g(d, .0030) - .7 * g(d - .0033, .0005)); shade *= 1 - g(d - .0055, .0008) * .5
                    tab = g(x - .0195, .0006) * strap; h -= tab * .8; shade *= 1 - tab * .5
                    seam(x - .020 + (y + .066) * .10, y, below * sst(-.1115, -.110, y), .4)
                fold = np.clip(1 - np.abs(noise(46, 11)) * 2.2, 0, 1) * below; h -= blur(fold, 2) * .45; shade *= 1 - fold * .18
                for yy in (-.1085, -.1105):
                    st = g(y - yy, .28 * mm) * sst(-.2, .2, np.sin(x * 2 * np.pi / (2.1 * mm))); thread = np.maximum(thread, st); h += st * .3
                shade *= 1 - g(y + .1070, .4 * mm) * .5; edge += g(y + .1138, .8 * mm)
                light += edge * .16
                base = np.array([.315, .142, .066]); base2 = np.array([.225, .085, .040])
                mixv = np.clip(.45 + .28 * fbm(70) + strap * .35, 0, 1)[..., None]
                colr = (base * (1 - mixv) + base2 * mixv) * shade[..., None] * (.22 + .78 * gap)[..., None]
                colr += np.clip(light, 0, 1)[..., None] * np.array([.62, .34, .16])
                colr = colr * (1 - thread[..., None] * .9) + thread[..., None] * .9 * np.array([.56, .36, .17]) * (.35 + .65 * gap)[..., None]
                brass = np.array([.40, .33, .22]) * (.75 + .25 * noise(6))[..., None]; colr = colr * (1 - metal[..., None]) + brass * metal[..., None]
                gloss = np.clip(.42 + .05 * fbm(30) - light * .5 - crease * .12 + metal * .6, 0, 1)
            else:
                hem = g(y + .0600, .35 * mm); h -= hem * .8; shade *= 1 - hem * .5; h += sst(-.0605, -.0615, y) * .35
                colr = np.array([.030, .029, .031])[None, None] * (shade * (.25 + .75 * gap))[..., None] + np.clip(light, 0, 1)[..., None] * np.array([.10, .098, .10])
                gloss = np.clip(.66 + .05 * fbm(30) - crease * .15 - light, 0, 1)
        sides.append((colr, h, gloss))
    col = np.concatenate([s[0] for s in sides], 1); hh = np.concatenate([s[1] for s in sides], 1); gl = np.concatenate([s[2] for s in sides], 1)
    srgb = np.clip(col, 0, 1) ** (1 / 2.2)
    Image.fromarray((srgb * 255).astype('uint8')).save(f'art/glove_{style}.webp', quality=88, method=6)
    hh = np.clip(.45 + hh * .22, 0, 1)
    Image.fromarray((np.stack([hh, gl, hh * 0], -1) * 255).astype('uint8')).save(f'art/glove_{style}_h.webp', quality=88, method=6)
for s in STY: mesh(s); paint(s)
