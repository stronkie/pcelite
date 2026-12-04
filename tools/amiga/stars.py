"""Real stars within ~25 light years of Sol: name, RA (h, m, s), Dec (deg, min), distance (ly)."""
import math
STARS = [
 ('SOL',              (0, 0, 0),    (0, 0),     0.0),
 ('ALPHA CENTAURI',   (14, 39, 36), (-60, 50),  4.37),
 ('BARNARDS STAR',    (17, 57, 48), (4, 41),    5.96),
 ('WOLF 359',         (10, 56, 29), (7, 1),     7.86),
 ('LALANDE 21185',    (11, 3, 20),  (35, 58),   8.31),
 ('SIRIUS',           (6, 45, 9),   (-16, 43),  8.60),
 ('LUYTEN 726-8',     (1, 39, 1),   (-17, 57),  8.73),
 ('ROSS 154',         (18, 49, 49), (-23, 50),  9.70),
 ('ROSS 248',         (23, 41, 55), (44, 10),   10.30),
 ('EPSILON ERIDANI',  (3, 32, 56),  (-9, 27),   10.47),
 ('LACAILLE 9352',    (23, 5, 52),  (-35, 51),  10.70),
 ('ROSS 128',         (11, 47, 44), (0, 48),    11.01),
 ('EZ AQUARII',       (22, 38, 33), (-15, 18),  11.10),
 ('PROCYON',          (7, 39, 18),  (5, 13),    11.46),
 ('61 CYGNI',         (21, 6, 54),  (38, 45),   11.40),
 ('STRUVE 2398',      (18, 42, 47), (59, 38),   11.50),
 ('GROOMBRIDGE 34',   (0, 18, 23),  (44, 1),    11.60),
 ('EPSILON INDI',     (22, 3, 22),  (-56, 47),  11.87),
 ('DX CANCRI',        (8, 29, 49),  (26, 47),   11.80),
 ('TAU CETI',         (1, 44, 4),   (-15, 56),  11.91),
 ('GLIESE 1061',      (3, 36, 0),   (-44, 31),  11.98),
 ('LUYTENS STAR',     (7, 27, 24),  (5, 14),    12.20),
 ('TEEGARDENS STAR',  (2, 53, 0),   (16, 53),   12.50),
 ('KAPTEYNS STAR',    (5, 11, 41),  (-45, 1),   12.83),
 ('LACAILLE 8760',    (21, 17, 15), (-38, 52),  12.95),
 ('KRUGER 60',        (22, 27, 59), (57, 42),   13.15),
 ('VAN MAANENS STAR', (0, 49, 10),  (5, 23),    14.07),
 ('WOLF 1061',        (16, 30, 18), (-12, 40),  14.05),
 ('GLIESE 1',         (0, 5, 24),   (-37, 21),  14.22),
 ('ALTAIR',           (19, 50, 47), (8, 52),    16.73),
 ('GLIESE 581',       (15, 19, 26), (-7, 43),   20.40),
 ('VEGA',             (18, 36, 56), (38, 47),   25.04),
 ('FOMALHAUT',        (22, 57, 39), (-29, 37),  25.13),
]
def xyz():
    out = []
    for n, (h, m, s), (dd, dm), d in STARS:
        ra = (h + m / 60 + s / 3600) * 15 * math.pi / 180
        dec = (abs(dd) + dm / 60) * (-1 if dd < 0 or (dd == 0 and str(dd).startswith('-')) else 1) * math.pi / 180
        out.append((n, d * math.cos(dec) * math.cos(ra), d * math.cos(dec) * math.sin(ra), d * math.sin(dec)))
    return out
def dist(a, b): return math.dist(a[1:], b[1:])
if __name__ == '__main__':
    P = xyz()
    for i, a in enumerate(P):
        near = sorted((dist(a, b), b[0]) for j, b in enumerate(P) if j != i)[:5]
        print('%-17s %6.1f %6.1f %6.1f | %s' % (a[0], a[1], a[2], a[3], ', '.join('%s %.1f' % (n, d) for d, n in near)))
