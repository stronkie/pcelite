#!/usr/bin/env python3
"""make_data.py - turns the Amiga 500 Enhanced Edition data (the real stars,
goods, equipment, ships, the gate network, the bases, the 3D models and the
story texts, from the Amiga tools in tools/amiga) into data/universe.json
for the Godot PC port.   python3 tools/make_data.py"""
import os, sys, json, math
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, 'amiga'))
sys.argv = [sys.argv[0], '/tmp/pcelite_gen', 'enh']
os.makedirs('/tmp/pcelite_gen', exist_ok=True)
import stars
import make_galaxy as MG
import make_enh as ME
import make_models as MM
import make_text as MT
sys.path.insert(0, HERE)
from make_art import STYLE

P = stars.xyz(); NAMES = [p[0] for p in P]

def pretty(n):
    fix = {"BARNARDS STAR": "BARNARD'S STAR", "LUYTENS STAR": "LUYTEN'S STAR", "TEEGARDENS STAR": "TEEGARDEN'S STAR",
           "KAPTEYNS STAR": "KAPTEYN'S STAR", "VAN MAANENS STAR": "VAN MAANEN'S STAR"}
    return fix.get(n, n)

def col12(v): return [((v >> 8) & 15) / 15.0, ((v >> 4) & 15) / 15.0, (v & 15) / 15.0]

LAYOUT = [[(520000, 240000, 420000), (-230000, 60000, 170000), (140000, -30000, -120000)],
          [(-600000, -180000, 300000), (210000, -50000, 260000), (-150000, 40000, -140000)],
          [(300000, 450000, -380000), (-180000, 90000, -260000), (120000, 60000, 150000)],
          [(-420000, 300000, -480000), (260000, 30000, -200000), (-130000, -60000, 130000)]]

