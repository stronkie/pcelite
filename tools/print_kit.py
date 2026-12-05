#!/usr/bin/env python3
"""The print kit of Stronkie's Space Trader - PC Edition:
  the manual (A5 booklet PDF), the star chart (A3 PDF + PNG), the PC big box cover (A3) and a
  3D picture of it, the CD-ROM disc label (A4, 2 labels) and a picture of the disc, the CD sleeve
  (jewel case front booklet) and the CD case back inlay.
print_kit.py <shots dir> <out dir> [only these parts]
The shots dir holds 1920x1080 screenshots of the game (selftest --shots / --keyart / --interior)."""
import os, sys, json, numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE)
SHOTS, OUT = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
os.makedirs(OUT, exist_ok=True)
VERSION = 'V1.3'
NAME = 'StronkiesSpaceTrader_PC'
U = json.load(open(os.path.join(ROOT, 'data', 'universe.json')))
ART = os.path.join(ROOT, 'art')
FONTS = os.path.join(ROOT, 'fonts')
GOV = ["ANARCHY", "FEUDAL", "MULTI-GOVERNMENT", "DICTATORSHIP", "COMMUNIST", "CONFEDERACY", "DEMOCRACY", "CORPORATE STATE"]
ECON = ["RICH INDUSTRIAL", "AVERAGE INDUSTRIAL", "POOR INDUSTRIAL", "MAINLY INDUSTRIAL", "MAINLY AGRICULTURAL", "RICH AGRICULTURAL", "AVERAGE AGRICULTURAL", "POOR AGRICULTURAL"]
STARN = ["YELLOW STAR", "ORANGE STAR", "RED DWARF", "WHITE STAR", "BLUE-WHITE STAR"]
STARC = ['#ffe46a', '#ffa64a', '#ff5a3c', '#f4f6ff', '#9cc8ff']
DEMO = ['SOL', 'ALPHA CENTAURI', 'BARNARDS STAR']


def f(p):
    return 'file://' + p


def shot(n):
    return f(os.path.join(SHOTS, n + '.jpg'))


def art(p):
    return f(os.path.join(ART, p))


KEY = shot('key_art')
CSS = f'''
@font-face {{ font-family: Fira; src: url({f(FONTS + "/FiraSans-Bold.ttf")}); font-weight: 700; }}
@font-face {{ font-family: Fira; src: url({f(FONTS + "/FiraSans-SemiBold.ttf")}); font-weight: 600; }}
@font-face {{ font-family: Fira; src: url({f(FONTS + "/FiraSans-Regular.ttf")}); font-weight: 400; }}
@font-face {{ font-family: Mono; src: url({f(FONTS + "/AnonymousPro-Bold.ttf")}); }}
* {{ box-sizing: border-box; margin: 0; padding: 0; }}
body {{ font-family: Fira, sans-serif; color: #121826; }}
.title {{ font-weight: 700; letter-spacing: .01em; }}
.glow {{ color: #fff; text-shadow: 0 0 2mm rgba(80,170,255,.7), 0 .4mm 1mm rgba(0,0,0,.9); }}
.orange {{ color: #ffa640; }}
'''


def run_pdf(html, path, w, h):
    from playwright.sync_api import sync_playwright
    hp = path + '.html'
    open(hp, 'w').write(html)
    with sync_playwright() as p:
        b = p.chromium.launch(args=['--allow-file-access-from-files'])
        pg = b.new_page()
        pg.goto(f(hp), wait_until='networkidle')
        pg.pdf(path=path, width=w, height=h, print_background=True, margin={'top': '0', 'bottom': '0', 'left': '0', 'right': '0'})
        b.close()
    os.remove(hp)
    return path


def run_png(html, path, w, h, transparent=False):
    from playwright.sync_api import sync_playwright
    hp = path + '.html'
    open(hp, 'w').write(html)
    with sync_playwright() as p:
        b = p.chromium.launch(args=['--allow-file-access-from-files'])
        pg = b.new_page(viewport={'width': w, 'height': h})
        pg.goto(f(hp), wait_until='networkidle')
        pg.screenshot(path=path, omit_background=transparent)
        b.close()
    os.remove(hp)
    return path


def doc(body, w, h, extra=''):
    return f'<!DOCTYPE html><html><head><meta charset="utf-8"><style>{CSS} @page{{size:{w} {h};margin:0}} {extra}</style></head><body>{body}</body></html>'


