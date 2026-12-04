#!/usr/bin/env python3
"""make_gfx.py - the graphics of Stronkie's Space Trader.
Writes build/gen/gfx.i (font, tables, palettes, logo, packed pictures and
portraits) and build/gen/dashpics.i (chip: dashboard and title panel),
plus PNG previews in build/gen."""
import os, sys, re, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, '..', 'build', 'gen')
ASSETS = os.path.join(HERE, '..', 'assets')
FONTB = '/usr/share/fonts/truetype/google-fonts/Poppins-Bold.ttf'
if not os.path.exists(FONTB): FONTB = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'

def c12(v): return ((v >> 8) & 15) * 17, ((v >> 4) & 15) * 17, (v & 15) * 17
PAL_DASH = [0x000, 0x333, 0x666, 0x999, 0xfff, 0x113, 0x36d, 0x3cd, 0x3c4, 0xfd3, 0xf82, 0xe33, 0x711, 0x152, 0x849, 0x864]
PAL_TITLE = PAL_DASH[:14] + [0xfac, 0x18b]   # title panel: pink and blue for the Stronkie Soft logo
PAL_MENU = [0x000, 0xfff, 0xbbb, 0x777, 0x444, 0xfc9, 0xc86, 0x742, 0xd22, 0xf80, 0xfd2, 0x3b4, 0x3cd, 0x36c, 0x124, 0x849]

# ---------------------------------------------------------------- helpers
def planar(idx):
    """indexed numpy image (h, w) -> bytes: per row 4 planes of w/8 bytes"""
    h, w = idx.shape
    assert w % 8 == 0
    out = bytearray()
    for y in range(h):
        for p in range(4):
            bits = ((idx[y] >> p) & 1).astype(np.uint8)
            out += np.packbits(bits).tobytes()
    return bytes(out)

