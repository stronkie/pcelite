# Stronkie's Space Trader - PC Edition

The Enhanced Edition (V1.3) of the Amiga 500 game **Stronkie's Space Trader**, rebuilt for PC in Godot 4.7.
Created By Mark Stronks, Stronkie Soft (c) 2026.

## What is in here

| Folder | What |
|---|---|
| `scripts/` | The game (GDScript): `main.gd` screens, `flight.gd` flying, `station.gd` docked menus, `game.gd` commander/economy/story, `data.gd` the universe |
| `data/universe.json` | Stars, goods, equipment, ships, gate network, bases, 3D models, story texts - made from the Amiga data |
| `art/` | Every picture (to be upgraded; see `tools/art_list.json`) |
| `audio/` | Music (Grieg, Satie, Mozart) and sound effects |
| `tools/` | `make_data.py`, `make_art.py`, `make_audio.py`, `make_packs.py`, and the Amiga tools in `tools/amiga/` |

## Building

```
python3 tools/make_data.py          # data/universe.json from the Amiga data
python3 tools/make_art.py           # the starting pictures
python3 tools/make_audio.py         # sound effects
python3 tools/make_music_fm.py      # the FM music (Elite II classical pieces)
godot --headless --import
godot --headless --export-release "Windows Desktop" build/StronkiesSpaceTrader_PC.exe
python3 tools/make_packs.py 1.0     # the release zip and the pictures zip
```

Self test (plays through station, market, flight, combat, gates, lanes, docking, story, saving):
`godot --headless -- --selftest` (add `--shots` under a display for screenshots).

## Pictures

The game loads each picture from the folder `art` next to the .exe first, then from its own copy, so upgraded
pictures work without a new build. Optional `.glb` models go in `art/models/`.
