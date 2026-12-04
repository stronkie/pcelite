#!/usr/bin/env python3
"""make_art.py - makes every picture the PC Edition uses (the starting
versions, to be upgraded by Mark with his own AI image tool) and the list
of them (tools/art_list.json, used for the ReadMe of the upgrade pack).

    python3 tools/make_art.py [only-this-folder]

The game loads each picture from the 'art' folder next to the .exe first
(so upgraded pictures work without a new build), else from its own copy."""
import os, sys, json, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageEnhance

HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE)
ART = os.path.join(ROOT, 'art')
sys.path.insert(0, os.path.join(HERE, 'amiga'))
U = json.load(open(os.path.join(ROOT, 'data', 'universe.json')))
FONT_B = os.path.join(ROOT, 'fonts', 'FiraSans-Bold.ttf')
FONT_S = os.path.join(ROOT, 'fonts', 'FiraSans-SemiBold.ttf')
EXTRA = os.environ.get('PCELITE_RENDERS', '/home/claude/work')   # big Amiga scene renders
ONLY = sys.argv[1] if len(sys.argv) > 1 else None
LIST = []

def slug(n): return ''.join(c.lower() if c.isalnum() else '_' for c in n).strip('_').replace('__', '_')

def save(img, folder, name, size, what, prompt=''):
    LIST.append({'folder': folder, 'file': name, 'size': '%dx%d' % size, 'what': what, 'prompt': prompt})
    if ONLY and ONLY != folder: return
    os.makedirs(os.path.join(ART, folder), exist_ok=True)
    p = os.path.join(ART, folder, name)
    if img.size != size: img = img.resize(size, Image.LANCZOS)
    if name.endswith('.jpg'): img.convert('RGB').save(p, quality=88)
    else: img.save(p)

def want(folder): return ONLY is None or ONLY == folder

# ------------------------------------------------------------------ noise
_rng = np.random.RandomState(1977)
PERM = np.concatenate([_rng.permutation(256)] * 2)
GRAD = _rng.uniform(-1, 1, 256)
def vnoise3(p):
    pi = np.floor(p).astype(np.int64); f = p - pi
    f = f * f * (3 - 2 * f)
    x, y, z = pi[..., 0] & 255, pi[..., 1] & 255, pi[..., 2] & 255
    def h(i, j, k): return GRAD[PERM[PERM[PERM[(x + i) & 255] + ((y + j) & 255)] + ((z + k) & 255)]]
    fx, fy, fz = f[..., 0], f[..., 1], f[..., 2]
    l = lambda a, b, t: a + (b - a) * t
    return l(l(l(h(0, 0, 0), h(1, 0, 0), fx), l(h(0, 1, 0), h(1, 1, 0), fx), fy),
             l(l(h(0, 0, 1), h(1, 0, 1), fx), l(h(0, 1, 1), h(1, 1, 1), fx), fy), fz)
def fbm3(p, octaves=5, lac=2.03, gain=0.5, seed=0):
    s = np.zeros(p.shape[:-1]); a = 0.5; q = p + seed * 13.7
    for _ in range(octaves):
        s += a * vnoise3(q); q = q * lac + 17.3; a *= gain
    return s

def sphere_grid(W, H):
    lon = (np.arange(W) + 0.5) / W * 2 * np.pi
    lat = (0.5 - (np.arange(H) + 0.5) / H) * np.pi
    LON, LAT = np.meshgrid(lon, lat)
    return np.stack([np.cos(LAT) * np.cos(LON), np.sin(LAT), np.cos(LAT) * np.sin(LON)], -1), LAT

def lerp(a, b, t): return a + (b - a) * t[..., None]
def C(*c): return np.array(c, float) / 255.0
def to_img(a): return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))

def font(sz, bold=True): return ImageFont.truetype(FONT_B if bold else FONT_S, sz)

# ------------------------------------------------------------------ planets
STYLE = {'EARTH': 'earth', 'MARS': 'desert', 'NEW EDEN': 'jungle', 'PROXIMA B': 'rock', 'BARNARD B': 'ice', 'CINDER': 'lava',
         'LALANDE B': 'desert', 'SIRIUS PRIME': 'city', 'BLAZE': 'lava', 'ROSS 154 B': 'earth', 'VOYAGER': 'ocean',
         'NEW TRITON': 'ocean', 'AEGIR': 'gas', 'LACAILLE B': 'jungle', 'ROSS 128 B': 'earth', 'AQUARIUS DEEP': 'ocean',
         'PROCYON IV': 'city', 'CYGNUS PRIME': 'earth', 'STRUVE B': 'earth', 'GROOMBRIDGE B': 'rock', 'INDUS': 'desert',
         'CANCER WORKS': 'city', 'TAU CETI E': 'desert', 'TAU CETI F': 'ice', 'GLIESE 1061 D': 'earth', 'LUYTEN B': 'jungle',
         'TEEGARDEN B': 'jungle', 'KAPTEYN B': 'rock', 'AX MIC B': 'rock', 'KRUGER B': 'earth', 'CRUCIBLE': 'lava',
         'WOLF 1061 C': 'ice', 'GLIESE 1 B': 'rock', 'ALTAIR IV': 'city', 'ZARMINA': 'jungle', 'VEGA PRIME': 'ocean',
         'FOMALHAUT II': 'earth', 'DAGON': 'gas'}
