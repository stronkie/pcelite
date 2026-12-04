#!/usr/bin/env python3
"""make_models.py - the wireframe ships of Stronkie's SpaceTrading Game.

Every model is a convex hull of a list of points (so hidden lines are removed
exactly with back face culling), plus optional 'decal' lines that lie on one
face (the docking slot of the station, engine vents, windows).
Writes build/gen/models.i and build/gen/models_preview.png.

Model format (all words unless noted):
  nverts, nedges, nfaces, radius, colour(plane mask)
  verts:  x, y, z                      (world units)
  faces:  nx, ny, nz (1.0 = $4000), d  (d = n.v of a vertex on the face)
  edges:  v1, v2, f1, f2               (bytes; decal edges have f1 = f2)
"""
import math, os, sys, random
import numpy as np

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), '..', 'build', 'gen')

# ------------------------------------------------------------ convex hull
def hull(points):
    P = [np.array(p, float) for p in points]
    n = len(P)
    tris = []
    eps = 1e-6
    for i in range(n):
        for j in range(i + 1, n):
            for k in range(j + 1, n):
                nrm = np.cross(P[j] - P[i], P[k] - P[i])
                L = np.linalg.norm(nrm)
                if L < eps: continue
                nrm /= L
                d = np.dot(nrm, P[i])
                s = [np.dot(nrm, P[m]) - d for m in range(n)]
                if all(v <= 1e-4 for v in s): tris.append((nrm, d))
                elif all(v >= -1e-4 for v in s): tris.append((-nrm, -d))
    faces = []
    for nrm, d in tris:
        if any(np.dot(nrm, f[0]) > 0.9999 and abs(f[1] - d) < 1e-3 for f in faces): continue
        faces.append((nrm, d))
    # vertices of each face, in order around the face
    fverts = []
    for nrm, d in faces:
        vs = [m for m in range(n) if abs(np.dot(nrm, P[m]) - d) < 1e-3]
        c = sum(P[m] for m in vs) / len(vs)
        u = P[vs[0]] - c; u /= np.linalg.norm(u); w = np.cross(nrm, u)
        vs.sort(key=lambda m: math.atan2(np.dot(P[m] - c, w), np.dot(P[m] - c, u)))
        fverts.append(vs)
    # edges: shared by two faces
    emap = {}
    for fi, vs in enumerate(fverts):
        for a, b in zip(vs, vs[1:] + vs[:1]):
            key = (min(a, b), max(a, b))
            emap.setdefault(key, []).append(fi)
    edges = []
    for (a, b), fs in emap.items():
        if len(fs) != 2: raise SystemExit('bad hull edge %s %s' % ((a, b), fs))
        edges.append((a, b, fs[0], fs[1]))
    used = sorted({m for vs in fverts for m in vs})
    return faces, fverts, edges, used

class Model:
    def __init__(self, name, pts, colour=1, decals=()):
        self.name = name
        self.pts = [tuple(int(round(c)) for c in p) for p in pts]
        faces, fverts, edges, used = hull(self.pts)
        if len(used) != len(self.pts):
            print('  %s: dropping points inside the hull: %s' % (name, sorted(set(range(len(self.pts))) - set(used))))
            remap = {o: i for i, o in enumerate(used)}
            self.pts = [self.pts[o] for o in used]
            fverts = [[remap[m] for m in vs] for vs in fverts]
            edges = [(remap[a], remap[b], f1, f2) for a, b, f1, f2 in edges]
        self.faces = faces; self.fverts = fverts; self.edges = list(edges)
        self.colour = colour
        # decals: list of point loops on a face, the face found by the normal
        for loop in decals:
            loop = [tuple(int(round(c)) for c in p) for p in loop]
            c = np.mean(np.array(loop, float), axis=0)
            fi = max(range(len(faces)), key=lambda f: np.dot(faces[f][0], c) - faces[f][1] * 0.999)
            # choose the face the loop lies on
            fi = min(range(len(faces)), key=lambda f: max(abs(np.dot(faces[f][0], np.array(p, float)) - faces[f][1]) for p in loop))
            idx = []
            for p in loop:
                self.pts.append(p); idx.append(len(self.pts) - 1)
            for a, b in zip(idx, idx[1:] + idx[:1]):
                self.edges.append((a, b, fi, fi))
        self.radius = int(max(math.sqrt(x * x + y * y + z * z) for x, y, z in self.pts))
        assert len(self.pts) <= 40 and len(self.faces) <= 32, (name, len(self.pts), len(self.faces))

    def asm(self):
        L = ['%s:' % self.name]
        L.append('\tdc.w\t%d,%d,%d,%d,%d' % (len(self.pts), len(self.edges), len(self.faces), self.radius, self.colour))
        for x, y, z in self.pts:
            L.append('\tdc.w\t%d,%d,%d' % (x, y, z))
        for nrm, d in self.faces:
            v = [int(round(c * 16384)) for c in nrm]
            v = [max(-16384, min(16383, c)) for c in v]
            L.append('\tdc.w\t%d,%d,%d,%d' % (v[0], v[1], v[2], int(math.floor(d))))
        for a, b, f1, f2 in self.edges:
            L.append('\tdc.b\t%d,%d,%d,%d' % (a, b, f1, f2))
        return L

