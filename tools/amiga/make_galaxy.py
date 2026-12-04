#!/usr/bin/env python3
"""make_galaxy.py - the real stars near Sol as star systems, the market
goods, the equipment and ships for sale.  Writes build/gen/galaxy.i"""
import os, sys, math
sys.path.insert(0, os.path.dirname(__file__))
from stars import xyz

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), '..', 'build', 'gen')

# star type: 0 yellow, 1 orange, 2 red dwarf, 3 white, 4 blue-white
# planets: (name, rgb colour, landable port name or None)
# economy 0 rich industrial .. 7 poor agricultural; government 0 anarchy .. 7 corporate
SYSTEMS = {
 'SOL': (0, 0, 6, 15, 120, [('EARTH', 0x26c, 'LONDON SPACEPORT'), ('MARS', 0xc52, 'OLYMPUS PORT')], 'GATEWAY STATION', 'CERES BELT',
         'THE CRADLE OF HUMANITY. EARTH AND MARS\nARE THE HEART OF THE FEDERATION.'),
 'ALPHA CENTAURI': (0, 5, 6, 12, 40, [('NEW EDEN', 0x3a4, 'EDEN LANDING'), ('PROXIMA B', 0x964, 'PROXIMA OUTPOST')], 'CENTAURI HIGH', 'CENTAURI BELT',
         'THE FIRST COLONY. FAMOUS FOR ITS FRUIT\nAND THE ORCHARDS OF NEW EDEN.'),
 'BARNARDS STAR': (2, 2, 2, 8, 6, [('BARNARD B', 0x8ab, 'ICEHOLD')], 'BARNARD RELAY', 'BARNARD DRIFT',
         'A COLD RED DWARF. MINERS AND DRIFTERS\nWORK THE ICE. STRANGE SIGNALS REPORTED.'),
 'WOLF 359': (2, 3, 0, 6, 3, [('CINDER', 0x833, 'ASHFALL')], 'FREEPORT 359', 'THE SCRAPYARD',
         'NO LAW HERE. PIRATES OF THE BLACK NOVA\nGANG SELL STOLEN GOODS AT FREEPORT 359.'),
 'LALANDE 21185': (2, 4, 3, 7, 5, [('LALANDE B', 0x863, 'DUSTBOWL')], 'LALANDE OUTPOST', None,
         'A HARSH DICTATORSHIP OF FARMERS. THE\nGOVERNOR WATCHES EVERY SHIP.'),
 'SIRIUS': (4, 0, 6, 15, 30, [('SIRIUS PRIME', 0xaab, 'FLEET YARDS')], 'ADMIRALTY STATION', None,
         'HOME OF THE FEDERAL NAVY. THE BRIGHTEST\nSTAR IN EARTHS SKY. SHIPYARDS GALORE.'),
 'LUYTEN 726-8': (2, 2, 1, 6, 4, [('BLAZE', 0xa52, 'EMBER CITY')], 'FLARE STATION', None,
         'UV CETI FLARES WITHOUT WARNING. THE\nFEUDAL LORDS HERE LIVE UNDERGROUND.'),
 'ROSS 154': (2, 6, 4, 5, 3, [('ROSS 154 B', 0x6a6, 'COMMUNE ONE')], 'ROSS DEPOT', None,
         'A QUIET FARMING COMMUNE. GOOD FOOD,\nCHEAP AND PLENTIFUL.'),
 'ROSS 248': (2, 7, 5, 4, 1, [('VOYAGER', 0x579, 'VOYAGER POINT')], 'VOYAGER DOCK', None,
         'NAMED AFTER THE OLD PROBE THAT WILL\nPASS HERE ONE DAY. A SLEEPY BACKWATER.'),
 'EPSILON ERIDANI': (1, 1, 6, 13, 25, [('NEW TRITON', 0x6bc, 'TRITON CITY'), ('AEGIR', 0xb84, None)], 'ERIDANI STATION', 'ERIDANI BELT',
         'BUSY FACTORY WORLD UNDER THE GAS GIANT\nAEGIR. RICH DEBRIS BELTS FOR MINERS.'),
 'LACAILLE 9352': (2, 4, 5, 7, 6, [('LACAILLE B', 0x7a5, 'SOUTHERN CROSS')], 'LACAILLE HUB', None,
         'FARMS UNDER DOMES ON A WINDY WORLD.\nA MEMBER OF THE OUTER CONFEDERACY.'),
 'ROSS 128': (2, 5, 7, 9, 12, [('ROSS 128 B', 0x4a5, 'QUIET HARBOR')], 'ROSS 128 STATION', None,
         'A TEMPERATE WORLD OWNED BY THE ROSS\nCORPORATION. FINE WINES AND LIQUORS.'),
 'EZ AQUARII': (2, 6, 3, 5, 4, [('AQUARIUS DEEP', 0x37b, 'DEEPWATER')], 'TRIPLE STAR STATION', None,
         'THREE RED SUNS OVER A WATER WORLD.\nTHE ADMIRAL-DICTATOR RULES THE SEAS.'),
 'PROCYON': (3, 0, 7, 14, 45, [('PROCYON IV', 0x889, 'NEO TOKYO')], 'PROCYON STARGATE', None,
         'THE CORPORATE CAPITAL. COMPUTERS AND\nROBOTS ARE MADE AND SOLD HERE.'),
 '61 CYGNI': (1, 1, 6, 12, 20, [('CYGNUS PRIME', 0x59a, 'SWAN LANDING')], 'SWAN STATION', None,
         'TWIN ORANGE SUNS. A PROUD INDUSTRIAL\nWORLD OF ENGINEERS AND MACHINES.'),
 'STRUVE 2398': (2, 7, 2, 3, 1, [('STRUVE B', 0x796, 'MUDFLATS')], 'STRUVE POST', None,
         'A POOR AND CROWDED FARM WORLD. THE\nCLANS ARGUE ABOUT EVERYTHING.'),
 'GROOMBRIDGE 34': (2, 3, 4, 8, 7, [('GROOMBRIDGE B', 0x977, 'RED STAR CITY')], 'GROOMBRIDGE YARD', None,
         'A COMMUNIST WORKERS STATE. ALLOYS AND\nMACHINE PARTS FOR THE WHOLE SECTOR.'),
 'EPSILON INDI': (1, 2, 0, 7, 4, [('INDUS', 0xa86, 'BADLANDS')], 'INDI STATION', 'INDI DEBRIS',
         'LAWLESS AND DANGEROUS. TWO BROWN\nDWARFS HIDE PIRATE NESTS.'),
 'DX CANCRI': (2, 3, 3, 6, 3, [('CANCER WORKS', 0x887, 'FOUNDRY')], 'CANCRI STATION', None,
         'A MILITARY DICTATORSHIP BUILT AROUND\nTHE FOUNDRIES OF CANCER WORKS.'),
 'TAU CETI': (0, 4, 5, 10, 15, [('TAU CETI E', 0xc84, 'CETI LANDING'), ('TAU CETI F', 0x68b, 'FROSTPORT')], 'CETI WATCH', 'CETI DISK',
         'A SUN LIKE OUR OWN WITH A HUGE DUST\nDISK. THE FRONTIER OF THE CONFEDERACY.'),
 'GLIESE 1061': (2, 6, 1, 4, 2, [('GLIESE 1061 D', 0x6a8, 'BARONY')], 'GLIESE OUTPOST', None,
         'A FEUDAL BARONY OF HERDERS. VISITORS\nMUST BOW TO THE BARON.'),
 'LUYTENS STAR': (2, 5, 6, 9, 8, [('LUYTEN B', 0x5a6, 'LUYTEN POST')], 'LUYTEN ORBITAL', None,
         'A GREEN SUPER EARTH. ITS GIANT CROPS\nFEED HALF THE SECTOR.'),
 'TEEGARDENS STAR': (2, 5, 7, 10, 9, [('TEEGARDEN B', 0x4b6, 'GARDEN CITY')], 'TEEGARDEN STATION', None,
         'THE MOST EARTH LIKE WORLD KNOWN. THE\nGARDEN CORPORATION OWNS ALL OF IT.'),
 'KAPTEYNS STAR': (2, 7, 2, 4, 1, [('KAPTEYN B', 0x987, 'OLD TOWN')], 'HALO STATION', 'HALO DRIFT',
         'AN ANCIENT STAR FROM THE GALACTIC HALO.\nRUINS OF AN UNKNOWN RACE WERE FOUND.'),
 'LACAILLE 8760': (2, 2, 0, 6, 2, [('AX MIC B', 0x876, 'BLACKWATER')], 'AX MIC STATION', None,
         'A DEN OF SMUGGLERS. KEEP YOUR SHIELDS\nUP AND YOUR CARGO HIDDEN.'),
 'KRUGER 60': (2, 1, 5, 11, 10, [('KRUGER B', 0x8a9, 'KRUGER CITY')], 'KRUGER DOCKS', None,
         'A CONFEDERATE INDUSTRIAL HUB. GOOD\nPRICES FOR FOOD AND MEDICINE.'),
 'VAN MAANENS STAR': (3, 2, 3, 9, 3, [('CRUCIBLE', 0xc63, 'FURNACE')], 'MAANEN STATION', 'WHITE DWARF BELT',
         'A WHITE DWARF WITH A MOLTEN WORLD.\nPLATINUM HUNTERS MINE ITS BELT.'),
 'WOLF 1061': (2, 6, 6, 8, 6, [('WOLF 1061 C', 0x7a6, 'NEW BERGEN')], 'WOLF 1061 STATION', None,
         'A SUPER EARTH ON THE EDGE OF THE\nHABITABLE ZONE. TUNDRA AND RICE FARMS.'),
 'GLIESE 1': (2, 7, 1, 3, 1, [('GLIESE 1 B', 0x766, 'THE KEEP')], 'GLIESE 1 STATION', None,
         'A POOR FEUDAL WORLD. ITS KNIGHTS\nSTILL DUEL WITH OLD LASERS.'),
 'ALTAIR': (4, 0, 7, 15, 35, [('ALTAIR IV', 0x99c, 'KRELL CITY')], 'ALTAIR STATION', None,
         'A FAST SPINNING WHITE STAR. THE HIGH\nTECH CORPORATIONS OF ALTAIR IV.'),
 'GLIESE 581': (2, 5, 4, 8, 5, [('ZARMINA', 0x5a5, 'ZARMINA BASE')], 'GLIESE 581 STATION', None,
         'ZARMINAS WORLD. A COMMUNE OF FARMERS\nFAR FROM THE CENTRE OF THINGS.'),
 'VEGA': (4, 1, 6, 14, 22, [('VEGA PRIME', 0x7ad, 'VEGA STARPORT')], 'VEGA STATION', 'VEGA DISK',
         'A BRILLIANT BLUE STAR. TOURISTS COME\nTO SEE THE DUST DISK FROM THE STATION.'),
 'FOMALHAUT': (3, 3, 0, 10, 4, [('FOMALHAUT II', 0x8a8, 'RINGSIDE'), ('DAGON', 0xa96, None)], 'FOMALHAUT STATION', 'FOMALHAUT RING',
         'THE GREAT RING OF FOMALHAUT IS FULL\nOF ICE, ROCK AND PIRATES.'),
}