WORDS = {'earth': 'an Earth-like world: blue oceans, green and brown continents, white clouds, ice caps',
         'jungle': 'a green jungle world with shallow seas and thick clouds',
         'desert': 'a dry desert world: sand, canyons and dust storms, no oceans',
         'rock': 'a grey-brown rocky world with craters and thin air',
         'ice': 'a frozen world: white and pale blue ice sheets, cracks, a little rock',
         'lava': 'a volcanic world: black rock with glowing lava rivers',
         'ocean': 'a water world: deep blue ocean, small islands, white clouds',
         'city': 'a city world: grey continents covered in cities, oceans, city lights on the night side',
         'gas': 'a gas giant with coloured cloud bands and storms (no surface)'}

def planet_tex(name, col, style, W=2048, H=1024):
    P, LAT = sphere_grid(W, H)
    sd = sum(map(ord, name))
    base = np.array(col)
    if style == 'gas':
        y = P[..., 1] * 7 + fbm3(P * 2.5, 4, seed=sd) * 1.2
        b = 0.5 + 0.5 * np.sin(y * 3.0)
        c1 = base * 1.15; c2 = base * 0.6 + C(40, 30, 20)
        img = lerp(c2, c1, b)
        img *= (0.85 + 0.3 * fbm3(P * np.array([1, 12, 1]) * 2, 3, seed=sd + 1))[..., None]
        return to_img(img)
    h = fbm3(P * 2.2, 6, seed=sd)
    h2 = fbm3(P * 9, 3, seed=sd + 5) * 0.25
    hh = h + h2
    pol = np.abs(LAT) / (np.pi / 2)
    if style in ('earth', 'jungle', 'ocean', 'city'):
        sea = {'earth': 0.02, 'jungle': -0.08, 'ocean': 0.18, 'city': 0.0}[style]
        water = lerp(C(10, 30, 80), C(25, 80, 150), np.clip((hh - sea + 0.4) / 0.4, 0, 1))
        land_lo = C(60, 120, 50) if style != 'city' else C(90, 95, 100)
        if style == 'jungle': land_lo = C(30, 110, 40)
        land = lerp(land_lo, C(130, 110, 80), np.clip((hh - sea) / 0.4, 0, 1))
        land = land * 0.6 + base * 0.4
        img = np.where((hh > sea)[..., None], land, water)
        ice = np.clip((pol - 0.82 + h * 0.2) / 0.06, 0, 1)
        img = lerp(img, C(240, 245, 250), ice)
        if style == 'city':
            grid = (np.abs(np.sin(P[..., 0] * 300)) < 0.05) | (np.abs(np.sin(P[..., 2] * 300)) < 0.05)
            img = np.where(((hh > sea) & grid)[..., None], img * 0.6 + C(200, 190, 150) * 0.4, img)
        cl = np.clip((fbm3(P * 3.1 + 5, 5, seed=sd + 9) - 0.05) / 0.25, 0, 1) * 0.85
        img = lerp(img, C(250, 250, 250), cl)
    elif style == 'desert':
        img = lerp(base * 0.55, base * 1.2, np.clip(hh + 0.5, 0, 1))
        img = img * (0.9 + 0.2 * fbm3(P * 30, 2, seed=sd)[..., None])
    elif style == 'rock':
        img = lerp(base * 0.5, base * 1.05, np.clip(hh + 0.5, 0, 1))
        rnd = random.Random(sd)
        for _ in range(90):
            c = np.array([rnd.uniform(-1, 1) for _ in range(3)]); c /= np.linalg.norm(c)
            r = rnd.uniform(0.02, 0.12)
            d = np.linalg.norm(P - c, axis=-1)
            ring = np.exp(-((d - r) / (r * 0.18)) ** 2) * 0.25 - np.clip(1 - d / r, 0, 1) * 0.18
            img = img + ring[..., None]
    elif style == 'ice':
        img = lerp(C(150, 170, 190), C(245, 250, 255), np.clip(hh + 0.5, 0, 1))
        cr = np.abs(fbm3(P * 6, 4, seed=sd + 3)) < 0.02
        img = np.where(cr[..., None], C(90, 130, 170), img) * 0.8 + base * 0.2
    elif style == 'lava':
        img = lerp(C(20, 15, 15), C(70, 55, 50), np.clip(hh + 0.5, 0, 1))
        riv = np.clip(1 - np.abs(fbm3(P * 4, 5, seed=sd + 7)) / 0.035, 0, 1)
        img = lerp(img, C(255, 120, 20), riv)
    return to_img(img)

def sun_tex(st, col, W=1024, H=512):
    P, _ = sphere_grid(W, H)
    g = fbm3(P * 6, 5) * 0.5 + fbm3(P * 20, 3, seed=2) * 0.3
    c = np.array(col)
    img = lerp(c * 0.75, np.minimum(c * 1.25 + 0.15, 1), np.clip(g + 0.55, 0, 1))
    return to_img(img)