# ================================================================== the manual (A5)
MAN = '''
.page { width: 148mm; height: 210mm; position: relative; overflow: hidden; page-break-after: always;
        background: #f4f6fa; padding: 13mm 12mm 14mm 12mm; font-size: 8.3pt; line-height: 1.4; }
.night { background: #070b16; color: #e6ecff; }
.head { position: absolute; top: 5mm; left: 12mm; right: 12mm; font-size: 6.2pt; letter-spacing: .08em;
        text-transform: uppercase; color: #6a7894; display: flex; justify-content: space-between;
        border-bottom: .3mm solid #cfd7e6; padding-bottom: 1mm; }
.foot { position: absolute; bottom: 6mm; left: 0; right: 0; text-align: center; font-size: 7pt; color: #6a7894; }
h1 { font-size: 16pt; color: #0f2c5c; margin-bottom: 3mm; font-weight: 700; }
h2 { font-size: 10pt; color: #c46a10; margin: 3mm 0 1.4mm; font-weight: 700; }
p { margin-bottom: 2mm; }
ul { margin: 0 0 2mm 4.5mm; } li { margin-bottom: .7mm; }
.shot { width: 100%; border: .5mm solid #0f2c5c; border-radius: .8mm; display: block; margin: 1.5mm 0 1mm; }
.cap { font-size: 6.8pt; color: #56637e; font-style: italic; margin-bottom: 1.6mm; }
.two { display: grid; grid-template-columns: 1fr 1fr; gap: 2.5mm; }
table { width: 100%; border-collapse: collapse; font-size: 7.6pt; margin: 1mm 0 2mm; }
td, th { border-bottom: .25mm solid #d5dcea; padding: .8mm 1.2mm; text-align: left; vertical-align: top; }
th { background: #0f2c5c; color: #fff; font-weight: 600; }
td.k { font-family: Mono; color: #0f2c5c; white-space: nowrap; }
.box { background: #e5edfb; border-left: 1.2mm solid #2f7de0; padding: 2mm 3mm; margin: 2mm 0; border-radius: .8mm; }
.tag { font-size: 6.6pt; font-weight: 700; letter-spacing: .14em; color: #fff; background: #c46a10;
       display: inline-block; padding: .7mm 2.4mm; border-radius: .8mm; margin-bottom: 1.4mm; }
.cast { display: grid; grid-template-columns: repeat(4, 1fr); gap: 2mm; }
.cast div { text-align: center; font-size: 6.8pt; } .cast img { width: 100%; aspect-ratio: 4/5; object-fit: cover; border-radius: .8mm; display: block; margin-bottom: .6mm; }
.cast b { color: #0f2c5c; display: block; font-size: 7.4pt; }
'''


def mpage(body, num=None, night=False, head=True, section='Pilot manual'):
    h = f'<div class="head"><span>Stronkie\'s Space Trader - PC Edition</span><span>{section}</span></div>' if head else ''
    ft = f'<div class="foot">- {num} -</div>' if num else ''
    return f'<div class="page{" night" if night else ""}">{h}{body}{ft}</div>'


KEYS = [('Mouse', 'Steer: the ship turns toward the pointer'), ('Left / right button', 'Laser / afterburner'),
        ('Cursor keys / joystick', 'Roll and pitch (I inverts the pitch)'), ('Q / E', 'Roll left / roll right'),
        ('W / S', 'Faster / slower'), ('Space', 'Laser'), ('J or TAB', 'Cruise engine'), ('Z', 'Engine kill (drift)'),
        ('N, mouse wheel', 'Next nav target (station, planets, gates, lanes, bases)'), ('Middle button', 'The nearest enemy becomes your target'),
        ('D', 'Autopilot / dock at a base / docking computer'), ('H', 'Course to the target star (over the gates)'),
        ('Y', 'System map (click a place: target it or fly there)'), ('G / C', 'Galaxy map / star chart'),
        ('T / M / U', 'Missile: lock target / fire / unarm'), ('4 / V', 'ECM / cruise disruptor'),
        ('B / R', 'Shield battery / nanobots'), ('K / X', 'Drop a mine / tractor beam'), ('F', 'Hail the nav target'),
        ('L', 'Land on the nearest planet (slowly!)'), ('1 / 2 / 3', 'Wingmen: attack my target / form up / free fight'),
        ('F3 / F4', 'Chase camera / cockpit frame'), ('P / O / Esc', 'Pause / options / quit to the title'),
        ('F11, Alt+Enter', 'Full screen / window'), ('F12', 'Developer mode (full game only)')]
FEATURES = ['33 real stars near Sol, joined by jump gates; trade lanes and secret jump holes',
            'Fly with the mouse or a game controller: dogfights, missiles, mines, ECM, wingmen',
            'Trade 12 goods with a market that remembers, mine asteroids, run contracts and escorts',
            'Walk around live 3D stations: hangar, market, shipyard, a real bar with its regulars',
            'The story of the Lazarus Signal in seven chapters with cut scenes',
            'The classical music of Frontier: Elite II, newly arranged in FM quality']
BLURB = ('The year is 3226. You have a small ship, a thousand credits and a whole neighbourhood of real stars '
         'to explore. Trade, mine, hunt pirates or become one, and follow a strange signal from a ship that '
         'vanished forty years ago. Stronkie\'s Space Trader, the Amiga 500 space game, rebuilt for the PC.')