def main():
    out = {}
    systems = []
    for i, (n, x, y, z) in enumerate(P):
        st, econ, gov, tech, pop, planets, station, belt, desc = MG.SYSTEMS[n]
        lay = LAYOUT[i % 4]
        pl = []
        for k, (pn, pc, port) in enumerate(planets):
            pos = (0, 0, 0) if k == 0 else lay[1]
            r = 24000 if (k == 0 or port) else 44000
            pl.append({'name': pn, 'colour': col12(pc), 'port': port, 'pos': pos, 'radius': r, 'giant': port is None, 'style': STYLE.get(pn, 'rock')})
        systems.append({'id': i, 'name': pretty(n), 'key': n, 'x': x, 'y': y, 'z': z, 'star': st, 'econ': econ, 'gov': gov,
                        'tech': tech, 'pop': pop, 'planets': pl, 'station': station, 'belt': belt,
                        'desc': desc.replace('\n', ' '), 'sun_pos': lay[0], 'belt_pos': lay[2] if belt else None,
                        'sun_size': MG.STAR_SIZE[st] * 500, 'sun_colour': col12(MG.STAR_COL[st])})
    out['systems'] = systems
    out['goods'] = [{'name': g[0], 'base': g[1], 'grad': g[2], 'range': g[3]} for g in MG.GOODS[:-1]]
    out['equip'] = [{'name': e[0], 'price': e[1], 'tech': e[2]} for e in MG.EQUIP]
    out['ships'] = [{'name': s[0], 'price': s[1], 'cargo': s[2], 'speed': s[3], 'hull': s[4], 'shield': s[5], 'missiles': s[6],
                     'model': ['sparrow', 'falcon', 'condor', 'mule', 'valkyrie'][s[7]], 'tech': s[8], 'guns': s[9], 'turret': s[10]}
                    for s in MG.SHIPS]
    # gate network, exactly as on the Amiga
    gates, holes = ME.network()
    links = []
    for a, b in gates: links += [(a, b, 1), (b, a, 1)]
    for a, b in holes: links += [(a, b, 2), (b, a, 2)]
    lid = dict(((s, d), i) for i, (s, d, k) in enumerate(links))
    per = {s: [] for s in range(len(P))}
    for i, (s, d, k) in enumerate(links): per[s].append(i)
    gpos = {}
    for s in range(len(P)):
        for j, i in enumerate(sorted(per[s])):
            _, d, k = links[i]
            dx = P[d][1] - P[s][1]; dz = P[d][3] - P[s][3]
            ux, _, uz = ME.unit((dx, 0, dz))
            y = (j % 3 - 1) * 45000 + (P[d][2] - P[s][2]) * 3000
            dist = ME.GATE_DIST + (60000 if k == 2 else 0)
            best = None
            for da in (0, 8, -8, 16, -16, 24, -24, 32, -32, 45, -45, 60, -60):
                ca, sa = math.cos(math.radians(da)), math.sin(math.radians(da))
                vx, vz = ux * ca - uz * sa, ux * sa + uz * ca
                g = (vx * dist, y, vz * dist)
                if ME.lane_clear(s, ME.STATION, g): best = g; break
            if best is None: best = (ux * dist, y, uz * dist)
            gpos[i] = tuple(int(c) for c in best)
    out['links'] = [{'src': s, 'dst': d, 'kind': k, 'rev': lid[(d, s)], 'pos': gpos[i]} for i, (s, d, k) in enumerate(links)]
    OUTPOSTS = ['FREEPORT ONE', 'RIDGEWAY OUTPOST', 'MINERS HAVEN', 'PIONEER POST', 'NEWHOPE DEPOT', 'CINDER DOCK',
                'BRIGHTWATER', 'HALCYON POST', 'KESTREL YARD', 'LONGREACH', 'SILVERTON', 'DRIFTWOOD POINT']
    SHIPN = ['INDOMITABLE', 'RESOLUTE', 'VANGUARD', 'DAUNTLESS', 'SENTINEL', 'VALIANT', 'BULWARK', 'TRIUMPH']
    nb = [0, 0, 0]
    for s, sysd in enumerate(systems):
        bases = []
        tech, gov = sysd['tech'], sysd['gov']
        if tech >= 3:
            p1 = LAYOUT[s % 4][1]; u = ME.unit(p1)
            pos = (int(p1[0] - u[0] * 40000), int(p1[1] + 12000), int(p1[2] - u[2] * 40000))
            bases.append({'kind': 'outpost', 'name': OUTPOSTS[nb[0] % 12], 'pos': pos}); nb[0] += 1
        if gov >= 3 and tech >= 7:
            bases.append({'kind': 'battleship', 'name': 'NAVY BATTLESHIP ' + SHIPN[nb[1] % 8], 'pos': (-14000, 4000, -70000)}); nb[1] += 1
        if gov <= 1 or any((s in h) for h in holes) and gov <= 2:
            bases.append({'kind': 'pirbase', 'name': 'BLACK NOVA ROCK', 'pos': (-160000, -30000, 150000)}); nb[2] += 1
        sysd['bases'] = bases
        sysd['links'] = sorted(per[s])
    # 3D models (convex hulls of the Amiga points)
    models = {}
    for m in MM.M:
        nm = m.name[4:]
        decal_edges = [(a, b) for a, b, f1, f2 in m.edges if f1 == f2]
        models[nm] = {'pts': m.pts, 'faces': m.fverts, 'decals': decal_edges, 'radius': m.radius}
    out['models'] = models
    # story
    out['speakers'] = MT.NAMES + ['']
    sc = {}
    for name, (npc, pages) in MT.SCENES.items():
        sc[name] = {'npc': npc, 'pages': [[sp, txt] for sp, txt in pages]}
    # PC: texts that talked about the hyperdrive now talk about the gates
    sc['scene_intro']['pages'][-1][1] = "MISSION: FLY TO MARS (PRESS N FOR THE NAV TARGET, J FOR THE CRUISE ENGINE) AND LAND AT OLYMPUS PORT (L, SLOWLY)."
    sc['scene_crystals']['pages'][3][1] = "BARNARDS STAR. SIX LIGHT YEARS. THE GATES WILL TAKE ME THERE."
    sc['scene_lazarus']['pages'][-1][1] = "WARNING: BLACK NOVA FIGHTERS INBOUND! MISSION: TAKE THE LOG TO ADMIRALTY STATION AT SIRIUS. CHOOSE SIRIUS ON THE GALAXY MAP (G) AND PRESS H."
    sc['scene_report']['pages'][-2] = [3, "HERE ARE YOUR 4000 CR. BUY THE BEST LASER YOU CAN. TAU CETI IS A FEW GATE JUMPS FROM SOL."]
    sc['scene_report']['pages'][-1][1] = "MISSION: DESTROY THE KHARR MOTHERSHIP AT TAU CETI. CHOOSE TAU CETI ON THE GALAXY MAP (G) AND PRESS H."
    sc['scene_end']['pages'][-1][1] = "STRONKIE'S SPACE TRADER - PC EDITION. CREATED BY MARK STRONKS, STRONKIE SOFT."
    out['scenes'] = sc
    out['objectives'] = MT.OBJECTIVES
    os.makedirs(os.path.join(HERE, '..', 'data'), exist_ok=True)
    with open(os.path.join(HERE, '..', 'data', 'universe.json'), 'w') as f:
        json.dump(out, f, indent=1)
    print('universe.json: %d systems, %d links, %d models' % (len(systems), len(links), len(models)))

if __name__ == '__main__':
    main()