def scale(pts, s): return [(x * s, y * s, z * s) for x, y, z in pts]
def mirror(pts):
    out = []
    for x, y, z in pts:
        out.append((x, y, z))
        if x != 0: out.append((-x, y, z))
    return out

M = []
# player hulls ------------------------------------------------------------
sparrow = mirror([(18, 2, 54), (0, 14, 6), (62, -2, -26), (22, 12, -30), (26, -9, -30), (0, -9, 22), (36, 2, -30)])
M.append(Model('mdl_sparrow', sparrow, 1, decals=[
    [(-14, 5, -30), (-4, 5, -30), (-4, -2, -30), (-14, -2, -30)],
    [(4, 5, -30), (14, 5, -30), (14, -2, -30), (4, -2, -30)]]))
falcon = mirror([(0, 0, 76), (14, 9, -30), (46, -3, -42), (12, -8, -40), (0, 14, -16), (8, 2, 30)])
M.append(Model('mdl_falcon', falcon, 1, decals=[[(-6, 4, -34), (6, 4, -34), (6, -3, -36), (-6, -3, -36)]]))
condor = mirror([(22, 14, 70), (22, -14, 70), (40, 22, 10), (40, -20, 10), (36, 22, -70), (36, -20, -70), (12, 30, -40), (0, 30, 30)])
M.append(Model('mdl_condor', condor, 1, decals=[
    [(-20, 10, -70), (-6, 10, -70), (-6, -8, -70), (-20, -8, -70)],
    [(6, 10, -70), (20, 10, -70), (20, -8, -70), (6, -8, -70)]]))
# others -------------------------------------------------------------------
talon = mirror([(0, 0, 44), (34, -2, -24), (8, 8, -20), (8, -6, -22), (0, 10, 0)])
M.append(Model('mdl_talon', talon, 1))
corsair = mirror([(10, 6, 50), (10, -6, 50), (40, 10, -10), (40, -10, -10), (24, 14, -46), (24, -14, -46), (0, 20, 0), (0, -18, 0)])
M.append(Model('mdl_corsair', corsair, 1))
lancer = mirror([(0, 0, 58), (26, 0, -30), (12, 12, -30), (12, -10, -30), (0, 8, 10)])
M.append(Model('mdl_lancer', lancer, 1, decals=[[(-8, 6, -30), (8, 6, -30), (8, -4, -30), (-8, -4, -30)]]))
hauler = mirror([(16, 16, 90), (16, -16, 90), (30, 30, -60), (30, -30, -60), (30, 30, 40), (30, -30, 40)])
M.append(Model('mdl_hauler', hauler, 1, decals=[[(-16, 16, -60), (16, 16, -60), (16, -16, -60), (-16, -16, -60)]]))
kharr = mirror([(0, 0, 60), (50, 0, 0), (0, 22, 0), (0, -22, 0), (18, 0, -40), (0, 0, -30)])
M.append(Model('mdl_kharr', kharr, 1))
moth = [(0, 0, 320), (0, 0, -260)]
for i in range(8):
    a = i * math.pi / 4
    moth.append((260 * math.cos(a), 140 * math.sin(a), 0))
for i in range(8):
    a = (i + 0.5) * math.pi / 4
    moth.append((150 * math.cos(a), 80 * math.sin(a), -160))
M.append(Model('mdl_mothership', moth, 1))
nightfall = scale(corsair, 2.2)
M.append(Model('mdl_nightfall', nightfall, 1))
co = 170
station = [(x, y, z) for x in (-co, co) for y in (-co, co) for z in (0,)] + \
          [(x, 0, z) for x in (-co, co) for z in (-co, co)] + [(0, y, z) for y in (-co, co) for z in (-co, co)]
M.append(Model('mdl_station', station, 1, decals=[
    [(-46, 14, co), (46, 14, co), (46, -14, co), (-46, -14, co)]]))
random.seed(7)
rock = []
for i in range(14):
    z = 1 - 2 * (i + 0.5) / 14; r = math.sqrt(1 - z * z); a = i * 2.39996
    s = random.uniform(0.85, 1.15) * 90
    rock.append((s * r * math.cos(a), s * r * math.sin(a), s * z))
M.append(Model('mdl_asteroid', rock, 1))
frag = [(14, 0, 0), (-10, 12, 4), (-8, -10, 10), (0, 2, -16), (4, 12, 12)]
M.append(Model('mdl_fragment', frag, 1))
can = []
for i in range(6):
    a = i * math.pi / 3
    can += [(10 * math.cos(a), 10 * math.sin(a), 14), (10 * math.cos(a), 10 * math.sin(a), -14)]