STAR_COL = [0xfe6, 0xfa4, 0xe63, 0xffe, 0xcdf]
STAR_SIZE = [100, 80, 55, 70, 130]   # sun radius in 1000 units / 2

GOODS = [  # name, base, gradient per economy step, random range, legal
 ('FOOD', 80, -6, 12), ('TEXTILES', 120, -4, 16), ('RADIOACTIVES', 300, -5, 30), ('LIQUOR', 380, -9, 30),
 ('LUXURIES', 700, 14, 60), ('MEDICINE', 450, 18, 50), ('COMPUTERS', 600, 30, 60), ('MACHINERY', 450, 16, 40),
 ('ALLOYS', 320, 8, 24), ('FIREARMS', 650, 20, 60), ('MINERALS', 100, 3, 10), ('PLATINUM', 1600, 10, 150),
 ('MISSION CARGO', 0, 0, 0),
]
# equipment: name, price (credits), minimum tech level
EQUIP = [
 ('FUEL (FILL THE TANK)', 0, 1),
 ('MISSILE', 30, 2),
 ('LARGE CARGO BAY  +15T', 400, 3),
 ('ECM SYSTEM', 600, 4),
 ('FUEL AND CARGO SCOOPS', 400, 4),
 ('PULSE LASER', 400, 3),
 ('BEAM LASER', 1000, 6),
 ('MINING LASER', 800, 5),
 ('MILITARY LASER', 6000, 10),
 ('SHIELD BOOSTER', 1500, 8),
 ('DOCKING COMPUTER', 1500, 9),
 ('HYPERDRIVE CLASS 2  10LY', 5000, 8),
 ('HYPERDRIVE CLASS 3  15LY', 15000, 11),
 ('HYPERDRIVE CLASS 4  21LY', 40000, 14),
 ('REPAIR THE HULL', 0, 1),
]
# hulls: name, price, cargo, max speed, hull, shield, missiles, model, min tech
SHIPS = [
 ('SPARROW MK II', 8000, 20, 32, 100, 64, 3, 0, 1),
 ('FALCON', 40000, 30, 44, 140, 96, 4, 1, 8),
 ('CONDOR', 90000, 60, 34, 240, 128, 6, 2, 11),
]