def manual():
    pg = []
    pg.append(mpage(f'''<div style="position:absolute;inset:0;background:url({KEY}) center/cover"></div>
      <div style="position:absolute;inset:0;background:linear-gradient(#070b16f0 0%,#070b1600 40%,#070b1600 70%,#070b16f0 100%)"></div>
      <div style="position:relative;text-align:center;margin-top:2mm">
        <img src="{art('ui/logo.png')}" style="width:118mm"></div>
      <div style="position:absolute;bottom:14mm;left:0;right:0;text-align:center">
        <div class="title glow" style="font-size:15pt">PILOT MANUAL</div>
        <div style="font-size:7.5pt;color:#c9d6f4;margin-top:1.5mm">For Windows &middot; {VERSION} &middot; Created By Mark Stronks, Stronkie Soft</div></div>''',
        night=True, head=False))
    pg.append(mpage(f'''<h1>Welcome, Commander</h1>
      <p>{BLURB}</p>
      <h2>Starting the game</h2>
      <ul><li>Unzip the download to a folder of its own and start <b>StronkiesSpaceTrader_PC.exe</b>
        (the demo: <b>StronkiesSpaceTrader_PC_Demo.exe</b>).</li>
        <li>Windows may warn about an unknown publisher: click <i>More info</i>, then <i>Run anyway</i>.</li>
        <li>The game starts in full screen. F11 or Alt+Enter switches to a window.</li></ul>
      <h2>The title screen</h2>
      <table><tr><td class="k">1</td><td>New game: you start at Gateway Station, Sol</td></tr>
        <tr><td class="k">2</td><td>Load game: three save slots and the autosave of your last docking</td></tr>
        <tr><td class="k">3 / 4</td><td>Controls / options (steering, mouse, text size, difficulty, graphics, music)</td></tr>
        <tr><td class="k">5</td><td>The Hall of Fame</td></tr></table>
      <div class="box"><b>The free demo</b> has three star systems (Sol, Alpha Centauri and Barnard's Star) and the
        first two chapters of the story. Everything else is the same as the full game.</div>
      <img class="shot" src="{shot('01_title')}"><div class="cap">The title screen, with Gateway Station flying by.</div>''', 2))
    pg.append(mpage(f'''<h1>In the station</h1>
      <p>Every port is a real station with a fixed map: three junctions on one spine of modules, each room in its own
        place. Each menu option walks you to its room over the map (Space skips the walk), and the station map at the
        bottom shows where you are. Press <b>W</b> to walk around yourself: W A S D and the mouse, E uses the room you
        are in, Tab or Esc takes you back to the menu.</p>
      <img class="shot" src="{shot('i_market_ui')}"><div class="cap">The market: buy low, sell high. Under the mouse, the picture of the goods.</div>
      <table><tr><th>Key</th><th>Room</th><th>What you do there</th></tr>
        <tr><td class="k">1</td><td>Hangar</td><td>Launch. Your ship takes off through the bay doors.</td></tr>
        <tr><td class="k">2</td><td>Market</td><td>Trade 12 goods. The trade computer remembers every price you saw.</td></tr>
        <tr><td class="k">3</td><td>Equipment</td><td>Fuel, missiles, lasers, shields, scoops, mines, repairs.</td></tr>
        <tr><td class="k">4</td><td>Shipyard</td><td>Five ships, from the starter to the Valkyrie.</td></tr>
        <tr><td class="k">5 / 6</td><td>Maps</td><td>System map, galaxy map and star chart.</td></tr>
        <tr><td class="k">7</td><td>Bulletin board</td><td>Contracts: cargo, passengers, bounties, escorts.</td></tr>
        <tr><td class="k">8</td><td>The bar</td><td>Rumours, trade tips and wingmen for hire (up to 3).</td></tr>
        <tr><td class="k">9 / 0</td><td>Commander / system data</td><td>Your record, rank and the star system.</td></tr>
        <tr><td class="k">W</td><td colspan="2">Walk around the station yourself</td></tr>
        <tr><td class="k">S / O / Q</td><td colspan="2">Save the game / options / quit to the title</td></tr></table>''', 3, section='Stations'))
    pg.append(mpage(f'''<h1>Flying</h1>
      <p>Steer with the mouse: the ship turns toward the pointer. Roll with Q and E or the cursor keys, speed up with W and
        slow down with S. The cruise engine (J) gets you across a star system fast, but not near other ships.</p>
      <img class="shot" src="{shot('07_flight_chase')}"><div class="cap">The chase camera (F3). The scanner shows enemies in red, stations in green.</div>
      <h2>Docking</h2>
      <p>Fly slowly into the lit docking bay of a station, or buy a docking computer and press D. At outposts, Navy
        battleships and pirate rocks press D near them to ask to dock. To land on a planet press L near it and come in slowly.</p>
      <h2>Getting around</h2>
      <ul><li><b>Jump gates</b> take you to the next star: fly through the ring.</li>
        <li><b>Trade lanes</b> race you across a system: fly into a lane ring near the station.</li>
        <li><b>Jump holes</b> are secret short cuts. You hear about them in bars, or find them yourself.</li>
        <li>Press <b>H</b> to plot a course to your target star, then D for the autopilot.</li></ul>''', 4, section='Flight'))
    rows = ''.join(f'<tr><td class="k">{k}</td><td>{v}</td></tr>' for k, v in KEYS)
    pg.append(mpage(f'''<h1>Controls</h1><table><tr><th style="width:32mm">Key</th><th>In flight</th></tr>{rows}</table>
      <p style="font-size:7.4pt">A game controller works too: left stick roll and pitch, right stick turn, A fires.
        Launching, docking, landing and gate jumps play a short camera move: Space skips it.</p>''', 5, section='Controls'))
    pg.append(mpage(f'''<h1>Trading and fighting</h1>
      <h2>Trade</h2>
      <p>Every star has its own economy. Industrial worlds sell machinery and computers cheaply and pay well for
        food; agricultural worlds the other way round. Prices change as you buy and sell, and the news can make a
        good scarce overnight. The trade computer on the market page lists the best deals you know about.</p>
      <h2>Mining</h2>
      <p>Fit a mining laser, shoot asteroids in a belt and pick up the pieces with fuel scoops or the tractor beam (X).</p>
      <h2>Fighting</h2>
      <p>Shields come back by themselves, the hull does not: repair it in a station or with nanobots (R). Lock a missile
        with T and fire it with M; the ECM (4) destroys missiles fired at you. Pirates are worth a bounty, but attack
        a trader or the police and your record turns from clean to offender to fugitive.</p>
      <img class="shot" src="{shot('09_pirate')}"><div class="cap">A pirate attack near the station.</div>
      <h2>Factions</h2>
      <p>The Federation Navy, the traders and the Black Nova pirates each remember what you did to them. Navy
        battleships only let you dock with a clean record, pirate rocks only when you are not their enemy.</p>''', 6, section='Trading'))
    cast = [('portraits/jack.jpg', 'Jack', 'your old friend'), ('portraits/pete.jpg', 'Old Pete', 'trader at Gateway'),
            ('portraits/hale.jpg', 'Admiral Hale', 'Federation Navy'), ('portraits/vex.jpg', 'Vex Morrow', 'Black Nova pirates')]
    cells = ''.join(f'<div><img src="{art(p)}"><b>{n}</b>{d}</div>' for p, n, d in cast)
    pg.append(mpage(f'''<h1>The Lazarus Signal</h1>
      <p>Forty years ago the colony ship <i>Lazarus</i> vanished between the stars with three thousand people on board.
        Now, out of nowhere, its distress signal is back. Doctor Varga on Mars wants to know why, the Navy wants it kept
        quiet, and the Black Nova pirates want whatever the <i>Lazarus</i> was carrying.</p>
      <p>The story runs through seven chapters with cut scenes. The objective on the station's home page always says
        where to go next. Between the chapters you are free to trade and fight as you like.</p>
      <div class="cast">{cells}</div>
      <img class="shot" src="{shot('13_cutscene')}"><div class="cap">A cut scene of the story.</div>''', 7, section='The story'))
    pg.append(mpage(f'''<h1>Credits</h1>
      <p><b>Created By Mark Stronks, Stronkie Soft</b><br>Game design, story, pictures and the Amiga 500 original.</p>
      <p><b>The PC Edition</b> is built with the Godot engine. The people in the stations are the characters of the
        World of Stronkie PC Edition.</p>
      <p><b>Music:</b> Johann Strauss II (The Blue Danube), Richard Wagner (Ride of the Valkyries), Edvard Grieg (In the
        Hall of the Mountain King), Modest Mussorgsky (Pictures at an Exhibition: Promenade, The Great Gate of Kiev),
        newly arranged as FM synthesizer music.</p>
      <p><b>Fonts:</b> Fira Sans and Anonymous Pro (SIL Open Font License).</p>
      <div class="box">Found a bug or have an idea? Leave a comment on the itch.io page or come to the Stronkie Soft
        Discord server. Every game has its own channel.</div>
      <p style="margin-top:8mm;text-align:center"><img src="{art('ui/logo.png')}" style="width:70mm"><br>
        <span style="font-size:7pt;color:#56637e">stronkie.itch.io &middot; {VERSION}</span></p>''', 8, section='Credits'))
    html = doc(''.join(pg), '148mm', '210mm', MAN)
    return run_pdf(html, os.path.join(OUT, f'{NAME}_Manual.pdf'), '148mm', '210mm')


