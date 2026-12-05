#!/usr/bin/env python3
"""Textures for the inside of the stations (ISS-style modules):
  panels.png   8 x 4 atlas of 256 px wall panels (rack fronts, vents, switch panels, labels, drawers ...)
  screens.png  4 x 2 atlas of 512 x 320 px glowing displays (telemetry, star map, life support ...)
  floor.png    floor grating with yellow guide arrows
  hazard.png   yellow / black hazard stripes
Run from the project: python3 tools/make_station_int.py"""
import os, random, math
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, 'art', 'station_int')
os.makedirs(OUT, exist_ok=True)
F = os.path.join(ROOT, 'fonts')
def font(sz, mono=False, bold=True):
    if mono:
        return ImageFont.truetype(os.path.join(F, 'AnonymousPro-Bold.ttf'), sz)
    return ImageFont.truetype(os.path.join(F, 'FiraSans-Bold.ttf' if bold else 'FiraSans-Regular.ttf'), sz)

R = random.Random(7)
BASES = [(206, 202, 190), (176, 180, 184), (140, 144, 150), (218, 216, 208), (160, 158, 150), (120, 124, 130)]
LABELS = ['PANEL A12', 'POWER DIST', 'O2 LINE', 'SECT D12', 'PWR-CONDUIT 07B', 'COOLANT LOOP B', 'DATA BUS 3', 'AVIONICS',
          'RACK LAB-03', 'CREW STOWAGE', 'FIRE PORT', 'H2O RECOVERY', 'CO2 SCRUBBER', 'COMM RELAY', 'SPARE PARTS', 'NITROGEN',
          'EPS UNIT 4', 'GN&C', 'MDM-07', 'CAMERA PORT', 'FILTER INLET', 'SAMPLE STORE', 'ATU', 'UTILITY OUTLET']
STICK = [(46, 98, 196), (230, 190, 40), (220, 60, 50), (60, 150, 90), (240, 240, 235)]


def bevel(d, x0, y0, x1, y1, c, w=3):
    lt = tuple(min(255, v + 34) for v in c); dk = tuple(max(0, v - 50) for v in c)
    d.rectangle((x0, y0, x1, y1), fill=c)
    for i in range(w):
        d.line((x0 + i, y0 + i, x1 - i, y0 + i), fill=lt); d.line((x0 + i, y0 + i, x0 + i, y1 - i), fill=lt)
        d.line((x0 + i, y1 - i, x1 - i, y1 - i), fill=dk); d.line((x1 - i, y0 + i, x1 - i, y1 - i), fill=dk)


def screw(d, x, y):
    d.ellipse((x - 5, y - 5, x + 5, y + 5), fill=(90, 92, 96)); d.ellipse((x - 3, y - 3, x + 3, y + 3), fill=(175, 178, 182))
    d.line((x - 3, y, x + 3, y), fill=(70, 70, 74), width=1)


def label(d, x, y, text, dark=False, sz=15):
    f = font(sz)
    tw = d.textlength(text, font=f)
    bg, fg = ((30, 32, 36), (235, 235, 230)) if dark else ((240, 238, 228), (25, 25, 28))
    d.rectangle((x, y, x + tw + 10, y + sz + 8), fill=bg, outline=(60, 60, 60))
    d.text((x + 5, y + 2), text, font=f, fill=fg)