# ENHANCED (make_galaxy.py OUT enh): no hyperdrives (gates instead), consumables,
# five ship classes with gun slots and turrets
if len(sys.argv) > 2 and sys.argv[2] == 'enh':
    EQUIP = EQUIP[:11] + [
     ('SHIELD BATTERY  (B)', 100, 2),
     ('NANOBOTS  (R REPAIRS)', 150, 3),
     ('SPACE MINE  (K DROPS)', 250, 5),
     ('CRUISE DISRUPTOR  (V)', 400, 7),
     ('REPAIR THE HULL', 0, 1)]
    # name, price, cargo, speed, hull, shield, missiles, model, tech, guns, turret
    SHIPS = [
     ('SPARROW MK II  STARTER', 8000, 20, 32, 100, 64, 3, 0, 1, 1, 0),
     ('FALCON  LIGHT FIGHTER', 40000, 25, 46, 130, 96, 4, 1, 6, 2, 0),
     ('CONDOR  HEAVY FIGHTER', 90000, 35, 36, 240, 140, 6, 2, 9, 2, 1),
     ('MULE  FREIGHTER', 70000, 110, 26, 260, 90, 2, 3, 5, 1, 1),
     ('VALKYRIE  VERY HEAVY', 220000, 30, 40, 320, 180, 8, 4, 12, 3, 1)]

