"""The people in the station: the realistic characters of the World of Stronkie
PC Edition (World of Stronkie 2 and the remake, wos2pcport data/hd/wos2/cost).

Each costume there is a strip of frames plus a .txt with one line per frame:
x y w h anchor_x anchor_y (the anchor is between the feet).  Frame order:
0-8 facing right (stand, 6 walk, 2 talk), 9-17 facing left, 18-26 front,
27-35 back, then the specials (reach, reach left, dance 4 / jump 2).

Here they become one sheet per character, 7 x 4 cells, feet at the bottom
middle of each cell: row 0 right (stand + 6 walk), row 1 front, row 2 back,
row 3 dance or jump.  Facing left is row 0 mirrored by the game.
usage: make_people.py <wos2pcport>/data/hd/wos2/cost"""
import os, sys, json
from PIL import Image

SRC = sys.argv[1]
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'art', 'people')
os.makedirs(OUT, exist_ok=True)
for f in os.listdir(OUT):
    os.remove(os.path.join(OUT, f))
CW, CH = 200, 320
info = {}
for f in sorted(os.listdir(SRC)):
    if not f.endswith('.txt'):
        continue
    name = f[5:-4]
    strip = Image.open(os.path.join(SRC, f[:-4] + '.png')).convert('RGBA')
    fr = [list(map(int, l.split())) for l in open(os.path.join(SRC, f)) if l.strip()]
    n = len(fr)
    special = list(range(38, n)) if n >= 42 else list(range(36, n))   # dance (humans) / jump (stronkies)
    rows = [list(range(0, 7)), list(range(18, 25)), list(range(27, 34)), special]
    sheet = Image.new('RGBA', (CW * 7, CH * 4), (0, 0, 0, 0))
    for r, row in enumerate(rows):
        for c, i in enumerate(row):
            x, y, w, h, ax, ay = fr[i]
            im = strip.crop((x, y, x + w, y + h))
            sheet.alpha_composite(im, (c * CW + CW // 2 - ax, r * CH + CH - 4 - ay))
    sheet.save(os.path.join(OUT, name + '.png'), optimize=True)
    info[name] = {"dance": len(special), "height": fr[0][5]}
json.dump({"cell": [CW, CH], "px_per_m": 284 / 1.8, "feet": 4, "people": info}, open(os.path.join(OUT, 'people.json'), 'w'), indent=1)
print('done', sorted(info))