def sky(seed, tint, W=4096, H=2048):
    P, _ = sphere_grid(W, H)
    n = fbm3(P * 2.0, 6, seed=seed)
    n2 = fbm3(P * 3.5 + 3, 5, seed=seed + 4)
    neb = np.clip(n * 1.6 + 0.1, 0, 1) ** 2
    t1, t2 = np.array(tint[0]), np.array(tint[1])
    img = neb[..., None] * t1 * 0.55 + (np.clip(n2 * 1.5, 0, 1) ** 2)[..., None] * t2 * 0.45
    band = np.exp(-(P[..., 1] * 3.5 + fbm3(P * 1.5, 3, seed=seed + 8)) ** 2) * 0.12
    img += band[..., None] * C(200, 190, 220)
    rnd = np.random.RandomState(seed)
    N = 9000
    ys = rnd.randint(0, H, N); xs = rnd.randint(0, W, N)
    br = rnd.uniform(0.3, 1.0, N) ** 3
    tints = rnd.choice(4, N)
    tc = np.array([[1, 1, 1], [0.8, 0.85, 1], [1, 0.9, 0.7], [1, 0.75, 0.6]])
    img[ys, xs] = np.maximum(img[ys, xs], tc[tints] * br[:, None])
    im = to_img(img)
    big = Image.new('RGB', (W, H))
    for k in range(40):
        x, y = rnd.randint(0, W), rnd.randint(H // 8, H * 7 // 8)
        ImageDraw.Draw(big).ellipse([x - 3, y - 3, x + 3, y + 3], fill=(255, 255, 255))
    big = big.filter(ImageFilter.GaussianBlur(3))
    im = Image.fromarray(np.clip(np.asarray(im, int) + np.asarray(big, int), 0, 255).astype(np.uint8))
    return im

# ------------------------------------------------------------------ hull textures
def panels(W, H, base, accent, seed, stripes=False, lights=False, organic=False):
    rnd = random.Random(seed)
    if organic:
        P = np.stack(list(np.meshgrid(np.linspace(0, 6, W), np.linspace(0, 6, H))) + [np.zeros((H, W))], -1)
        n = fbm3(P, 5, seed=seed)
        img = lerp(np.array(base) * 0.5, np.array(accent), np.clip(n + 0.5, 0, 1))
        veins = np.clip(1 - np.abs(fbm3(P * 1.5, 4, seed=seed + 3)) / 0.03, 0, 1)
        return to_img(lerp(img, C(150, 255, 120), veins * 0.6))
    im = Image.new('RGB', (W, H), tuple(int(c * 255) for c in base)); dr = ImageDraw.Draw(im)
    for _ in range(120):
        x, y = rnd.randrange(W), rnd.randrange(H); w, h = rnd.choice([32, 64, 128, 256]), rnd.choice([32, 64, 128])
        v = rnd.uniform(-0.08, 0.08)
        c = tuple(int(max(0, min(1, b + v)) * 255) for b in base)
        dr.rectangle([x, y, x + w, y + h], fill=c, outline=tuple(int(b * 255 * 0.6) for b in base), width=2)
    for _ in range(300):
        x, y = rnd.randrange(W), rnd.randrange(H)
        dr.ellipse([x, y, x + 3, y + 3], fill=tuple(int(b * 255 * 0.5) for b in base))
    if stripes:
        for k in range(2):
            y = int(H * (0.3 + 0.35 * k))
            dr.rectangle([0, y, W, y + H // 14], fill=tuple(int(c * 255) for c in accent))
    if lights:
        for _ in range(160):
            x, y = rnd.randrange(W), rnd.randrange(H)
            dr.rectangle([x, y, x + 6, y + 3], fill=(255, 230, 160) if rnd.random() < .8 else (120, 200, 255))
    n = np.asarray(im, float) / 255
    grime = np.random.RandomState(seed).normal(0, 0.025, (H, W, 1))
    return to_img(n + grime)

# ------------------------------------------------------------------ pictures
def grad_img(W, H, c1, c2):
    t = np.linspace(0, 1, H)[:, None, None]
    return to_img(np.broadcast_to(np.array(c1) * (1 - t) + np.array(c2) * t, (H, W, 3)).copy())

def interior(kind, W=1920, H=1080, seed=1):
    """A placeholder room: perspective hall with a theme colour."""
    th = {'station': ((40, 48, 66), (12, 14, 22), (120, 170, 220)), 'market': ((60, 50, 30), (18, 14, 8), (255, 190, 90)),
          'equipment': ((45, 50, 55), (12, 14, 16), (255, 140, 40)), 'shipyard': ((30, 40, 60), (8, 10, 18), (90, 200, 255)),
          'bar': ((60, 25, 40), (14, 6, 10), (255, 90, 150)), 'bulletin': ((30, 45, 40), (8, 12, 10), (110, 255, 170)),
          'commander': ((35, 35, 55), (10, 10, 18), (180, 160, 255)), 'outpost': ((55, 50, 40), (15, 13, 10), (255, 210, 120)),
          'battleship': ((30, 38, 55), (6, 8, 14), (120, 160, 255)), 'pirbase': ((50, 25, 20), (12, 5, 4), (255, 70, 40)),
          'options': ((30, 30, 40), (8, 8, 12), (160, 160, 200)), 'hof': ((50, 40, 20), (12, 10, 4), (255, 210, 80)),
          'lab': ((25, 40, 50), (6, 10, 12), (120, 255, 230)), 'office': ((25, 35, 60), (6, 8, 16), (150, 190, 255))}[kind]
    im = grad_img(W, H, C(*th[0]), C(*th[1])); dr = ImageDraw.Draw(im)
    acc = th[2]; rnd = random.Random(seed)
    vx, vy = W * .5, H * .45
    for k in range(17):
        x = k * W / 16
        dr.line([x, H, vx + (x - vx) * .22, vy + (H - vy) * .22], fill=tuple(int(c * .35) for c in acc), width=3)
        dr.line([x, 0, vx + (x - vx) * .22, vy - vy * .78], fill=tuple(int(c * .25) for c in acc), width=3)
    for k in range(1, 9):
        t = (k / 9) ** 2
        dr.line([0, vy + (H - vy) * t, W, vy + (H - vy) * t], fill=tuple(int(c * .3) for c in acc), width=2)
        dr.line([0, vy - vy * t, W, vy - vy * t], fill=tuple(int(c * .2) for c in acc), width=2)
    dr.rectangle([W * .38, H * .33, W * .62, H * .56], fill=(4, 4, 10), outline=acc, width=4)
    for _ in range(40):
        x = rnd.randrange(int(W * .385), int(W * .615)); y = rnd.randrange(int(H * .335), int(H * .555))
        dr.point((x, y), fill=(255, 255, 255))
    for k in range(10):
        x = W * (0.05 + k * 0.1)
        dr.ellipse([x - 10, 14, x + 10, 34], fill=acc)
    glow = im.filter(ImageFilter.GaussianBlur(12))
    im = Image.blend(im, glow, 0.35)
    return ImageEnhance.Brightness(im).enhance(1.1)

def space_scene(seed, W=1920, H=1080, planet=None, pcol=(60, 120, 200), sunc=(255, 230, 170), extra=None):
    rnd = np.random.RandomState(seed)
    yy, xx = np.mgrid[0:H, 0:W]
    P = np.stack([xx / W * 3, yy / W * 3, np.zeros_like(xx, float) + seed], -1)
    n = np.clip(fbm3(P, 6, seed=seed) * 1.7 + .1, 0, 1) ** 2
    img = n[..., None] * C(90, 50, 140) + (np.clip(fbm3(P * 1.3 + 4, 5, seed=seed + 1) * 1.6, 0, 1) ** 2)[..., None] * C(30, 80, 140)
    N = 2500; ys = rnd.randint(0, H, N); xs = rnd.randint(0, W, N)
    img[ys, xs] = np.maximum(img[ys, xs], (rnd.uniform(.3, 1, N) ** 2)[:, None])
    sx, sy = W * .82, H * .2
    d = np.hypot(xx - sx, yy - sy)
    img += (np.exp(-d / 60) * 1.2 + np.exp(-d / 300) * .25)[..., None] * C(*sunc)
    if planet:
        cx, cy, r = planet
        dx, dy = (xx - cx) / r, (yy - cy) / r
        inside = dx * dx + dy * dy < 1
        dz = np.sqrt(np.clip(1 - dx * dx - dy * dy, 0, 1))
        L = np.array([sx - cx, sy - cy, r * 1.2]); L /= np.linalg.norm(L)
        lit = np.clip(dx * L[0] + dy * L[1] + dz * L[2], 0, 1)
        Q = np.stack([dx * 3, dy * 3, dz * 3], -1)
        tex = 0.75 + 0.35 * fbm3(Q, 5, seed=seed + 3)
        pc = np.array(pcol) / 255 * tex[..., None] * (lit[..., None] * 1.1 + 0.03)
        rim = np.exp(-((np.hypot(dx, dy) - 1) / 0.025) ** 2)[..., None] * C(120, 170, 255) * 0.8
        img = np.where(inside[..., None], pc, img) + rim
    if extra: img = extra(img, xx, yy)
    return to_img(img)

def icon(text, sub, col, seed, W=256, kind='good'):
    im = grad_img(W, W, C(*[c * .35 for c in col]), C(8, 8, 14)); dr = ImageDraw.Draw(im)
    rnd = random.Random(seed)
    cx, cy = W / 2, W * .45
    shapes = seed % 4
    c = tuple(col)
    if kind == 'good':
        if shapes == 0: dr.rounded_rectangle([cx - 60, cy - 45, cx + 60, cy + 45], 10, fill=c, outline=(240, 240, 240), width=3)
        elif shapes == 1: dr.ellipse([cx - 55, cy - 55, cx + 55, cy + 55], fill=c, outline=(240, 240, 240), width=3)
        elif shapes == 2: dr.polygon([(cx, cy - 65), (cx + 60, cy + 45), (cx - 60, cy + 45)], fill=c, outline=(240, 240, 240))
        else: dr.regular_polygon((cx, cy, 60), 6, fill=c, outline=(240, 240, 240))
    else:
        dr.regular_polygon((cx, cy, 64), 8, rotation=22.5, fill=(40, 44, 52), outline=c, width=5)
        dr.ellipse([cx - 28, cy - 28, cx + 28, cy + 28], fill=c)
    f = font(28)
    for i, line in enumerate(text.split('\n')[:2]):
        w = dr.textlength(line, font=f)
        dr.text((cx - w / 2, W * .78 + i * 30 - (15 if '\n' in text else 0)), line, font=f, fill=(255, 255, 255))
    return im

def portrait(kind, W=512, H=640):
    import make_gfx as G
    orig = Image.Image.resize
    Image.Image.resize = lambda self, size, *a, **k: orig(self, (W, H), Image.LANCZOS) if size == (96, 112) else orig(self, size, *a, **k)
    try:
        if kind.startswith('patron_'):
            sys.argv = [sys.argv[0], '/tmp/pcelite_gen', 'enh']
            import make_enh as E
            im = E.npc(int(kind[7:]))
        elif kind == 'narrator':
            im = G.space_pic()
        else:
            im = G.portrait(kind)
    finally:
        Image.Image.resize = orig
    return im.filter(ImageFilter.GaussianBlur(1.2))

def logo(W=1400, H=360):
    im = Image.new('RGBA', (W, H), (0, 0, 0, 0)); dr = ImageDraw.Draw(im)
    f1 = font(64); f2 = font(150); f3 = font(40)
    def ctext(y, s, f, fill, stroke=6):
        w = dr.textlength(s, font=f)
        dr.text(((W - w) / 2, y), s, font=f, fill=fill, stroke_width=stroke, stroke_fill=(10, 10, 30, 255))
    ctext(0, "STRONKIE'S", f1, (255, 200, 60, 255))
    ctext(58, "SPACE TRADER", f2, (240, 245, 255, 255), 8)
    ctext(240, "ENHANCED  -  PC EDITION", f3, (255, 120, 60, 255), 4)
    return im

def cockpit(W=1920, H=1080):
    im = Image.new('RGBA', (W, H), (0, 0, 0, 0)); dr = ImageDraw.Draw(im)
    frame = (34, 38, 48, 255); edge = (110, 125, 150, 255)
    dr.polygon([(0, H), (0, H * .86), (W * .25, H * .93), (W * .75, H * .93), (W, H * .86), (W, H)], fill=frame, outline=edge)
    dr.polygon([(0, 0), (W * .06, 0), (W * .012, H * .86), (0, H * .86)], fill=frame, outline=edge)
    dr.polygon([(W, 0), (W * .94, 0), (W * .988, H * .86), (W, H * .86)], fill=frame, outline=edge)
    dr.polygon([(0, 0), (W, 0), (W, H * .025), (0, H * .025)], fill=frame, outline=edge)
    dr.line([(W * .25, H * .93), (W * .75, H * .93)], fill=(60, 160, 230, 255), width=3)
    return im

def main():
    random.seed(1)
    # ------------- backgrounds
    if want('backgrounds'):
        tl = os.path.join(EXTRA, 'scene_title_1080.png'); ld = os.path.join(EXTRA, 'scene_load_1080.png')
        title = Image.open(tl) if os.path.exists(tl) else space_scene(3, planet=(1500, 1000, 600))
        load = Image.open(ld) if os.path.exists(ld) else space_scene(4, planet=(300, 900, 500))
    else: title = load = None
    save(title, 'backgrounds', 'title.jpg', (1920, 1080), 'Title screen behind the menu (logo is drawn by the game)',
         'Freelancer style space scene: a big space station with a habitat ring, a trade lane of glowing rings, an Earth-like planet with city lights, a freighter, a colourful nebula, a bright sun. Keep the middle/top fairly calm for the logo.')
    save(load, 'backgrounds', 'loading.jpg', (1920, 1080), 'Loading screen',
         'The Sparrow (small white/blue fighter) chased by two red Black Nova pirate fighters firing lasers, a station, trade lane rings, a planet, nebula, sun.')
    rooms = [('station', 'Docked at a space station: the main station menu (hangar with the Sparrow on the pad)', 'Inside a big space station hangar: landing pad with a small fighter, docking slot looking out to space, crew, lights'),
             ('market', 'Station market screen', 'A busy cargo market inside a space station: crates, containers, traders, price screens'),
             ('equipment', 'Equipment shop screen', 'A ship equipment workshop: lasers, missiles, shield generators on racks, robot arms'),
             ('shipyard', 'Shipyard screen', 'A shipyard hall with a starfighter being worked on, big windows to space'),
             ('bar', 'The bar (patrons are shown on top)', 'A smoky sci-fi space station bar: neon lights, counter, bottles, pilots at tables, window to space'),
             ('bulletin', 'Bulletin board (contracts) screen', 'A station notice board area: big holographic screens with job offers'),
             ('commander', 'Commander screen', 'The pilot quarters on a station: bunk, locker, flight suit, window to space'),
             ('outpost', 'Docked at a trading outpost', 'A small rusty trading outpost interior, cargo and miners'),
             ('battleship', 'Docked on a Navy battleship', 'A military hangar deck on a huge navy battleship, fighters lined up, navy crew'),
             ('pirbase', 'Docked at a Black Nova pirate rock', 'A pirate base carved into an asteroid: dark, red lights, stolen cargo, rough pilots'),
             ('options', 'Options screen', 'A dark ship computer console, calm'),
             ('hof', 'Hall of Fame screen', 'A wall of honour with portraits and medals of famous space pilots, golden light')]
    for i, (k, what, pr) in enumerate(rooms):
        save(interior(k, seed=i) if want('backgrounds') else None, 'backgrounds', k + '.jpg', (1920, 1080), what, pr)
    save(space_scene(7, planet=(960, 1700, 900), pcol=(200, 120, 70)) if want('backgrounds') else None, 'backgrounds', 'port.jpg', (1920, 1080),
         'Landed at a planet spaceport (city ports like Olympus Port, London Spaceport)', 'A spaceport on a planet surface: landing pad with a small fighter, city towers, alien sky, a big moon')
    save(space_scene(9) if want('backgrounds') else None, 'backgrounds', 'map.jpg', (1920, 1080), 'Behind the galaxy map and the star chart (dark!)', 'A very dark deep-space star field with a faint nebula, almost black so the map stays readable')
    save(space_scene(11, planet=(960, 1500, 700), pcol=(90, 90, 110)) if want('backgrounds') else None, 'backgrounds', 'gameover.jpg', (1920, 1080), 'Game over (your ship is destroyed)', 'Wreckage of a small fighter drifting in space, burning debris, a planet below')
    # ------------- cut scenes
    cs = [('intro', 'Gateway Station above Earth; a message from uncle Pete', 'Gateway Station high above Earth, the Sparrow docked, a hologram message of an old pilot'),
          ('mars', 'Olympus Port on Mars, Dr Ilsa Varga\'s clinic', 'Olympus Port on Mars: red dusty sky, domes, the clinic of a scientist'),
          ('crystals', 'Varga\'s lab: the singing crystals', 'A science lab with strange glowing blue-green crystals humming on a table'),
          ('lazarus', 'The wreck of the Lazarus in the Barnard Drift', 'A torn-open derelict ship tumbling among ice asteroids around a red dwarf star'),
          ('admiral', 'Admiralty Station at Sirius, Admiral Hale', 'A navy admiral\'s office on a station, a big window to a blue-white star and navy ships'),
          ('vex', 'The Nightfall explodes at Wolf 359', 'A big black pirate flagship exploding in space near a lawless station'),
          ('report', 'Back at Admiralty Station: the Kharr mothership plan', 'A navy briefing room, hologram of a huge alien mothership'),
          ('end', 'The Kharr mothership is destroyed - the end', 'A huge alien mothership breaking apart in a golden explosion, a small fighter flying away, sunrise over a planet')]
    pl = {'intro': (500, 1300, 800), 'mars': (1400, 1500, 900), 'lazarus': (300, 1200, 500), 'admiral': (1600, 1400, 700),
          'vex': None, 'end': (960, 1900, 1100)}
    pc = {'intro': (40, 110, 220), 'mars': (200, 90, 40), 'lazarus': (150, 170, 190), 'admiral': (170, 170, 190), 'end': (200, 150, 90)}
    for i, (k, what, pr) in enumerate(cs):
        if not want('cutscenes'): img = None
        elif k in ('crystals', 'report'): img = interior('lab' if k == 'crystals' else 'office', seed=20 + i)
        else: img = space_scene(30 + i, planet=pl.get(k), pcol=pc.get(k, (100, 100, 140)), sunc=(255, 140, 80) if k == 'vex' else (255, 230, 170))
        save(img, 'cutscenes', k + '.jpg', (1920, 1080), what, pr)
    # ------------- portraits
    people = [('jack', 'Commander Jack "Stronkie" Stronks - the player (Mark)', 'Young space pilot with a headset, flight suit, friendly brave face'),
              ('pete', 'Uncle Pete Stronks (shown as a hologram message)', 'Old grey-bearded space trader, warm smile, as a green-blue hologram'),
              ('varga', 'Dr Ilsa Varga, scientist on Mars', 'Clever woman scientist in her 40s, lab coat, dark hair, Mars clinic'),
              ('hale', 'Admiral Hale of the Federal Navy', 'Stern older navy admiral, dark skin, grey hair, white uniform with medals'),
              ('vex', 'Vex Morrow, leader of the Black Nova pirates', 'Scarred pirate captain, mean grin, black and red armour'),
              ('kharr', 'The Kharr (alien)', 'Insect/reptile alien with green glowing eyes, organic armour'),
              ('narrator', 'Narrator pages (no person: a space picture)', 'A small fighter over a blue planet, stars')]
    FACES = json.load(open(os.path.join(HERE, 'faces.json')))
    for k, what, pr in people:
        if k in FACES:
            LIST.append({'folder': 'portraits', 'file': k + '.jpg', 'size': '900x1125', 'what': 'YOUR PICTURE (%s): %s' % (FACES[k][0], FACES[k][1]), 'prompt': ''})
            continue
        save(portrait(k) if want('portraits') else None, 'portraits', k + '.png', (512, 640), what, pr + ' - portrait from the chest up, looking at the camera')
    pn = ['CAPTAIN ROSA VEGA', 'OLD JEB HARLAN', 'DOCTOR YUKI TANAKA', 'SERGEANT OMAR REYES', 'LENA KOVAC', 'BROTHER AMOS', 'MIRA OKONKWO', 'THE DUTCHMAN']
    pdesc = ['a tough woman freighter captain', 'an old bearded miner', 'a Japanese woman doctor', 'a navy sergeant with a helmet',
             'a young woman mechanic with goggles', 'a bald monk with a beard', 'a Nigerian woman trader', 'a mysterious old Dutch smuggler']
    for k in range(18):
        key = 'patron_%d' % k
        if key in FACES:
            LIST.append({'folder': 'portraits', 'file': key + '.jpg', 'size': '900x1125', 'what': 'Bar regular %d - YOUR PICTURE (%s): %s' % (k, FACES[key][0], FACES[key][1]), 'prompt': ''})
            continue
        save(portrait('patron_%d' % k) if want('portraits') else None, 'portraits', 'patron_%d.png' % k, (512, 640),
             'Bar patron %d: %s' % (k, pn[k]), pd := 'Bar patron %s, %s, in a space bar, portrait from the chest up' % (pn[k].title(), pdesc[k]))
    # ------------- planets and suns
    for s in U['systems']:
        for p in s['planets']:
            st = STYLE[p['name']]
            save(planet_tex(p['name'], p['colour'], st) if want('planets') else None, 'planets', slug(p['name']) + '.jpg', (2048, 1024),
                 '%s (%s): %s' % (p['name'], s['name'], WORDS[st]),
                 'Seamless equirectangular (2:1) planet surface map of %s, photo-realistic, as seen from orbit' % WORDS[st])
    sn = ['yellow (like our Sun)', 'orange', 'red dwarf', 'white', 'blue-white']
    for st in range(5):
        col = next(s['sun_colour'] for s in U['systems'] if s['star'] == st)
        save(sun_tex(st, col) if want('suns') else None, 'suns', 'sun_%d.jpg' % st, (1024, 512), 'Surface of a %s star' % sn[st],
             'Seamless equirectangular map of a %s star surface: granulation, sunspots, bright' % sn[st])
    tints = [((90, 60, 150), (40, 110, 170)), ((150, 80, 40), (90, 50, 120)), ((150, 40, 40), (60, 30, 90)),
             ((70, 90, 150), (110, 110, 140)), ((40, 90, 170), (120, 60, 160))]
    for st in range(5):
        save(sky(100 + st, [C(*tints[st][0]), C(*tints[st][1])]) if want('space') else None, 'space', 'sky_%d.jpg' % st, (4096, 2048),
             'Space sky (stars and nebula) around a %s star' % sn[st],
             'Seamless equirectangular 360 degree space panorama: stars, the Milky Way band and a %s nebula' % ('purple-blue', 'orange-purple', 'deep red', 'pale blue', 'blue-violet')[st])
    # ------------- ship and station textures
    hulls = [('sparrow', (0.82, 0.85, 0.9), (0.2, 0.45, 0.85), 1, 'player'), ('falcon', (0.75, 0.78, 0.82), (0.9, 0.5, 0.1), 1, 'player'),
             ('condor', (0.6, 0.64, 0.7), (0.2, 0.5, 0.3), 1, 'player'), ('mule', (0.75, 0.62, 0.3), (0.3, 0.3, 0.35), 1, 'player'),
             ('valkyrie', (0.35, 0.38, 0.45), (0.8, 0.15, 0.15), 1, 'player'), ('talon', (0.25, 0.22, 0.22), (0.8, 0.1, 0.1), 1, 'pirate'),
             ('corsair', (0.3, 0.25, 0.25), (0.9, 0.2, 0.1), 1, 'pirate'), ('lancer', (0.88, 0.9, 0.95), (0.15, 0.3, 0.8), 1, 'police'),
             ('hauler', (0.7, 0.6, 0.35), (0.25, 0.25, 0.3), 1, 'trader'), ('kharr', (0.2, 0.35, 0.15), (0.5, 0.8, 0.3), 3, 'alien'),
             ('nightfall', (0.12, 0.1, 0.12), (0.8, 0.0, 0.1), 1, 'boss'), ('mothership', (0.18, 0.3, 0.12), (0.4, 0.9, 0.3), 3, 'alien'),
             ('missile', (0.8, 0.8, 0.8), (0.9, 0.2, 0.1), 1, 'missile')]
    for i, (k, b, a, mode, role) in enumerate(hulls):
        save(panels(1024, 1024, b, a, 50 + i, stripes=role in ('police', 'player', 'pirate', 'boss'), organic=mode == 3) if want('ships') else None,
             'ships', k + '.png', (1024, 1024), 'Hull texture of the %s (%s), wrapped on the 3D ship' % (k.upper(), role),
             'Seamless tileable square sci-fi spaceship hull plating texture, %s colour scheme' % ('organic alien' if mode == 3 else role))
    stx = [('station', (0.7, 0.72, 0.78), True), ('outpost', (0.55, 0.5, 0.42), True), ('battleship', (0.5, 0.55, 0.65), True),
           ('pirbase', (0.32, 0.27, 0.24), False), ('gate', (0.6, 0.62, 0.7), True), ('ring', (0.65, 0.65, 0.72), True),
           ('asteroid', (0.42, 0.38, 0.34), False), ('crate', (0.6, 0.5, 0.2), False), ('lazarus', (0.45, 0.42, 0.4), False)]
    for i, (k, b, lights) in enumerate(stx):
        if not want('stations'): img = None
        elif k in ('asteroid', 'pirbase'):
            img = planet_tex(k, b, 'rock', 1024, 1024)
        else: img = panels(1024, 1024, b, (0.9, 0.6, 0.2), 80 + i, stripes=k in ('gate', 'ring', 'crate'), lights=lights)
        save(img, 'stations', k + '.png', (1024, 1024), 'Texture of the %s' % k, 'Seamless tileable square texture: %s' % {
            'station': 'space station hull plating with windows and lights', 'outpost': 'old industrial outpost metal plating with lights',
            'battleship': 'grey navy warship armour plating with portholes', 'pirbase': 'dark rough asteroid rock with metal patches',
            'gate': 'jump gate structure metal with blue energy conduits', 'ring': 'trade lane ring metal with yellow and black hazard stripes',
            'asteroid': 'grey-brown asteroid rock surface', 'crate': 'cargo container metal with stencil marks', 'lazarus': 'burnt, torn starship hull plating'}[k])
    # ------------- shipyard showcase pictures
    for i, s in enumerate(U['ships']):
        k = s['model']
        if want('shipyard'):
            img = space_scene(60 + i, planet=(1500, 1100, 500), pcol=(80, 120, 180))
            d = ImageDraw.Draw(img); f = font(120)
            w = d.textlength(k.upper(), font=f); d.text(((1280 * 1.5 - w) / 2, 380), k.upper(), font=f, fill=(255, 255, 255), stroke_width=4, stroke_fill=(0, 0, 0))
        else: img = None
        save(img, 'shipyard', k + '.jpg', (1280, 720), 'Shipyard picture of the %s' % s['name'],
             'The %s spaceship (%s) in a shipyard hangar, dramatic lighting' % (k.title(), s['name'].split('  ')[-1].lower()))
    # ------------- goods and equipment icons
    gc = [(120, 200, 80), (200, 160, 220), (120, 255, 120), (200, 120, 60), (255, 210, 90), (240, 80, 80), (80, 180, 255), (150, 150, 160),
          (180, 190, 210), (120, 110, 100), (160, 130, 100), (230, 230, 250)]
    gdesc = ['crates of fresh food', 'rolls of cloth', 'glowing radioactive barrels', 'bottles of liquor', 'luxury goods (jewels, perfume)',
             'medicine boxes with a red cross', 'computer chips and terminals', 'machine parts and gears', 'metal alloy bars', 'boxes of laser guns',
             'chunks of raw ore', 'shiny platinum bars']
    for i, g in enumerate(U['goods']):
        save(icon(g['name'].replace(' ', '\n') if len(g['name']) > 10 else g['name'], '', gc[i], i) if want('goods') else None,
             'goods', slug(g['name']) + '.png', (256, 256), 'Market icon: ' + g['name'], 'Square icon picture of %s, on a dark background' % gdesc[i])
    for i, e in enumerate(U['equip']):
        nm = e['name'].split('  ')[0].replace(' (FILL THE TANK)', '')
        save(icon(nm if len(nm) < 15 else nm.replace(' ', '\n', 1), '', (255, 160, 60), i, kind='eq') if want('equipment') else None,
             'equipment', 'eq_%02d.png' % i, (256, 256), 'Equipment icon: ' + e['name'].strip(), 'Square icon picture of a spaceship %s, on a dark background' % nm.lower())
    # ------------- ui
    save(logo() if want('ui') else None, 'ui', 'logo.png', (1400, 360), 'The game logo on the title screen (transparent PNG)', 'Game logo "STRONKIE\'S SPACE TRADER" chrome and gold letters, transparent background')
    save(cockpit() if want('ui') else None, 'ui', 'cockpit.png', (1920, 1080), 'Cockpit frame around the flight view (transparent PNG, the window must stay see-through)', 'First person starfighter cockpit frame, dashboard at the bottom, struts at the sides, the window area fully transparent')
    ban = os.path.join(EXTRA, 'Stronkie_Soft_Banner_2026.jpg')
    if want('ui') and os.path.exists(ban): b = Image.open(ban)
    else: b = Image.new('RGB', (2576, 859), (20, 20, 40)) if want('ui') else None
    save(b, 'ui', 'stronkie_soft_banner.jpg', (2576, 859), 'Stronkie Soft banner shown when the game starts (your 2026 banner)', '')
    # Mark's own picture of Gateway Station (Sol): not made here, keep the same layout to replace it
    LIST.append({'folder': 'stations', 'file': 'sol_station_views.png', 'size': '1536x1024',
                 'what': "YOUR PICTURE: Gateway Station (Sol), the Trident Hub, from 6 sides. The game builds the station in this shape and paints it with these views. A sharper version must keep the same layout (top/bottom/rear on the top row, left/front/right below, the station in the same place in each view).", 'prompt': ''})
    json.dump(LIST, open(os.path.join(HERE, 'art_list.json'), 'w'), indent=1)
    print('art: %d pictures' % len(LIST))

if __name__ == '__main__':
    main()
