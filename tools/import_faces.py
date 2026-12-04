#!/usr/bin/env python3
"""import_faces.py SOURCE_FOLDER - Mark's faces into art/portraits (cropped to
the 4:5 portrait shape, head and shoulders).  The list is tools/faces.json."""
import os, sys, json
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE)
src = sys.argv[1]
F = json.load(open(os.path.join(HERE, 'faces.json')))
for key, v in F.items():
    if key.startswith('_'): continue
    im = Image.open(os.path.join(src, v[0])).convert('RGB')
    w, h = im.size
    tw = w; th = int(w * 1.25)
    if th > h:
        th = h; tw = int(h / 1.25)
    x0 = (w - tw) // 2; y0 = int(min(h - th, h * 0.02))
    im = im.crop((x0, y0, x0 + tw, y0 + th)).resize((900, 1125), Image.LANCZOS)
    out = os.path.join(ROOT, 'art', 'portraits', key + '.jpg')
    im.save(out, quality=90)
    for old in (key + '.png', key + '.png.import'):
        p = os.path.join(ROOT, 'art', 'portraits', old)
        if os.path.exists(p): os.remove(p)
    print(key, '<-', v[0])