def s(txt):
    """string as dc.b; \n is 10"""
    out = []; cur = ''
    for ch in txt:
        if ch == '\n':
            if cur: out.append("'%s'" % cur); cur = ''
            out.append('10')
        elif ch == "'":
            if cur: out.append("'%s'" % cur); cur = ''
            out.append('39')
        else: cur += ch
    if cur: out.append("'%s'" % cur)
    out.append('0')
    return '\tdc.b\t' + ','.join(out)

def main():
    P = xyz()
    names = [p[0] for p in P]
    L = ['; generated by tools/make_galaxy.py', 'NUM_SYS\tequ\t%d' % len(P), 'NUM_GOODS\tequ\t%d' % (len(GOODS) - 1),
         'NUM_EQUIP\tequ\t%d' % len(EQUIP), 'NUM_SHIPS\tequ\t%d' % len(SHIPS)]
    for i, n in enumerate(names):
        L.append('SYS_%s\tequ\t%d' % (n.replace(' ', '_').replace('-', '_'), i))
    # map positions (the galaxy map: x and y, z drawn as a stick)
    xs = [p[1] for p in P]; ys = [p[2] for p in P]
    MAPX0, MAPY0, MS = 136, 96, 5.2
    L.append('; record: x,y,z (ly*10) mapx,mapy, name, planet names, ports, info bytes, colours, desc')
    L.append('SYS_X\tequ\t0\nSYS_Y\tequ\t2\nSYS_Z\tequ\t4\nSYS_MAPX\tequ\t6\nSYS_MAPY\tequ\t8\nSYS_NAME\tequ\t10'
             '\nSYS_PNAME0\tequ\t14\nSYS_PNAME1\tequ\t18\nSYS_PORT0\tequ\t22\nSYS_PORT1\tequ\t26\nSYS_PORT2\tequ\t30'
             '\nSYS_BELT\tequ\t34\nSYS_DESC\tequ\t38\nSYS_STAR\tequ\t42\nSYS_ECON\tequ\t43\nSYS_GOV\tequ\t44\nSYS_TECH\tequ\t45'
             '\nSYS_POP\tequ\t46\nSYS_NPLAN\tequ\t47\nSYS_PCOL0\tequ\t48\nSYS_PCOL1\tequ\t50\nSYS_STARCOL\tequ\t52\nSYS_STARSIZE\tequ\t54'
             '\nSYS_LAND1\tequ\t56\nSYS_SIZE\tequ\t58')
    strs = []
    def sref(t):
        if t is None: return '0'
        lab = 'gs_%d' % len(strs); strs.append((lab, t)); return lab
    L.append('systems:')
    for i, (n, x, y, z) in enumerate(P):
        st, econ, gov, tech, pop, planets, station, belt, desc = SYSTEMS[n]
        mx = int(round(MAPX0 + x * MS)); my = int(round(MAPY0 - y * MS))
        p0 = planets[0]; p1 = planets[1] if len(planets) > 1 else None
        L.append('\tdc.w\t%d,%d,%d,%d,%d' % (round(x * 10), round(y * 10), round(z * 10), mx, my))
        L.append('\tdc.l\t' + ','.join([sref(n), sref(p0[0]), sref(p1[0] if p1 else None), sref(station), sref(p0[2]),
                                          sref(p1[2] if p1 else None), sref(belt), sref(desc)]))
        L.append('\tdc.b\t%d,%d,%d,%d,%d,%d' % (st, econ, gov, tech, pop, len(planets)))
        L.append('\tdc.w\t$%03x,$%03x,$%03x,%d,%d' % (p0[1], p1[1] if p1 else 0, STAR_COL[st], STAR_SIZE[st], 1 if (p1 and p1[2]) else 0))
    L.append('goods_name:')
    for g in GOODS: L.append('\tdc.l\t%s' % sref(g[0]))
    L.append('goods_price:')
    for g in GOODS: L.append('\tdc.w\t%d,%d,%d' % g[1:4])
    L.append('equip_name:')
    for e in EQUIP: L.append('\tdc.l\t%s' % sref(e[0]))
    L.append('equip_price:')
    for e in EQUIP: L.append('\tdc.l\t%d\n\tdc.w\t%d' % (e[1] * 10, e[2]))
    L.append('ship_name:')
    for sh in SHIPS: L.append('\tdc.l\t%s' % sref(sh[0]))
    L.append('ship_stats:\t; price*10, cargo, speed, hull, shield, missiles, model, tech')
    for sh in SHIPS: L.append('\tdc.l\t%d\n\tdc.w\t' % (sh[1] * 10) + ','.join(str(v) for v in sh[2:]))
    L.insert(0, 'SHIP_STRIDE\tequ\t%d' % (4 + 2 * (len(SHIPS[0]) - 2)))
    for lab, t in strs:
        L.append(lab + ':'); L.append(s(t))
    L.append('\teven')
    E = [l for l in L if '\tequ\t' in l]
    D = [l for l in L if '\tequ\t' not in l]
    open(os.path.join(OUT, 'galaxy.i'), 'w').write('\n'.join(D) + '\n')
    open(os.path.join(OUT, 'galaxy_equ.i'), 'w').write('\n'.join(E) + '\n')
    # check the map fits
    for (n, x, y, z) in P:
        mx = MAPX0 + x * MS; my = MAPY0 - y * MS
        assert 4 <= mx <= 316 and 24 <= my <= 197, (n, mx, my)
    print('galaxy: %d systems' % len(P))

if __name__ == '__main__':
    main()