def cell(kind):
    c = R.choice(BASES)
    im = Image.new('RGB', (256, 256), c); d = ImageDraw.Draw(im)
    bevel(d, 0, 0, 255, 255, c, 4)
    for sx, sy in ((14, 14), (241, 14), (14, 241), (241, 241)):
        screw(d, sx, sy)
    if kind == 'vent':
        bevel(d, 40, 60, 216, 200, tuple(v - 25 for v in c), 2)
        for y in range(72, 192, 10):
            d.rectangle((52, y, 204, y + 4), fill=(40, 42, 46))
        label(d, 40, 214, R.choice(LABELS))
    elif kind == 'switch':
        bevel(d, 28, 28, 228, 228, (70, 74, 80), 3)
        for r in range(4):
            for k in range(5):
                x, y = 46 + k * 36, 50 + r * 44
                d.rectangle((x, y, x + 20, y + 26), fill=(30, 30, 34))
                d.rectangle((x + 6, y + 4, x + 14, y + 14), fill=(200, 200, 200))
                led = R.choice([(60, 230, 90), (240, 60, 50), (250, 190, 40), (40, 40, 40), (40, 40, 40)])
                d.ellipse((x + 6, y + 30, x + 14, y + 38), fill=led)
        label(d, 34, 224 - 20, R.choice(LABELS), True, 13)
    elif kind == 'drawer':
        for r in range(3):
            y = 24 + r * 72
            bevel(d, 24, y, 232, y + 64, tuple(min(255, v + 8) for v in c), 3)
            d.rectangle((100, y + 26, 156, y + 36), fill=(50, 52, 56))
            label(d, 30, y + 6, R.choice(LABELS), sz=12)
    elif kind == 'stickers':
        for _ in range(R.randint(3, 6)):
            x, y = R.randint(24, 200), R.randint(24, 200); s = R.randint(14, 34)
            d.rectangle((x, y, x + s, y + s * R.choice([1, 0.6])), fill=R.choice(STICK))
        label(d, 30, 100, R.choice(LABELS), sz=18)
        d.rectangle((30, 150, 140, 170), fill=(60, 62, 66))   # velcro strip
    elif kind == 'warning':
        d.polygon([(128, 50), (60, 170), (196, 170)], fill=(245, 200, 30), outline=(20, 20, 20))
        d.text((118, 90), '!', font=font(64), fill=(20, 20, 20))
        label(d, 40, 190, R.choice(['CAUTION: HIGH VOLTAGE', 'CAUTION: LOW PRESSURE', 'HOT SURFACE', 'DO NOT OBSTRUCT']), sz=13)
    elif kind == 'handle':
        d.rectangle((60, 116, 196, 140), fill=(40, 70, 140)); d.rectangle((60, 112, 72, 144), fill=(30, 30, 34)); d.rectangle((184, 112, 196, 144), fill=(30, 30, 34))
        label(d, 30, 40, R.choice(LABELS), sz=16)
        for i in range(8):
            d.rectangle((40 + i * 22, 200, 50 + i * 22, 222), fill=(20, 20, 20) if i % 3 else (240, 240, 240))
    elif kind == 'grille':
        for y in range(40, 220, 12):
            for x in range(40, 220, 12):
                d.ellipse((x, y, x + 6, y + 6), fill=(50, 52, 56))
    elif kind == 'plain':
        d.line((128, 10, 128, 246), fill=tuple(v - 30 for v in c), width=2)
        if R.random() < 0.6: label(d, 24, 30, R.choice(LABELS), sz=14)
    # grime and scratches
    for _ in range(140):
        x, y = R.randint(0, 255), R.randint(0, 255)
        v = R.randint(-18, 10)
        d.point((x, y), fill=tuple(max(0, min(255, cc + v)) for cc in im.getpixel((x, y))))
    return im


def panels():
    kinds = ['plain', 'vent', 'switch', 'drawer', 'stickers', 'warning', 'handle', 'grille']
    at = Image.new('RGB', (2048, 1024))
    for r in range(4):
        for k in range(8):
            kind = kinds[(k + r * 3) % 8] if r < 3 else R.choice(['plain', 'drawer', 'stickers', 'vent', 'handle', 'plain', 'switch', 'grille'])
            at.paste(cell(kind), (k * 256, r * 256))
    at.save(os.path.join(OUT, 'panels.png'), optimize=True)


