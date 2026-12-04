#!/usr/bin/env python3
"""make_packs.py VERSION - after the Godot export (build/StronkiesSpaceTrader_PC.exe):
  build/StronkiesSpaceTrader_PC_V<v>.zip                 the game for Windows
  build/StronkiesSpaceTrader_PC_Pictures_To_Upgrade.zip  every picture, in its folder, + ReadMe"""
import os, sys, json, zipfile, collections
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE)
V = sys.argv[1] if len(sys.argv) > 1 else '1.0'
B = os.path.join(ROOT, 'build')

def pictures_readme():
    L = json.load(open(os.path.join(HERE, 'art_list.json')))
    by = collections.OrderedDict()
    for a in L: by.setdefault(a['folder'], []).append(a)
    intro = {'backgrounds': 'Full screen pictures behind the menus and screens.',
             'cutscenes': 'Behind the story cut scenes of "The Lazarus Signal" (portrait and text box are drawn on top, in the lower part).',
             'portraits': 'The people: chest-up portraits looking at the camera (cut scenes, the bar, the commander screen).',
             'planets': 'Planet surfaces wrapped around the 3D planets. MUST be seamless equirectangular maps (2:1, left/right edges meet, top/bottom are the poles).',
             'suns': 'Star surfaces wrapped around the 3D suns. Seamless equirectangular 2:1.',
             'space': 'The space sky all around you, one per star colour. Seamless 360 degree equirectangular panorama 2:1 (4096x2048 or 8192x4096).',
             'ships': 'Hull textures, tiled over the 3D ships. Seamless tileable squares.',
             'stations': 'Textures of the station, bases, gates, lane rings, asteroids, crates. Seamless tileable squares.',
             'shipyard': 'The big picture of each ship in the shipyard (16:9).',
             'goods': 'Market icons (square).', 'equipment': 'Equipment shop icons (square), eq_00 to eq_15 in the shop order.',
             'ui': 'The logo, the cockpit frame (F4 in flight) and your Stronkie Soft banner (shown at the start).'}
    out = ["STRONKIE'S SPACE TRADER - PC EDITION", "PICTURES TO UPGRADE", "Created By Mark Stronks, Stronkie Soft", "=" * 60, "",
           "Every picture the PC Edition uses is in this zip, in the folders the game",
           "uses. Upgrade any of them with your AI image tool, keep the SAME file name",
           "and folder, and the game uses them at once:", "",
           "  1. Unzip this next to StronkiesSpaceTrader_PC.exe, so you get the folder",
           "     'art' beside the .exe (for example art\\planets\\earth.jpg).",
           "  2. Replace the pictures you upgraded. Start the game: no new build needed.",
           "  (Or send them back and they get built into the game.)", "",
           "- .jpg and .png both work (the game tries both). Use PNG where the picture",
           "  needs transparency (ui\\logo.png, ui\\cockpit.png).",
           "- Bigger is fine. Keep the same shape (2:1, 16:9, square, portrait).",
           "- Optional 3D models: put a .glb in art\\models\\<name>.glb (sparrow, falcon,",
           "  condor, mule, valkyrie, talon, corsair, lancer, hauler, kharr, nightfall,",
           "  mothership, outpost, battleship, pirbase, asteroid, missile, crate) and the",
           "  game uses it instead of the Amiga shape (nose pointing forward, -Z).",
           "- Original Stronkie universe only: no Elite, Star Wars or Star Trek pictures.", "",
           "Count: %d pictures." % len(L), ""]
    for f, items in by.items():
        out += ["-" * 60, "%s\\   %s" % (f, intro.get(f, '')), "-" * 60]
        for a in items:
            out.append("%-24s %-10s %s" % (a['file'], a['size'], a['what']))
            if a['prompt']: out.append("%-24s %-10s   AI prompt: %s" % ('', '', a['prompt']))
        out.append("")
    return '\r\n'.join(out) + '\r\n', L

def main():
    os.makedirs(B, exist_ok=True)
    txt, L = pictures_readme()
    zp = os.path.join(B, 'StronkiesSpaceTrader_PC_Pictures_To_Upgrade.zip')
    with zipfile.ZipFile(zp, 'w', zipfile.ZIP_DEFLATED) as z:
        z.writestr('ReadMe_Pictures_To_Upgrade.txt', txt)
        for a in L:
            z.write(os.path.join(ROOT, 'art', a['folder'], a['file']), 'art/%s/%s' % (a['folder'], a['file']))
        z.writestr('art/models/put_glb_models_here.txt', 'Optional: <name>.glb 3D models (see the ReadMe).\r\n')
    print('pictures zip:', zp, os.path.getsize(zp) // 1024, 'KB')
    exe = os.path.join(B, 'StronkiesSpaceTrader_PC.exe')
    if os.path.exists(exe):
        gp = os.path.join(B, 'StronkiesSpaceTrader_PC_V%s.zip' % V)
        with zipfile.ZipFile(gp, 'w', zipfile.ZIP_DEFLATED) as z:
            z.write(exe, 'StronkiesSpaceTrader_PC/StronkiesSpaceTrader_PC.exe')
            z.write(os.path.join(ROOT, 'ReadMe.txt'), 'StronkiesSpaceTrader_PC/ReadMe.txt')
            z.writestr('StronkiesSpaceTrader_PC/art/put_upgraded_pictures_here.txt',
                       'Upgraded pictures go here, in the same folders as in the Pictures To Upgrade zip\r\n(art\\planets\\earth.jpg ...). The game uses them instead of its own.\r\n')
        print('game zip:', gp, os.path.getsize(gp) // 1024, 'KB')

if __name__ == '__main__':
    main()