# ================================================================== the star chart (A3 landscape)
def star_chart_html(w=420, h=297):
    S = U['systems']
    pad = 24
    xs = [s['x'] for s in S]; zs = [s['z'] for s in S]
    minx, maxx, minz, maxz = min(xs), max(xs), min(zs), max(zs)
    mw, mh = w - 175 - pad, h - 2 * pad - 14
    k = min(mw / (maxx - minx), mh / (maxz - minz))
    def P(s):
        return (pad + (s['x'] - minx) * k, pad + 14 + (maxz - s['z']) * k)
    lines = []
    done = set()
    for l in U['links']:
        if int(l['kind']) != 1: continue
        a, b = int(l['src']), int(l['dst'])
        if (b, a) in done: continue
        done.add((a, b))
        (x1, y1), (x2, y2) = P(S[a]), P(S[b])
        demo = S[a]['key'] in DEMO and S[b]['key'] in DEMO
        lines.append(f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="{"#ffb050" if demo else "#3d6fb8"}" stroke-width="{0.7 if demo else 0.45}" stroke-opacity=".85"/>')
    stars = []
    boxes = []
    def hit(b):
        return any(not (b[2] < o[0] or b[0] > o[2] or b[3] < o[1] or b[1] > o[3]) for o in boxes)
    for s in S:
        x, y = P(s)
        r = 1.6 + int(s['star'] in (3, 4)) * 0.6 + (0.8 if s['key'] == 'SOL' else 0)
        boxes.append((x - r, y - r, x + r, y + r))
    order = sorted(S, key=lambda s: (s['key'] not in DEMO, s['name']))
    for s in order:
        x, y = P(s)
        c = STARC[int(s['star'])]
        r = 1.6 + int(s['star'] in (3, 4)) * 0.6 + (0.8 if s['key'] == 'SOL' else 0)
        sub = f"{GOV[int(s['gov'])]} &#183; T{int(s['tech'])} &#183; {len(s['planets'])} PL &#183; {s['z']:+.1f} LY"
        tw = max(len(s['name']) * 2.05, len(GOV[int(s['gov'])]) * 1.3 + 26)
        place = None
        for dx, dy, anchor in [(r + 2, 0, 'start'), (-r - 2, 0, 'end'), (0, -r - 5.2, 'mid'), (0, r + 4.6, 'mid'),
                               (r + 2, -5.5, 'start'), (r + 2, 5.5, 'start'), (-r - 2, -5.5, 'end'), (-r - 2, 5.5, 'end')]:
            if anchor == 'start': lx = x + dx
            elif anchor == 'end': lx = x + dx - tw
            else: lx = x - tw / 2
            ly = y + dy
            bx = (lx, ly - 4.0, lx + tw, ly + 3.6)
            if not hit(bx) and bx[2] < w - 132 and bx[0] > 4:
                place = (lx, ly, bx); break
        if place is None:
            lx, ly = x + r + 2, y; place = (lx, ly, (lx, ly - 4, lx + tw, ly + 3.6))
        boxes.append(place[2])
        lx, ly = place[0], place[1]
        demo_ring = '<circle cx="%s" cy="%s" r="%s" fill="none" stroke="#ffb050" stroke-width=".5"/>' % (x, y, r + 2.2) if s['key'] in DEMO else ''
        stars.append(f'''<circle cx="{x}" cy="{y}" r="{r*2.6}" fill="{c}" opacity=".15"/><circle cx="{x}" cy="{y}" r="{r}" fill="{c}"/>{demo_ring}
          <text x="{lx}" y="{ly - 0.6}" font-size="3.4" font-weight="700" fill="#eef3ff">{s['name']}</text>
          <text x="{lx}" y="{ly + 3.0}" font-size="2.3" fill="#9fb3d8">{sub}</text>''')
    rows = ''.join(f'<tr><td><span style="color:{STARC[int(s["star"])]}">&#9679;</span> {s["name"]}</td><td>{ECON[int(s["econ"])].title()}</td><td>{s["tech"]}</td></tr>'
                   for s in sorted(S, key=lambda s: s['name']))
    leg = ''.join(f'<div><span style="color:{c}">&#9679;</span> {n.title()}</div>' for c, n in zip(STARC, STARN))
    return f'''<div style="position:relative;width:{w}mm;height:{h}mm;background:radial-gradient(circle at 35% 45%,#14234a,#05080f 75%);color:#eef3ff;overflow:hidden">
      <div style="position:absolute;top:8mm;left:{pad}mm;font-weight:700;font-size:20pt;letter-spacing:.04em">STAR CHART <span class="orange" style="font-size:11pt">&nbsp;THE STARS NEAR SOL</span></div>
      <div style="position:absolute;top:10.5mm;right:132mm;font-size:7pt;color:#9fb3d8;text-align:right">Stronkie's Space Trader - PC Edition &middot; {VERSION}<br>seen from above, 1 grid square = 5 light years</div>
      <svg style="position:absolute;left:0;top:0" width="{w}mm" height="{h}mm" viewBox="0 0 {w} {h}">
        <g stroke="#1f3560" stroke-width=".2">{''.join(f'<line x1="{pad + (g - minx) * k}" y1="{pad+14}" x2="{pad + (g - minx) * k}" y2="{pad + 14 + mh}"/>' for g in range(-20, 25, 5) if minx <= g <= maxx)}
          {''.join(f'<line x1="{pad}" y1="{pad + 14 + (maxz - g) * k}" x2="{pad + mw}" y2="{pad + 14 + (maxz - g) * k}"/>' for g in range(-15, 20, 5) if minz <= g <= maxz)}</g>
        {''.join(lines)}{''.join(stars)}</svg>
      <div style="position:absolute;top:14mm;right:8mm;width:116mm;bottom:8mm;background:#0a1226cc;border:.3mm solid #2a4a86;border-radius:1.5mm;padding:4mm;font-size:6.4pt">
        <div class="orange" style="font-weight:700;font-size:9pt;margin-bottom:1.5mm">KEY</div>
        <div style="display:grid;grid-template-columns:1fr 1fr;gap:.6mm;margin-bottom:2mm">{leg}
          <div><span style="color:#3d6fb8">&#9472;&#9472;</span> Jump gate</div><div><span style="color:#ffb050">&#9711;</span> In the free demo</div></div>
        <div style="color:#9fb3d8;margin-bottom:2.5mm">T = tech level (1-15), PL = planets, LY = light years above or below Sol.
          Jump holes are not on this chart: find them yourself.</div>
        <table style="width:100%;border-collapse:collapse;font-size:6.1pt"><tr style="color:#ffb050"><td>STAR</td><td>ECONOMY</td><td>TECH</td></tr>
          {rows}</table></div></div>'''


def star_chart():
    html = doc(star_chart_html(), '420mm', '297mm')
    p1 = run_pdf(html, os.path.join(OUT, f'{NAME}_Star_Chart_A3.pdf'), '420mm', '297mm')
    page = doc(f'<div style="zoom:{3600 / 420 / 3.7795:.4f}">{star_chart_html()}</div>', '420mm', '297mm', 'body{margin:0}')
    p2 = run_png(page, os.path.join(OUT, f'{NAME}_Star_Chart.png'), 3600, int(3600 * 297 / 420))
    return p1 + ' ' + p2


# ================================================================== the box
def front(w, h):
    s = w / 180
    return f'''<div style="position:relative;width:{w}mm;height:{h}mm;overflow:hidden;background:#05080f">
      <div style="position:absolute;inset:0;background:url({KEY}) 50% 50%/cover"></div>
      <div style="position:absolute;inset:0;background:linear-gradient(#05080ff0 0%,#05080f00 36%,#05080f00 70%,#05080ff5 100%)"></div>
      <img src="{art('ui/logo.png')}" style="position:absolute;top:{6*s}mm;left:{8*s}mm;width:{w - 16*s}mm">
      <div style="position:absolute;bottom:{7*s}mm;left:{8*s}mm;right:{8*s}mm;display:flex;align-items:flex-end;justify-content:space-between">
        <div class="title glow" style="font-size:{9*s}pt;line-height:1.3">TRADE &middot; FIGHT &middot; EXPLORE<br><span class="orange" style="font-size:{7*s}pt">33 REAL STARS NEAR SOL</span></div>
        <div style="text-align:right;color:#eef3ff;font-size:{6.5*s}pt;line-height:1.35">Created By Mark Stronks<br>Stronkie Soft
          <div style="display:inline-block;margin-top:{1.2*s}mm;border:{.3*s}mm solid #eef3ff;padding:{.3*s}mm {2*s}mm;border-radius:{.6*s}mm;font-size:{6*s}pt">WINDOWS</div></div></div>
    </div>'''


def back(w, h):
    s = w / 180
    shots = ['07_flight_chase', 'i_bar', '09_pirate', 'i_market_ui', '09b_systemmap', '13_cutscene']
    cells = ''.join(f'<img src="{shot(n)}" style="width:100%;aspect-ratio:16/9;object-fit:cover;border:{.4*s}mm solid #3d6fb8;border-radius:{.6*s}mm">' for n in shots)
    feats = ''.join(f'<li>{x}</li>' for x in FEATURES)
    return f'''<div style="position:relative;width:{w}mm;height:{h}mm;overflow:hidden;color:#eef3ff;
        background:radial-gradient(circle at 70% 20%,#18315f,#05080f 70%);padding:{8*s}mm {8*s}mm">
      <div class="title glow" style="font-size:{17*s}pt;text-align:center;margin-bottom:{3*s}mm">Your ship. Your stars. Your story.</div>
      <p style="font-size:{9.2*s}pt;line-height:1.45;text-align:center;margin-bottom:{4*s}mm">{BLURB}</p>
      <div style="display:grid;grid-template-columns:1fr 1fr;gap:{2.4*s}mm;margin-bottom:{4*s}mm">{cells}</div>
      <ul style="font-size:{8.2*s}pt;line-height:1.5;margin-left:{5*s}mm">{feats}</ul>
      <div style="display:flex;justify-content:space-between;align-items:flex-end;position:absolute;left:{8*s}mm;right:{8*s}mm;bottom:{6*s}mm">
        <div style="font-size:{6.8*s}pt;line-height:1.45;color:#b8c8ea"><b class="orange">SYSTEM</b><br>Windows 10 / 11 (64-bit)<br>
          4 GB memory, 400 MB disk<br>a graphics card for Vulkan<br>Mouse or game controller</div>
        <div style="text-align:right;font-size:{6.8*s}pt;color:#b8c8ea"><img src="{art('ui/logo.png')}" style="height:{11*s}mm;display:block;margin-left:auto;margin-bottom:{1*s}mm">
          Created By Mark Stronks, Stronkie Soft<br>stronkie.itch.io &middot; {VERSION}</div></div>
    </div>'''


def spine(w, h):
    return f'''<div style="width:{w}mm;height:{h}mm;background:linear-gradient(90deg,#08101f,#14264a,#08101f);position:relative;overflow:hidden">
      <div class="title glow" style="position:absolute;left:50%;top:50%;transform:translate(-50%,-50%) rotate(90deg);white-space:nowrap;
        font-size:{w*0.5}pt">STRONKIE'S SPACE TRADER &nbsp;<span class="orange" style="font-size:{w*0.3}pt;letter-spacing:.2em">PC EDITION</span></div>
      <div style="position:absolute;bottom:{w*0.2}mm;left:0;right:0;text-align:center;font-size:{w*0.17}pt;color:#9fb3d8">STRONKIE<br>SOFT</div>
    </div>'''


BOX_W, BOX_H, BOX_D = 180, 230, 45


def box_cover():
    W = BOX_W * 2 + BOX_D
    body = f'''<div style="position:absolute;left:{(420 - W) / 2}mm;top:{(297 - BOX_H) / 2}mm;display:flex">
      {back(BOX_W, BOX_H)}{spine(BOX_D, BOX_H)}{front(BOX_W, BOX_H)}</div>
      <div style="position:absolute;left:{(420 - W) / 2}mm;top:{(297 - BOX_H) / 2 - 7}mm;font-size:7pt;color:#777">
      The PC big box cover ({BOX_W} x {BOX_H} x {BOX_D} mm): back, spine, front. Print on A3, cut along the edges, fold at the spine.</div>'''
    return run_pdf(doc(body, '420mm', '297mm', 'body{width:420mm;height:297mm;position:relative}'), os.path.join(OUT, f'{NAME}_Box_Cover_A3.pdf'), '420mm', '297mm')


def face_png(html, w, h, name, k=6):
    page = doc(f'<div style="zoom:{k:.4f}">{html}</div>', f'{w}mm', f'{h}mm', 'body{margin:0}')
    p = os.path.join(OUT, f'_{name}.png')
    run_png(page, p, int(w * k * 3.7795), int(h * k * 3.7795))
    im = Image.open(p).convert('RGB')
    os.remove(p)
    return im


def warp_onto(out, im, quad):
    w, h = im.size
    src = [(0, 0), (w, 0), (w, h), (0, h)]
    A, B = [], []
    for (x, y), (u, v) in zip(quad, src):
        A.append([x, y, 1, 0, 0, 0, -u * x, -u * y]); B.append(u)
        A.append([0, 0, 0, x, y, 1, -v * x, -v * y]); B.append(v)
    c = np.linalg.solve(np.array(A, float), np.array(B, float))
    layer = im.convert('RGBA').transform(out.size, Image.PERSPECTIVE, tuple(c), Image.BICUBIC)
    m = Image.new('L', out.size, 0)
    ImageDraw.Draw(m).polygon(quad, fill=255)
    out.paste(layer, (0, 0), m)


def box_3d():
    fr = face_png(front(BOX_W, BOX_H), BOX_W, BOX_H, 'front', 2)
    sp = face_png(spine(BOX_D, BOX_H), BOX_D, BOX_H, 'spine', 2)
    tp = face_png(f'<div style="width:{BOX_W}mm;height:{BOX_D}mm;background:#0b1630;display:flex;align-items:center;justify-content:center">'
                  f'<img src="{art("ui/logo.png")}" style="height:{BOX_D*0.6}mm"></div>', BOX_W, BOX_D, 'top', 2)
    out = Image.new('RGBA', (1700, 1700), (0, 0, 0, 0))
    sc = 1250 / fr.height
    fw, fh, dw = fr.width * sc, fr.height * sc, sp.width * sc
    x0, y0 = 420, 250
    tl, bl = (x0, y0), (x0, y0 + fh)
    tr, br = (x0 + fw * 0.92, y0 + fh * 0.035), (x0 + fw * 0.92, y0 + fh * 0.975)
    stl, sbl = (x0 - dw * 0.62, y0 - dw * 0.30), (x0 - dw * 0.62, y0 + fh - dw * 0.18)
    sh = Image.new('L', out.size, 0)
    ImageDraw.Draw(sh).polygon([bl, br, (br[0] + 70, br[1] + 55), (sbl[0] + 90, sbl[1] + 75), sbl], fill=160)
    out.paste((2, 4, 10, 255), (0, 0), sh.filter(ImageFilter.GaussianBlur(28)))
    warp_onto(out, Image.blend(sp, Image.new('RGB', sp.size, (0, 0, 0)), 0.3), [stl, tl, bl, sbl])
    warp_onto(out, Image.blend(tp, Image.new('RGB', tp.size, (255, 255, 255)), 0.1),
              [stl, (stl[0] + tr[0] - tl[0], stl[1] + tr[1] - tl[1]), tr, tl])
    warp_onto(out, fr, [tl, tr, br, bl])
    ImageDraw.Draw(out).line([tl, bl], fill=(255, 255, 255, 80), width=3)
    bb = out.getbbox()
    out = out.crop((bb[0] - 60, bb[1] - 60, bb[2] + 60, bb[3] + 60))
    bg = Image.new('RGB', out.size, (5, 8, 15))
    bg = Image.composite(Image.new('RGB', out.size, (24, 49, 95)), bg, Image.linear_gradient('L').resize(out.size))
    bg.paste(out, (0, 0), out)
    p = os.path.join(OUT, f'{NAME}_Box_3D.png')
    bg.save(p)
    return p


# ================================================================== the CD
def disc(d=117, hole=41, real=False):
    s = d / 117
    return f'''<div style="position:relative;width:{d}mm;height:{d}mm;border-radius:50%;overflow:hidden;background:#05080f">
      <div style="position:absolute;inset:0;background:url({KEY}) 50% 50%/cover"></div>
      <div style="position:absolute;inset:0;background:radial-gradient(circle,#05080f00 30%,#05080f44 55%,#05080fdd 100%)"></div>
      <img src="{art('ui/logo.png')}" style="position:absolute;top:{10*s}mm;left:50%;transform:translateX(-50%);width:{78*s}mm">
      <div class="title orange" style="position:absolute;bottom:{17*s}mm;left:0;right:0;text-align:center;font-size:{6.5*s}pt;letter-spacing:.3em">PC EDITION &middot; CD-ROM</div>
      <div style="position:absolute;bottom:{9*s}mm;left:0;right:0;text-align:center;font-size:{4.6*s}pt;color:#eef3ff">
        For Windows &middot; {VERSION} &middot; Created By Mark Stronks, Stronkie Soft</div>
      <div style="position:absolute;left:50%;top:50%;width:{hole}mm;height:{hole}mm;transform:translate(-50%,-50%);border-radius:50%;
        background:{'transparent' if real else '#fff'};border:{'1.2mm solid #d8d8e8' if real else '.3mm dashed #999'}"></div>
    </div>'''


def cd_label():
    one = disc()
    body = f'''<div style="font-size:7pt;color:#777;position:absolute;top:8mm;left:12mm">CD-ROM labels (117 mm, hole 41 mm). Print on A4 label
      paper or plain paper, cut out along the edge and the dashed circle.</div>
      <div style="position:absolute;top:18mm;left:46.5mm">{one}</div><div style="position:absolute;top:150mm;left:46.5mm">{one}</div>'''
    return run_pdf(doc(body, '210mm', '297mm', 'body{width:210mm;height:297mm;position:relative}'), os.path.join(OUT, f'{NAME}_CD_Label.pdf'), '210mm', '297mm')


def disc_png():
    page = doc(f'''<div style="zoom:8"><div style="position:relative;width:120mm;height:120mm;border-radius:50%">
        <div style="position:absolute;left:1.5mm;top:1.5mm">{disc(real=True)}</div>
        <div style="position:absolute;left:50%;top:50%;width:41mm;height:41mm;transform:translate(-50%,-50%);border-radius:50%;
          background:conic-gradient(#c8c8d8,#f4f4ff,#b8b8c8,#ececff,#c0c0d0,#f8f8ff,#c8c8d8)"></div></div></div>''',
               '120mm', '120mm', 'body{margin:0;background:transparent}')
    p = os.path.join(OUT, f'{NAME}_CD.png')
    run_png(page, p, 3630, 3630, transparent=True)
    im = Image.open(p)
    im = im.crop(im.getbbox()).resize((1400, 1400), Image.LANCZOS)
    a = np.zeros((1400, 1400), np.uint8)
    yy, xx = np.mgrid[:1400, :1400]
    r = np.hypot(xx - 699.5, yy - 699.5)
    a[(r < 699) & (r > 87)] = 255
    im.putalpha(Image.fromarray(a))
    im.save(p)
    return p


def cd_sleeve():
    left = f'''<div style="width:120mm;height:120mm;background:#05080f;color:#eef3ff;padding:9mm;position:relative">
      <div class="title glow" style="font-size:11pt;margin-bottom:3mm">On this CD-ROM</div>
      <div style="font-size:7.2pt;line-height:1.5">
        <b class="orange">Stronkie's Space Trader - PC Edition</b><br>The Amiga 500 space game rebuilt for the PC: 33 stars,
        live 3D stations, the Lazarus Signal story.<br><br>
        <b class="orange">To start</b><br>Copy the CD to a folder and start StronkiesSpaceTrader_PC.exe.<br><br>
        <b class="orange">Extras</b><br>The pilot manual and the star chart (PDF).</div>
      <div style="position:absolute;bottom:8mm;left:9mm;right:9mm;font-size:5.8pt;color:#9fb3d8">
        Created By Mark Stronks, Stronkie Soft<br>stronkie.itch.io &middot; {VERSION}</div></div>'''
    body = f'''<div style="font-size:7pt;color:#777;position:absolute;top:8mm;left:12mm">CD sleeve: the front booklet of the jewel case
      (240 x 120 mm). Cut out, fold in the middle, slide it into the front of the case. The cover is on the right.</div>
      <div style="position:absolute;top:20mm;left:15mm;display:flex;outline:.2mm solid #999">{left}{front(120, 120)}</div>'''
    return run_pdf(doc(body, '270mm', '160mm', 'body{width:270mm;height:160mm;position:relative}'), os.path.join(OUT, f'{NAME}_CD_Sleeve.pdf'), '270mm', '160mm')


def cd_back():
    sp = lambda: '''<div style="width:6.5mm;height:118mm;background:#0b1630;position:relative;overflow:hidden">
      <div class="title glow" style="position:absolute;left:50%;top:50%;transform:translate(-50%,-50%) rotate(90deg);white-space:nowrap;font-size:6.5pt">
      STRONKIE'S SPACE TRADER &nbsp;<span class="orange" style="font-size:5pt;letter-spacing:.2em">PC EDITION</span></div></div>'''
    shots = ['07_flight_chase', 'i_bar', '09_pirate', 'i_market_ui', '09b_systemmap', '13_cutscene']
    cells = ''.join(f'<img src="{shot(n)}" style="width:100%;aspect-ratio:16/9;object-fit:cover;border:.3mm solid #3d6fb8;border-radius:.5mm">' for n in shots)
    feats = ''.join(f'<li>{x}</li>' for x in FEATURES[:4])
    mid = f'''<div style="width:138mm;height:118mm;color:#eef3ff;padding:6mm 7mm;position:relative;
        background:radial-gradient(circle at 70% 15%,#18315f,#05080f 70%)">
      <div class="title glow" style="font-size:12pt;text-align:center;margin-bottom:1.5mm">Your ship. Your stars. Your story.</div>
      <p style="font-size:6.4pt;line-height:1.4;text-align:center;margin-bottom:2.2mm">{BLURB}</p>
      <div style="display:grid;grid-template-columns:repeat(3,1fr);gap:1.6mm;margin-bottom:2.2mm">{cells}</div>
      <ul style="font-size:6pt;line-height:1.45;margin-left:3.5mm">{feats}</ul>
      <div style="position:absolute;left:7mm;right:7mm;bottom:5mm;display:flex;justify-content:space-between;align-items:flex-end;font-size:5.4pt;color:#b8c8ea">
        <span><b class="orange">SYSTEM</b> Windows 10 / 11 (64-bit) &middot; 4 GB &middot; 400 MB<br>mouse or controller</span>
        <span style="text-align:right">Created By Mark Stronks, Stronkie Soft &middot; {VERSION}</span></div></div>'''
    body = f'''<div style="font-size:7pt;color:#777;position:absolute;top:8mm;left:12mm">CD case back inlay (151 x 118 mm with a 6.5 mm spine at
      both sides). Cut out, fold the spines, put it under the CD tray.</div>
      <div style="position:absolute;top:20mm;left:29.5mm;display:flex;outline:.2mm solid #999">{sp()}{mid}{sp()}</div>'''
    return run_pdf(doc(body, '210mm', '297mm', 'body{width:210mm;height:297mm;position:relative}'), os.path.join(OUT, f'{NAME}_CD_Case_Back.pdf'), '210mm', '297mm')


if __name__ == '__main__':
    only = sys.argv[3:]
    for fn in (star_chart, manual, box_cover, box_3d, cd_label, disc_png, cd_sleeve, cd_back):
        if only and fn.__name__ not in only:
            continue
        print(fn())