def image_bytes(idx):
    h, w = idx.shape
    return bytes([(w // 8) >> 8, (w // 8) & 255, h >> 8, h & 255]) + planar(idx)

def rle(data):
    out = bytearray(); i = 0; lit = bytearray()
    def flush():
        nonlocal lit
        while lit:
            chunk = lit[:128]; lit = lit[128:]
            out.append(len(chunk) - 1); out.extend(chunk)
    while i < len(data):
        j = i
        while j < len(data) and data[j] == data[i] and j - i < 130: j += 1
        if j - i >= 3:
            flush(); out.append(0x80 | (j - i - 3)); out.append(data[i]); i = j
        else:
            lit.append(data[i]); i += 1
    flush()
    return bytes(out)

def dcb(label, data, L):
    L.append(label + ':')
    for i in range(0, len(data), 32):
        L.append('\tdc.b\t' + ','.join('$%02x' % b for b in data[i:i + 32]))

def quant(img, pal, dither=False):
    """RGB PIL image -> index array using the 12 bit palette"""
    pimg = Image.new('P', (1, 1))
    flat = []
    for v in pal: flat += list(c12(v))
    flat += [0] * (768 - len(flat))
    pimg.putpalette(flat)
    q = img.convert('RGB').quantize(palette=pimg, dither=Image.Dither.FLOYDSTEINBERG if dither else Image.Dither.NONE)
    a = np.array(q, dtype=np.uint8)
    a[a >= len(pal)] = 0
    return a

def preview(idx, pal, name, scale=2):
    rgb = np.array([c12(v) for v in pal], dtype=np.uint8)[idx]
    Image.fromarray(rgb).resize((idx.shape[1] * scale, idx.shape[0] * scale), Image.NEAREST).save(os.path.join(OUT, name))

# ---------------------------------------------------------------- font
def font():
    txt = open(os.path.join(ASSETS, 'font_gz.txt')).read()
    vals = [int(v, 16) for v in re.findall(r'\$([0-9a-fA-F]{2})', txt)]
    g = [vals[i * 8:i * 8 + 8] for i in range(96)]
    fix = {'$': [0x18, 0x3e, 0x60, 0x3c, 0x06, 0x7c, 0x18, 0x00], '?': [0x3c, 0x66, 0x06, 0x0c, 0x18, 0x00, 0x18, 0x00],
           "'": [0x18, 0x18, 0x30, 0x00, 0x00, 0x00, 0x00, 0x00], '_': [0, 0, 0, 0, 0, 0, 0, 0x7e],
           '@': [0x3c, 0x66, 0x6e, 0x6e, 0x60, 0x62, 0x3c, 0x00], '!': [0x18, 0x18, 0x18, 0x18, 0x00, 0x18, 0x18, 0x00],
           '[': [0x3c, 0x30, 0x30, 0x30, 0x30, 0x30, 0x3c, 0x00], ']': [0x3c, 0x0c, 0x0c, 0x0c, 0x0c, 0x0c, 0x3c, 0x00]}
    for ch, gl in fix.items(): g[ord(ch) - 32] = gl
    return bytes(sum(g, []))

# ---------------------------------------------------------------- dashboard
def text8(dr, x, y, s, col, fnt):
    for i, ch in enumerate(s):
        gl = fnt[(ord(ch) - 32) * 8:(ord(ch) - 32) * 8 + 8]
        for r in range(8):
            for b in range(8):
                if gl[r] & (0x80 >> b): dr.point((x + i * 8 + b, y + r), fill=col)

LOGO_IDX = {(10, 10, 30): 5, (20, 130, 190): 15, (40, 200, 240): 7, (255, 255, 255): 4,
            (255, 226, 30): 9, (225, 150, 0): 10, (255, 160, 200): 14}
def logo_native():
    from PIL import Image
    a = np.array(Image.open(os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'assets', 'stronkiesoft_logo_x2.png')).convert('RGBA'))
    return a[0::2, 0::2]
def paste_logo(t, x0, y0):
    a = logo_native()
    for y in range(a.shape[0]):
        for x in range(a.shape[1]):
            r, g, b, al = a[y, x]
            if al > 127: t[y0 + y, x0 + x] = LOGO_IDX[(int(r), int(g), int(b))]

def dashboard(fnt, title=False, demo=False):
    W, H = 320, 72
    im = Image.new('P', (W, H), 0); dr = ImageDraw.Draw(im)
    Y = lambda y: y - 184
    # frame
    dr.rectangle([0, 2, 319, 71], fill=5)
    dr.line([0, 2, 319, 2], fill=6)
    if title:
        dr.rectangle([4, 5, 315, 68], outline=6, fill=0)
        text8(dr, 32, 10, "CREATED BY MARK STRONKS", 9, fnt)
        text8(dr, 96, 22, "STRONKIE SOFT", 10, fnt)
        text8(dr, 20, 36, "FOR THE AMIGA 500 (C) 2026", 3, fnt)
        if demo:
            dr.rectangle([236, 22, 307, 44], fill=11, outline=4)
            text8(dr, 252, 29, "DEMO", 4, fnt)
            text8(dr, 24, 52, "FREE DEMO - FIRE OR 1: PLAY", 4, fnt)
        else:
            text8(dr, 40, 52, "FIRE OR 1: NEW GAME", 4, fnt)
        return np.array(im, dtype=np.uint8)
    # left gauges
    labels = ['SH', 'HU', 'FU', 'CT', 'LT', 'AL']
    for i, l in enumerate(labels):
        y = Y(189 + i * 11)
        text8(dr, 4, y, l, 3, fnt)
        dr.rectangle([26, y, 26 + 48 - 1, y + 6], fill=1)
    # scanner
    cx, cy, rx, ry = 160, Y(221), 72, 26
    dr.rectangle([82, 5, 237, 69], fill=0)
    for k in (1.0, 0.66, 0.33):
        dr.ellipse([cx - rx * k, cy - ry * k, cx + rx * k, cy + ry * k], outline=13)
    dr.line([cx - rx, cy, cx + rx, cy], fill=13)
    dr.line([cx, cy - ry, cx, cy + ry], fill=13)
    dr.line([cx - rx * 0.7, cy - ry * 0.7, cx, cy], fill=13)
    dr.line([cx + rx * 0.7, cy - ry * 0.7, cx, cy], fill=13)
    dr.polygon([(cx - 3, cy + 2), (cx + 3, cy + 2), (cx, cy - 2)], fill=8)
    # right side
    ccx, ccy = 271, Y(203)
    dr.ellipse([ccx - 14, ccy - 14, ccx + 14, ccy + 14], fill=0, outline=6)
    dr.point((ccx, ccy), fill=2)
    text8(dr, 288, Y(192) - 0, '', 3, fnt)
    for i, l in enumerate(['SP', 'RL', 'DC']):
        y = Y(222 + i * 11)
        text8(dr, 244, y, l, 3, fnt)
        dr.rectangle([262, y, 262 + 52 - 1, y + 6], fill=1)
        if i:
            dr.line([262 + 26, y, 262 + 26, y + 6], fill=2)
    for k in range(4):
        dr.rectangle([290 + k * 7, Y(210), 290 + k * 7 + 4, Y(210) + 5], fill=1)
    dr.line([0, 0, 319, 0], fill=0); dr.line([0, 1, 319, 1], fill=0)
    a = np.array(im, dtype=np.uint8)
    a[0:2, :] = 0
    return a

def dash_raw(idx):
    # interleaved rows: per row 4 planes x 40 bytes
    return planar(idx)

# ---------------------------------------------------------------- logo
def logo():
    W, H = 288, 40
    S = 4
    big = Image.new('RGB', (W * S, H * S), (0, 0, 0)); dr = ImageDraw.Draw(big)
    f1 = ImageFont.truetype(FONTB, 13 * S)
    f2 = ImageFont.truetype(FONTB, 22 * S)
    def ctext(y, s, f, fill, off=(0, 0)):
        w = dr.textlength(s, font=f)
        dr.text(((W * S - w) / 2 + off[0], y + off[1]), s, font=f, fill=fill)
    for f, y, s in ((f1, -2 * S, "STRONKIE'S"), (f2, 9 * S, "SPACE TRADER")):
        ctext(y, s, f, (255, 0, 0), (2 * S, 2 * S))        # red shadow
        ctext(y, s, f, (255, 200, 30))                     # gold
    im = big.resize((W, H), Image.LANCZOS)
    a = np.array(im).astype(int)
    idx = np.zeros((H, W), np.uint8)
    lum = a.sum(axis=2)
    red = (a[:, :, 0] > 120) & (a[:, :, 1] < 90)
    gold = (a[:, :, 1] > 110)
    idx[red] = 8
    idx[gold] = 2
    idx[(a[:, :, 1] > 200) & (a[:, :, 2] > 40)] = 2
    # a white highlight line on the top of the letters
    top = np.zeros_like(gold); top[1:] = gold[1:] & ~gold[:-1]
    idx[top] = 1
    return idx

# ---------------------------------------------------------------- portraits
def grad(dr, box, c1, c2):
    x0, y0, x1, y1 = [int(v) for v in box]
    for y in range(y0, y1):
        t = (y - y0) / max(1, y1 - y0 - 1)
        c = tuple(int(c1[i] + (c2[i] - c1[i]) * t) for i in range(3))
        dr.line([x0, y, x1, y], fill=c)

def portrait(kind):
    S = 4; W, H = 96 * S, 112 * S
    im = Image.new('RGB', (W, H)); dr = ImageDraw.Draw(im)
    random.seed(kind)
    skin = {'jack': (240, 190, 150), 'pete': (225, 170, 130), 'varga': (235, 185, 150), 'hale': (150, 100, 70),
            'vex': (200, 160, 130)}.get(kind, (0, 0, 0))
    shade = tuple(int(c * 0.72) for c in skin)
    bgs = {'jack': ((20, 40, 90), (10, 15, 40)), 'pete': ((30, 70, 60), (5, 20, 20)), 'varga': ((60, 30, 80), (20, 10, 40)),
           'hale': ((30, 50, 110), (10, 20, 50)), 'vex': ((90, 20, 20), (30, 5, 5)), 'kharr': ((40, 70, 20), (5, 20, 5))}[kind]
    grad(dr, (0, 0, W, H), *bgs)
    for i in range(14):
        x, y = random.randrange(W), random.randrange(H // 2)
        dr.rectangle([x, y, x + S - 1, y + S - 1], fill=(200, 200, 230))
    if kind == 'kharr':
        # an insect like alien
        body = (90, 50, 110)
        dr.ellipse([W * 0.12, H * 0.72, W * 0.88, H * 1.2], fill=body)
        dr.polygon([(W * .3, H * .78), (W * .5, H * .95), (W * .7, H * .78)], fill=(60, 30, 80))
        dr.line([W * .38, H * .2, W * .2, H * .02], fill=(110, 170, 60), width=3 * S)
        dr.line([W * .62, H * .2, W * .8, H * .02], fill=(110, 170, 60), width=3 * S)
        dr.ellipse([W * .17, H * .0, W * .25, H * .06], fill=(240, 220, 60))
        dr.ellipse([W * .75, H * .0, W * .83, H * .06], fill=(240, 220, 60))
        dr.polygon([(W * .2, H * .35), (W * .5, H * .12), (W * .8, H * .35), (W * .66, H * .78), (W * .5, H * .85), (W * .34, H * .78)],
                   fill=(110, 170, 60))
        dr.polygon([(W * .5, H * .12), (W * .8, H * .35), (W * .66, H * .78), (W * .5, H * .85)], fill=(80, 130, 40))
        for sx in (-1, 1):
            cx = W * (.5 + sx * .17)
            dr.ellipse([cx - W * .13, H * .3, cx + W * .13, H * .52], fill=(20, 10, 10))
            dr.ellipse([cx - W * .06, H * .33, cx - W * .01, H * .38], fill=(240, 80, 60))
            dr.ellipse([cx + W * .02, H * .4, cx + W * .05, H * .43], fill=(180, 40, 40))
        dr.polygon([(W * .42, H * .7), (W * .35, H * .86), (W * .46, H * .78)], fill=(230, 220, 160))
        dr.polygon([(W * .58, H * .7), (W * .65, H * .86), (W * .54, H * .78)], fill=(230, 220, 160))
        return im.resize((96, 112), Image.LANCZOS)
    suit = {'jack': (40, 90, 170), 'pete': (110, 80, 50), 'varga': (230, 230, 235), 'hale': (25, 35, 90), 'vex': (40, 40, 45)}[kind]
    # shoulders
    dr.rounded_rectangle([W * .05, H * .74, W * .95, H * 1.3], radius=30 * S, fill=suit)
    dsuit = tuple(int(c * .7) for c in suit)
    dr.polygon([(W * .5, H * .74), (W * .95, H * .78), (W * .95, H), (W * .6, H)], fill=dsuit)
    # neck
    dr.rectangle([W * .40, H * .58, W * .60, H * .80], fill=shade)
    # collar
    if kind == 'varga':
        dr.polygon([(W * .36, H * .74), (W * .5, H * .92), (W * .64, H * .74), (W * .6, H * 1.0), (W * .4, H * 1.0)], fill=(160, 40, 120))
        dr.polygon([(W * .3, H * .74), (W * .5, H * .95), (W * .36, H * 1.0)], fill=(205, 205, 215))
        dr.polygon([(W * .7, H * .74), (W * .5, H * .95), (W * .64, H * 1.0)], fill=(205, 205, 215))
    elif kind == 'hale':
        dr.polygon([(W * .38, H * .76), (W * .5, H * .9), (W * .62, H * .76)], fill=(240, 240, 240))
        for k in range(3):
            dr.rectangle([W * (.14 + k * .05), H * .86, W * (.17 + k * .05), H * .9], fill=(230, 190, 40))
        dr.rectangle([W * .66, H * .84, W * .84, H * .87], fill=(230, 190, 40))
        dr.rectangle([W * .66, H * .89, W * .84, H * .92], fill=(200, 40, 40))
    elif kind == 'jack':
        dr.rectangle([W * .38, H * .74, W * .62, H * .79], fill=(230, 140, 30))
        dr.ellipse([W * .66, H * .84, W * .78, H * .94], fill=(240, 200, 40))   # Stronkie Soft badge
        dr.line([W * .5, H * .79, W * .5, H], fill=(20, 50, 110), width=2 * S)
    elif kind == 'pete':
        dr.polygon([(W * .38, H * .76), (W * .5, H * .86), (W * .62, H * .76)], fill=(200, 170, 120))
        dr.rectangle([W * .2, H * .86, W * .32, H * .95], fill=(80, 60, 40))
    elif kind == 'vex':
        dr.polygon([(W * .3, H * .74), (W * .5, H * .86), (W * .7, H * .74), (W * .78, H * .8), (W * .5, H * .95), (W * .22, H * .8)],
                   fill=(70, 20, 20))
        for k in range(4):
            dr.ellipse([W * (.25 + k * .15), H * .9, W * (.29 + k * .15), H * .94], fill=(180, 180, 190))
    # head
    hx0, hy0, hx1, hy1 = W * .27, H * .16, W * .73, H * .66
    if kind == 'varga': hx0, hx1 = W * .29, W * .71
    if kind == 'hale': hx0, hx1 = W * .26, W * .74
    dr.ellipse([hx0 - W * .03, H * .36, hx0 + W * .05, H * .48], fill=shade)          # ears
    dr.ellipse([hx1 - W * .05, H * .36, hx1 + W * .03, H * .48], fill=shade)
    dr.ellipse([hx0, hy0, hx1, hy1], fill=skin)
    dr.chord([hx0, hy0, hx1, hy1], -70, 70, fill=tuple(int(c * .86) for c in skin))
    # hair
    hair = {'jack': (110, 60, 25), 'pete': (200, 200, 200), 'varga': (25, 15, 10), 'hale': (50, 40, 35), 'vex': (20, 20, 20)}[kind]
    if kind == 'jack':
        dr.chord([hx0 - 4 * S, hy0 - 6 * S, hx1 + 4 * S, H * .44], 180, 360, fill=hair)
        dr.polygon([(W * .3, H * .26), (W * .45, H * .18), (W * .62, H * .29), (W * .52, H * .22)], fill=hair)
        dr.polygon([(W * .55, H * .2), (W * .72, H * .3), (W * .7, H * .2)], fill=hair)
    elif kind == 'pete':
        dr.chord([hx0, hy0 + 2 * S, hx1, H * .4], 180, 360, fill=(235, 190, 150))
        dr.chord([hx0 - 2 * S, H * .22, hx0 + 10 * S, H * .45], 90, 270, fill=hair)
        dr.chord([hx1 - 10 * S, H * .22, hx1 + 2 * S, H * .45], -90, 90, fill=hair)
        dr.chord([hx0 + 2 * S, H * .42, hx1 - 2 * S, H * .74], 0, 180, fill=hair)                    # beard
        dr.ellipse([W * .43, H * .52, W * .57, H * .57], fill=(140, 60, 60))                           # mouth
    elif kind == 'varga':
        dr.chord([hx0 - 6 * S, hy0 - 6 * S, hx1 + 6 * S, H * .5], 180, 360, fill=hair)
        dr.rectangle([hx0 - 6 * S, H * .32, hx0 + 3 * S, H * .72], fill=hair)
        dr.rectangle([hx1 - 3 * S, H * .32, hx1 + 6 * S, H * .72], fill=hair)
        dr.ellipse([W * .4, hy0 - 12 * S, W * .6, hy0 + 4 * S], fill=hair)                            # bun
    elif kind == 'hale':
        dr.chord([hx0 - 2 * S, hy0 + 2 * S, hx1 + 2 * S, H * .42], 180, 360, fill=(170, 170, 170))
        # cap
        dr.chord([hx0 - 6 * S, hy0 - 14 * S, hx1 + 6 * S, H * .36], 180, 360, fill=(25, 35, 90))
        dr.rectangle([hx0 - 4 * S, H * .27, hx1 + 4 * S, H * .31], fill=(20, 20, 30))
        dr.polygon([(hx0 - 2 * S, H * .31), (hx1 + 2 * S, H * .31), (hx1 - 6 * S, H * .35), (hx0 + 6 * S, H * .35)], fill=(15, 15, 20))
        dr.ellipse([W * .45, H * .18, W * .55, H * .25], fill=(230, 190, 40))
    elif kind == 'vex':
        dr.chord([hx0 - 2 * S, hy0 - 4 * S, hx1 + 2 * S, H * .38], 180, 360, fill=hair)
        dr.polygon([(hx0, H * .3), (hx0 - 6 * S, H * .15), (hx0 + 14 * S, H * .22)], fill=hair)
    # eyes
    ey = H * .40
    for sx in (-1, 1):
        cx = W * (.5 + sx * .1)
        if kind == 'vex' and sx == 1:
            dr.ellipse([cx - 6 * S, ey - 5 * S, cx + 6 * S, ey + 5 * S], fill=(15, 15, 15))           # eye patch
            dr.line([cx - 4 * S, ey - 4 * S, hx1 + 2 * S, H * .3], fill=(15, 15, 15), width=S * 2)
            dr.line([cx + 4 * S, ey + 4 * S, hx0 - 2 * S, H * .3], fill=(15, 15, 15), width=S)
            continue
        dr.ellipse([cx - 5 * S, ey - 3 * S, cx + 5 * S, ey + 3 * S], fill=(250, 250, 250))
        iris = {'jack': (60, 120, 200), 'pete': (60, 120, 200), 'varga': (90, 60, 30), 'hale': (60, 40, 20), 'vex': (120, 160, 60)}[kind]
        dr.ellipse([cx - 3 * S, ey - 3 * S, cx + 3 * S, ey + 3 * S], fill=iris)
        dr.ellipse([cx - 1.4 * S, ey - 1.4 * S, cx + 1.4 * S, ey + 1.4 * S], fill=(10, 10, 10))
        brow = hair if kind != 'pete' else (170, 170, 170)
        dr.line([cx - 6 * S, ey - 6 * S, cx + 6 * S, ey - 7 * S + (S * 2 if kind == 'vex' and sx < 0 else 0)], fill=brow, width=2 * S)
    if kind == 'varga':
        for sx in (-1, 1):
            cx = W * (.5 + sx * .1)
            dr.ellipse([cx - 7 * S, ey - 5 * S, cx + 7 * S, ey + 5 * S], outline=(40, 40, 40), width=S)
        dr.line([W * .47, ey, W * .53, ey], fill=(40, 40, 40), width=S)
    # nose and mouth
    dr.polygon([(W * .5, H * .42), (W * .46, H * .5), (W * .52, H * .51)], fill=tuple(int(c * .8) for c in skin))
    if kind != 'pete':
        mouth = {'jack': 'smile', 'varga': 'smile', 'hale': 'flat', 'vex': 'sneer'}[kind]
        if mouth == 'smile':
            dr.arc([W * .42, H * .5, W * .58, H * .58], 20, 160, fill=(150, 50, 50), width=2 * S)
        elif mouth == 'flat':
            dr.line([W * .43, H * .56, W * .57, H * .56], fill=(90, 40, 30), width=2 * S)
            dr.line([W * .42, H * .12 + H * .5, W * .58, H * .62], fill=(110, 70, 50), width=S)
        else:
            dr.line([W * .42, H * .56, W * .58, H * .54], fill=(120, 40, 40), width=2 * S)
            dr.line([W * .36, H * .45, W * .44, H * .6], fill=(170, 80, 80), width=S)               # scar
    if kind == 'jack':   # headset
        dr.arc([hx0 - 3 * S, hy0 - 3 * S, hx1 + 3 * S, H * .6], 180, 360, fill=(50, 50, 55), width=3 * S)
        dr.ellipse([hx0 - 5 * S, H * .36, hx0 + 4 * S, H * .5], fill=(60, 60, 65))
        dr.line([hx0, H * .48, W * .42, H * .58], fill=(60, 60, 65), width=2 * S)
        dr.ellipse([W * .4, H * .56, W * .45, H * .6], fill=(200, 40, 40))
    if kind == 'pete':  # a hologram: scan lines
        for y in range(0, H, 4 * S):
            dr.line([0, y, W, y], fill=(20, 60, 50), width=S)
    return im.resize((96, 112), Image.LANCZOS)

def space_pic():
    S = 4; W, H = 96 * S, 112 * S
    im = Image.new('RGB', (W, H), (0, 0, 10)); dr = ImageDraw.Draw(im)
    random.seed(9)
    for i in range(60):
        x, y = random.randrange(W), random.randrange(H)
        c = random.choice([(255, 255, 255), (200, 200, 255), (255, 220, 160)])
        dr.rectangle([x, y, x + S - 1, y + S - 1], fill=c)
    dr.ellipse([-W * .5, H * .55, W * 1.1, H * 1.6], fill=(40, 90, 180))
    dr.chord([-W * .5, H * .55, W * 1.1, H * 1.6], 200, 290, fill=(70, 150, 220))
    for k in range(5):
        dr.arc([-W * .5 + k * 20, H * .6 + k * 30, W * 1.1 - k * 20, H * 1.6], 200, 320, fill=(60, 160, 80), width=6)
    dr.ellipse([W * .7, H * .1, W * .9, H * .22], fill=(255, 220, 120))
    # a little wireframe ship
    pts = [(W * .3, H * .35), (W * .55, H * .3), (W * .62, H * .38), (W * .4, H * .44)]
    dr.polygon(pts, outline=(255, 255, 255))
    dr.line([pts[0], pts[2]], fill=(255, 255, 255), width=2)
    return im.resize((96, 112), Image.LANCZOS)

def port_pic(kind):
    S = 3; W, H = 144 * S, 150 * S
    im = Image.new('RGB', (W, H)); dr = ImageDraw.Draw(im)
    if kind == 'station':
        grad(dr, (0, 0, W, H), (40, 45, 60), (15, 15, 25))
        # hangar: perspective walls
        vx, vy = W * .5, H * .42
        for k in range(9):
            x = k * W / 8
            dr.line([x, H, vx + (x - vx) * .25, vy + (H - vy) * .25], fill=(70, 80, 100), width=2)
            dr.line([x, 0, vx + (x - vx) * .25, vy - vy * .75], fill=(60, 70, 90), width=2)
        for k in range(1, 6):
            t = k / 6
            y = vy + (H - vy) * t * t
            dr.line([0, y, W, y], fill=(70, 80, 100), width=2)
        dr.rectangle([W * .38, H * .3, W * .62, H * .5], fill=(5, 5, 15), outline=(120, 140, 170), width=3)  # slot
        for i in range(8):
            x = random.randrange(int(W * .4), int(W * .6)); y = random.randrange(int(H * .32), int(H * .48))
            dr.point((x, y), fill=(255, 255, 255))
        for k in range(6):
            dr.ellipse([W * (.08 + k * .16) - 6, 8, W * (.08 + k * .16) + 6, 20], fill=(255, 230, 150))
        # the Sparrow on the pad
        pts = [(W * .2, H * .78), (W * .5, H * .62), (W * .8, H * .78), (W * .62, H * .84), (W * .38, H * .84)]
        dr.polygon(pts, fill=(130, 140, 160), outline=(230, 230, 240))
        dr.polygon([(W * .43, H * .7), (W * .5, H * .64), (W * .57, H * .7)], fill=(60, 140, 220))
        dr.line([pts[0], pts[2]], fill=(200, 200, 210), width=2)
        dr.ellipse([W * .25, H * .86, W * .75, H * .92], fill=(25, 25, 35))
    else:
        grad(dr, (0, 0, W, H * .6), (230, 140, 80), (120, 80, 140))
        dr.ellipse([W * .65, H * .08, W * .85, H * .25], fill=(255, 240, 200))
        grad(dr, (0, int(H * .6), W, H), (120, 70, 40), (60, 35, 20))
        for k in range(7):    # buildings
            x = W * (.05 + k * .13); hgt = H * (.18 + .1 * ((k * 37) % 5) / 5)
            dr.rectangle([x, H * .6 - hgt, x + W * .09, H * .6], fill=(50, 50, 70))
            for wy in range(int(H * .6 - hgt) + 8, int(H * .6) - 4, 14):
                dr.rectangle([x + 6, wy, x + 12, wy + 5], fill=(255, 220, 120))
        dr.rectangle([W * .44, H * .3, W * .48, H * .6], fill=(70, 70, 90))
        dr.ellipse([W * .38, H * .26, W * .54, H * .32], fill=(90, 90, 110))
        dr.ellipse([W * .15, H * .74, W * .85, H * .92], fill=(80, 80, 90), outline=(240, 200, 60), width=3)
        pts = [(W * .25, H * .8), (W * .5, H * .68), (W * .75, H * .8), (W * .6, H * .85), (W * .4, H * .85)]
        dr.polygon(pts, fill=(130, 140, 160), outline=(230, 230, 240))
        dr.polygon([(W * .44, H * .75), (W * .5, H * .7), (W * .56, H * .75)], fill=(60, 140, 220))
    return im.resize((144, 150), Image.LANCZOS)

# ---------------------------------------------------------------- tables
def tables(L):
    L.append('sintab:')
    v = [int(round(16383 * math.sin(i * 2 * math.pi / 256))) for i in range(256)]
    for i in range(0, 256, 16): L.append('\tdc.w\t' + ','.join(str(x) for x in v[i:i + 16]))
    random.seed(5)
    L.append('explotab:')
    pts = []
    for i in range(36):
        a = random.uniform(0, 2 * math.pi); r = random.uniform(0.15, 1.0) ** 0.5
        pts += [int(127 * r * math.cos(a)), int(100 * r * math.sin(a))]
    L.append('\tdc.b\t' + ','.join(str(x) for x in pts))
    L.append('\teven')

def main():
    os.makedirs(OUT, exist_ok=True)
    fnt = font()
    L = ['; generated by tools/make_gfx.py']
    dcb('Font', fnt, L); L.append('\teven')
    tables(L)
    for nm, pal in (('pal_dash', PAL_DASH), ('pal_title', PAL_TITLE), ('pal_menu', PAL_MENU)):
        L.append(nm + ':'); L.append('\tdc.w\t' + ','.join('$%03x' % v for v in pal))
    lg = logo()
    lgd = lg.copy()
    # the demo logo: a red DEMO badge on the right of the top line
    lgd[0:13, 236:286] = 8
    lgd[0, 236:286] = 1; lgd[12, 236:286] = 1; lgd[0:13, 236] = 1; lgd[0:13, 285] = 1
    for i, ch in enumerate('DEMO'):
        gl = fnt[(ord(ch) - 32) * 8:(ord(ch) - 32) * 8 + 8]
        for r in range(8):
            for b in range(8):
                if gl[r] & (0x80 >> b): lgd[3 + r, 245 + i * 8 + b] = 1
    preview(lg, [0x000, 0xfff, 0xfc2, 0xfff, 0xe62, 0xfff, 0xe62, 0xfff, 0xe22] + [0xe22] * 7, 'logo.png')
    L.append('LOGO_X\tequ\t%d' % ((320 - lg.shape[1]) // 2))
    dcb('pic_logo', image_bytes(lg), L); L.append('\teven')
    dcb('pic_logo_demo', image_bytes(lgd), L); L.append('\teven')
    preview(lgd, [0x000, 0xfff, 0xfc2, 0xfff, 0xe62, 0xfff, 0xe62, 0xfff, 0xe22] + [0xe22] * 7, 'logo_demo.png')
    # port pictures
    sizes = {}
    for nm in ('station', 'starport'):
        idx = quant(port_pic(nm), PAL_MENU, dither=True)
        preview(idx, PAL_MENU, 'port_%s.png' % nm)
        data = image_bytes(idx); sizes['PORTPIC_SIZE'] = len(data)
        dcb('pic_' + nm, rle(data), L); L.append('\teven')
    # portraits: 0 jack 1 pete 2 varga 3 hale 4 vex 5 kharr
    kinds = ['jack', 'pete', 'varga', 'hale', 'vex', 'kharr']
    sheet = []
    L.append('portraits:')
    for i in range(6): L.append('\tdc.l\tportrait_%d' % i)
    for i, k in enumerate(kinds):
        idx = quant(portrait(k), PAL_MENU, dither=True)
        sheet.append(idx)
        data = image_bytes(idx); sizes['PORTRAIT_SIZE'] = len(data)
        dcb('portrait_%d' % i, rle(data), L); L.append('\teven')
    sp = quant(space_pic(), PAL_MENU, dither=True); sheet.append(sp)
    dcb('pic_space', rle(image_bytes(sp)), L); L.append('\teven')
    preview(np.concatenate(sheet, axis=1), PAL_MENU, 'portraits.png', 3)
    for k, v in sizes.items(): L.append('%s\tequ\t%d' % (k, v))
    open(os.path.join(OUT, 'gfx.i'), 'w').write('\n'.join(L) + '\n')
    # chip: dashboard and title panel
    C = ['; generated by tools/make_gfx.py (chip memory)']
    d = dashboard(fnt); preview(d, PAL_DASH, 'dash.png')
    dcb('pic_dash', dash_raw(d), C)
    t = np.array(dashboard(fnt, True))
    paste_logo(t, 233, 6); preview(t, PAL_TITLE, 'titlepanel.png')
    dcb('pic_titlepanel', dash_raw(t), C)
    td = dashboard(fnt, True, True); preview(td, PAL_DASH, 'titlepanel_demo.png')
    dcb('pic_titlepanel_demo', dash_raw(td), C)
    C.append('\teven')
    open(os.path.join(OUT, 'dashpics.i'), 'w').write('\n'.join(C) + '\n')
    print('gfx: ok', sizes)

if __name__ == '__main__':
    main()