M.append(Model('mdl_canister', can, 1))
missile = mirror([(0, 0, 40), (4, 4, 20), (4, -4, 20), (4, 4, -30), (4, -4, -30), (12, 0, -34)])
M.append(Model('mdl_missile', missile, 1))

def preview():
    from PIL import Image, ImageDraw
    W = 160
    im = Image.new('RGB', (W * 6, W * 5), (0, 0, 0)); dr = ImageDraw.Draw(im)
    ang = (0.5, 0.6)
    for k, m in enumerate(M):
        ox, oy = (k % 6) * W + W // 2, (k // 6) * W + W // 2
        ca, sa, cb, sb = math.cos(ang[0]), math.sin(ang[0]), math.cos(ang[1]), math.sin(ang[1])
        def tr(p):
            x, y, z = p
            x, z = x * ca + z * sa, -x * sa + z * ca
            y, z = y * cb - z * sb, y * sb + z * cb
            return np.array((x, y, z))
        cam = np.array((0, 0, -4 * m.radius))
        s = 0.35 * W / m.radius
        vis = []
        for nrm, d in m.faces:
            nn = tr(nrm); pnt = tr(nrm * d)
            vis.append(np.dot(nn, pnt - cam) < 0)
        for a, b, f1, f2 in m.edges:
            if vis[f1] or vis[f2]:
                pa, pb = tr(m.pts[a]), tr(m.pts[b])
                dr.line([ox + pa[0] * s, oy - pa[1] * s, ox + pb[0] * s, oy - pb[1] * s], fill=(255, 255, 255))
        dr.text((ox - W // 2 + 4, oy - W // 2 + 4), m.name[4:], fill=(255, 200, 0))
    im.save(os.path.join(OUT, 'models_preview.png'))

# ENHANCED: gates, lane rings, bases, mines, loot, two more ships ----------
ENH = len(sys.argv) > 2 and sys.argv[2] == 'enh'
def octo(r, z, n=8, ph=math.pi / 8):
    return [(r * math.cos(ph + i * 2 * math.pi / n), r * math.sin(ph + i * 2 * math.pi / n), z) for i in range(n)]
if ENH:
    M.append(Model('mdl_gate', octo(760, 70) + octo(760, -70), 1, decals=[octo(520, 70), octo(520, -70)]))
    M.append(Model('mdl_ring', octo(300, 36) + octo(300, -36), 1, decals=[octo(210, 36), octo(210, -36)]))
    hole = octo(620, 0, 12, 0) + [(0, 0, 160), (0, 0, -160)]
    M.append(Model('mdl_hole', hole, 8))
    M.append(Model('mdl_outpost', mirror([(160, 120, 160), (160, -120, 160), (160, 120, -160), (160, -120, -160),
                                          (60, 220, 60), (60, 220, -60)]), 1,
                   decals=[[(-50, 40, 160), (50, 40, 160), (50, -40, 160), (-50, -40, 160)]]))
    M.append(Model('mdl_battleship', mirror([(0, 0, 1100), (120, 60, 500), (120, -60, 500), (150, 70, -700), (150, -70, -700),
                                             (0, 190, -300), (60, 150, -560)]), 1,
                   decals=[[(-60, 30, -700), (60, 30, -700), (60, -30, -700), (-60, -30, -700)]]))
    random.seed(11)
    pb = []
    for i in range(16):
        z = 1 - 2 * (i + 0.5) / 16; r = math.sqrt(1 - z * z); a = i * 2.39996
        sc = random.uniform(0.85, 1.15) * 520
        pb.append((sc * r * math.cos(a), sc * r * math.sin(a), sc * z))
    M.append(Model('mdl_pirbase', pb, 1))
    M.append(Model('mdl_mine', [(22, 0, 0), (-22, 0, 0), (0, 22, 0), (0, -22, 0), (0, 0, 22), (0, 0, -22)], 8))
    M.append(Model('mdl_crate', [(x, y, z) for x in (-18, 18) for y in (-12, 12) for z in (-18, 18)], 1))
    M.append(Model('mdl_mule', mirror([(40, 40, 120), (40, -40, 120), (60, 50, -110), (60, -50, -110), (24, 60, 60), (0, 0, 150)]), 1,
                   decals=[[(-40, 30, -110), (40, 30, -110), (40, -30, -110), (-40, -30, -110)]]))
    M.append(Model('mdl_valkyrie', mirror([(0, 0, 90), (20, 10, 40), (70, 0, -50), (30, 16, -50), (30, -12, -50), (0, -12, 20),
                                           (90, -4, -60)]), 1,
                   decals=[[(-24, 8, -50), (24, 8, -50), (24, -6, -50), (-24, -6, -50)]]))

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    L = ['; generated by tools/make_models.py']
    for m in M:
        L += m.asm()
        print('%-16s %2d verts %2d edges %2d faces r=%d' % (m.name, len(m.pts), len(m.edges), len(m.faces), m.radius))
    L.append('\teven')
    open(os.path.join(OUT, 'models.i'), 'w').write('\n'.join(L) + '\n')
    preview()