def screens():
    W, H = 512, 320
    at = Image.new('RGB', (W * 4, H * 2), (0, 0, 0))
    G, A, C, Y = (110, 255, 140), (255, 190, 80), (90, 220, 255), (240, 230, 120)
    def base():
        im = Image.new('RGB', (W, H), (4, 12, 10)); d = ImageDraw.Draw(im)
        for y in range(0, H, 3): d.line((0, y, W, y), fill=(6, 18, 15))
        return im, d
    pages = []
    im, d = base(); f = font(34, True)
    for i, (t, col) in enumerate([('TELEMETRY: LIVE', G), ('ALT    402.1 KM', G), ('VEL    7.66 KM/S', G), ('ORBIT: 92.1 MIN', A), ('POWER BUS A: 98%', A)]):
        d.text((24, 18 + i * 52), t, font=f, fill=col)
    d.rectangle((24, 290, 400, 302), outline=G); d.rectangle((24, 290, 390, 302), fill=(150, 220, 60))
    pages.append(im)
    im, d = base(); cx, cy = 200, 160
    for r in (60, 110, 140): d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=C, width=2)
    for a in range(0, 360, 30): d.line((cx, cy, cx + 140 * math.cos(math.radians(a)), cy + 140 * math.sin(math.radians(a))), fill=(30, 90, 110))
    for _ in range(70):
        x, y = R.gauss(cx, 60), R.gauss(cy, 50); d.ellipse((x - 2, y - 2, x + 2, y + 2), fill=C)
    d.text((360, 20), 'STAR MAP', font=font(26, True), fill=C); d.text((360, 56), 'SECTOR 7G', font=font(22, True), fill=C)
    d.text((360, 250), 'TARGET:', font=font(22, True), fill=A); d.text((360, 278), 'EXO-221B', font=font(22, True), fill=A)
    pages.append(im)
    im, d = base(); f = font(32, True)
    for i, (t, col) in enumerate([('ENV CONTROL', Y), ('O2:  20.9% NOMINAL', G), ('CO2: 0.04% NOMINAL', G), ('CABIN TEMP: 22.3C', G), ('SCRUBBER: 78%', A)]):
        d.text((24, 18 + i * 54), t, font=f, fill=col)
    pages.append(im)
    im, d = base(); f = font(32, True)
    for i, (t, col) in enumerate([('PROPULSION / STATUS', G), ('THRUSTER 3B: STANDBY', Y), ('FUEL: 62%', Y), ('', Y), ('PRESS: 101.3 KPA', Y)]):
        d.text((24, 18 + i * 54), t, font=f, fill=col)
    d.rectangle((24, 190, 480, 206), outline=Y); d.rectangle((24, 190, 306, 206), fill=Y)
    pages.append(im)
    im, d = base(); f = font(28, True)
    for i, t in enumerate(['> LINK ESTABLISHED...', '  SYNC OK', '> HANDSHAKE 0x7F3A', '  DOCK CONTROL READY', '> TRAFFIC: 3 SHIPS', '  BAY 1: CLEAR', '> _']):
        d.text((24, 16 + i * 42), t, font=f, fill=G)
    pages.append(im)
    im, d = base()
    d.text((24, 16), 'POWER GRID', font=font(30, True), fill=C)
    for k in range(8):
        h = R.randint(60, 220); d.rectangle((40 + k * 56, 300 - h, 80 + k * 56, 300), fill=(40, 160, 200) if h < 190 else (230, 120, 40))
    pages.append(im)
    im, d = base()
    d.text((24, 16), 'DOCKING BAY 1', font=font(30, True), fill=A)
    d.rectangle((140, 80, 380, 290), outline=A, width=3); d.polygon([(260, 110), (220, 250), (300, 250)], outline=G, width=3)
    d.text((24, 270), 'CLEAR', font=font(28, True), fill=G)
    pages.append(im)
    im, d = base()
    d.text((24, 16), 'CREW LOG', font=font(30, True), fill=G)
    for i, t in enumerate(['0600 SHIFT CHANGE', '0715 FILTER SWAP D12', '0930 CARGO IN BAY 1', '1100 SCRUBBER CHECK', '1240 PATROL INBOUND']):
        d.text((24, 70 + i * 46), t, font=font(26, True), fill=(160, 230, 170))
    pages.append(im)
    for i, p in enumerate(pages):
        p = p.filter(ImageFilter.GaussianBlur(0.6))
        at.paste(p, ((i % 4) * W, (i // 4) * H))
    at.save(os.path.join(OUT, 'screens.png'), optimize=True)


def floor():
    im = Image.new('RGB', (512, 512), (70, 72, 76)); d = ImageDraw.Draw(im)
    for y in range(0, 512, 8):
        for x in range(0, 512, 8):
            d.rectangle((x + 1, y + 1, x + 6, y + 6), fill=(48, 50, 54) if (x + y) % 16 else (56, 58, 62))
    for k in range(0, 512, 256):
        d.line((0, k, 512, k), fill=(110, 112, 116), width=4); d.line((k, 0, k, 512), fill=(110, 112, 116), width=4)
    for cx in (128, 384):     # yellow guide chevrons along the length (v axis)
        d.line((cx - 40, 300, cx, 260, cx + 40, 300), fill=(225, 175, 40), width=12)
    im.save(os.path.join(OUT, 'floor.png'), optimize=True)


def hazard():
    im = Image.new('RGB', (256, 64), (240, 190, 30)); d = ImageDraw.Draw(im)
    for x in range(-64, 256, 48):
        d.polygon([(x, 64), (x + 24, 64), (x + 88, 0), (x + 64, 0)], fill=(25, 25, 25))
    im.save(os.path.join(OUT, 'hazard.png'))


def plates():
    ## calm hull plates for the walls and ceilings of the bigger rooms
    im = Image.new('RGB', (512, 512), (168, 172, 178)); d = ImageDraw.Draw(im)
    for r in range(4):
        for k in range(4):
            x0, y0 = k * 128, r * 128
            c = R.choice([(170, 174, 180), (162, 166, 172), (176, 178, 182), (158, 162, 168)])
            bevel(d, x0 + 1, y0 + 1, x0 + 126, y0 + 126, c, 2)
            for sx, sy in ((x0 + 8, y0 + 8), (x0 + 119, y0 + 8), (x0 + 8, y0 + 119), (x0 + 119, y0 + 119)):
                d.ellipse((sx - 2, sy - 2, sx + 2, sy + 2), fill=(110, 112, 116))
            if R.random() < 0.15:
                d.rectangle((x0 + 30, y0 + 50, x0 + 98, y0 + 78), fill=(60, 62, 66))
                for y in range(y0 + 54, y0 + 76, 5): d.line((x0 + 34, y, x0 + 94, y), fill=(30, 30, 34), width=2)
    for _ in range(2500):
        x, y = R.randint(0, 511), R.randint(0, 511); v = R.randint(-10, 8)
        d.point((x, y), fill=tuple(max(0, min(255, cc + v)) for cc in im.getpixel((x, y))))
    im.save(os.path.join(OUT, 'plates.png'), optimize=True)


panels(); screens(); floor(); hazard(); plates()
print('ok', os.listdir(OUT))
