#!/usr/bin/env python3
"""make_sound.py - samples and music.  Writes build/gen/sound.i (chip data)
and build/gen/sound_equ.i.  Music (classical, public domain):
  title          Morning Mood (Edvard Grieg, Peer Gynt, 1875)
  cut scenes     Gymnopedie No. 1 (Erik Satie, 1888)
  docking        Eine kleine Nachtmusik (W. A. Mozart, 1787)"""
import os, sys, math
import numpy as np
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), '..', 'build', 'gen')
CLOCK = 3546895
rng = np.random.default_rng(3)

def env(n, a=0.005, rate=11025, curve=2.0):
    t = np.arange(n) / n
    e = (1 - t) ** curve
    na = int(a * rate)
    if na: e[:na] *= np.linspace(0, 1, na)
    return e

def sweep(f0, f1, dur, rate=11025, kind='sq'):
    n = int(dur * rate)
    f = np.geomspace(f0, f1, n)
    ph = np.cumsum(f) / rate
    if kind == 'sq': w = np.sign(np.sin(2 * np.pi * ph))
    elif kind == 'saw': w = 2 * (ph % 1) - 1
    else: w = np.sin(2 * np.pi * ph)
    return w

def noise(n, smooth=1):
    x = rng.uniform(-1, 1, n)
    if smooth > 1:
        k = np.ones(smooth) / smooth
        x = np.convolve(x, k, 'same')
        x /= max(1e-6, np.abs(x).max())
    return x

def S(x):
    x = np.clip(x, -1, 1)
    b = np.round(x * 127).astype(int)
    if len(b) % 2: b = np.append(b, 0)
    return b

R = 11025
SFX = []  # name, samples, rate, volume
def add(name, x, rate=R, vol=64): SFX.append((name, S(x), rate, vol))

n = int(0.13 * R); add('LASER', sweep(1800, 300, 0.13) * env(n, curve=1.2) * 0.8, vol=50)
n = int(0.16 * R); add('ELASER', sweep(900, 160, 0.16, kind='saw') * env(n) * 0.9, vol=48)
r8 = 7000; n = int(0.9 * r8); add('BOOM', noise(n, 6) * env(n, rate=r8, curve=2.5), r8, 64)
n = int(0.07 * R); add('HIT', noise(n, 2) * env(n), vol=44)
n = int(0.25 * R); add('HURT', (noise(n, 3) * 0.6 + sweep(220, 90, 0.25) * 0.5) * env(n), vol=60)
n = int(0.45 * R); add('MISSILE', (noise(n, 4) * 0.7 + sweep(300, 900, 0.45, kind='saw') * 0.4) * env(n, a=0.05, curve=1), vol=50)
n = int(0.5 * R); t = np.arange(n) / R
add('ECM', np.sign(np.sin(2 * np.pi * (600 + 300 * np.sin(2 * np.pi * 18 * t)) * t)) * env(n, curve=1) * 0.6, vol=46)
n = int(0.6 * R); t = np.arange(n) / R
add('ALARM', np.sign(np.sin(2 * np.pi * np.where((t * 6).astype(int) % 2, 880, 660) * t)) * 0.55 * env(n, curve=0.3), vol=40)
n = int(0.06 * R); t = np.arange(n) / R
add('BEEP', np.sign(np.sin(2 * np.pi * 1320 * t)) * 0.5 * env(n, curve=0.5), vol=36)
n = int(0.18 * R); add('SCOOP', sweep(300, 1500, 0.18, kind='sin') * env(n, curve=0.7), vol=50)
n = int(0.7 * R); add('JUMP', (sweep(80, 700, 0.7, kind='saw') * 0.6 + noise(n, 3) * 0.3) * env(n, a=0.2, curve=1), vol=50)
n = int(1.4 * R); add('HYPER', (sweep(60, 2000, 1.4, kind='saw') * 0.5 + noise(n, 2) * 0.35) * env(n, a=0.3, curve=0.8), vol=56)
n = int(0.012 * R); t = np.arange(n) / R
add('TYPE', np.sign(np.sin(2 * np.pi * 2400 * t)) * 0.4, vol=20)

# ------------------------------------------------------------ music
NOTE = {'C': 0, 'C#': 1, 'D': 2, 'D#': 3, 'E': 4, 'F': 5, 'F#': 6, 'G': 7, 'G#': 8, 'A': 9, 'A#': 10, 'B': 11}
def freq(n):
    name, octv = n[:-1], int(n[-1])
    return 440.0 * 2 ** ((NOTE[name] + 12 * (octv - 4) - 9) / 12)
WAVELEN = [16, 32, 64]
def period(n, ch):
    if n == 'R': return 0
    p = round(CLOCK / (freq(n) * WAVELEN[ch]))
    assert 124 <= p <= 65535, (n, ch, p)
    return p

def events_from(seq, ch, vol, beat):
    ev = []
    for n, b in seq:
        fr = int(round(b * beat))
        if n == 'R': ev.append((0, fr, 0))
        else:
            ev.append((period(n, ch), fr - 2, vol)); ev.append((0, 2, 0))
    return ev

def morning():
    """Grieg - Morning Mood (in C major), eighth = 10 frames"""
    e = 10
    A = [('G5', 2), ('E5', 1), ('D5', 1), ('C5', 1), ('D5', 1), ('E5', 2)]
    B = [('D5', 1), ('E5', 1), ('G5', 1), ('E5', 1), ('G5', 1), ('A5', 1), ('E5', 2)]
    C = [('A5', 1), ('G5', 1), ('E5', 1), ('D5', 1), ('C5', 4)]
    phrase = A + [('R', 1)] + A + [('R', 1)] + B + C + [('R', 2)]
    mel = phrase * 2
    n = sum(d for _, d in mel)
    # harmony: one chord per 6 eighths
    chords = [('C3', ['C4', 'E4', 'G4']), ('C3', ['C4', 'E4', 'G4']), ('G2', ['B3', 'D4', 'G4']), ('C3', ['C4', 'E4', 'G4']),
              ('F2', ['A3', 'C4', 'F4']), ('C3', ['C4', 'E4', 'G4']), ('G2', ['B3', 'D4', 'F4']), ('C3', ['C4', 'E4', 'G4'])]
    bass, arp = [], []
    k = 0; t = 0
    while t < n:
        root, ns = chords[k % len(chords)]; k += 1
        bass += [(root, 6)]
        arp += [(ns[0], 2), (ns[1], 2), (ns[2], 2)]
        t += 6
    over = t - n
    bass[-1] = (bass[-1][0], 6 - over) if over < 6 else bass[-1]
    arp = arp[:len(arp)]
    # trim the arpeggio to the same length
    tot = 0; arp2 = []
    for nn, d in arp:
        if tot + d > n: d = n - tot
        if d > 0: arp2.append((nn, d))
        tot += d
    return [events_from(mel, 0, 44, e), events_from(arp2, 1, 20, e), events_from(bass, 2, 40, e)]

def nachtmusik():
    """Mozart - Eine kleine Nachtmusik (G major), eighth = 8 frames"""
    e = 8
    m = [('G4', 2), ('R', 1), ('D4', 1), ('G4', 2), ('R', 1), ('D4', 1),
         ('G4', 1), ('D4', 1), ('G4', 1), ('B4', 1), ('D5', 2), ('R', 2),
         ('C5', 2), ('R', 1), ('A4', 1), ('C5', 2), ('R', 1), ('A4', 1),
         ('C5', 1), ('A4', 1), ('F#4', 1), ('A4', 1), ('D4', 2), ('R', 2),
         ('G4', 1), ('G4', 1), ('G4', 1), ('F#4', 1), ('E4', 1), ('E4', 1), ('E4', 1), ('G4', 1),
         ('F#4', 1), ('F#4', 1), ('F#4', 1), ('A4', 1), ('C5', 1), ('B4', 1), ('A4', 1), ('G4', 1),
         ('G4', 1), ('G4', 1), ('G4', 1), ('F#4', 1), ('E4', 1), ('E4', 1), ('E4', 1), ('G4', 1),
         ('F#4', 1), ('A4', 1), ('D5', 1), ('C5', 1), ('B4', 2), ('R', 2)]
    harm = ['G', 'G', 'D', 'D', 'C', 'D', 'C', 'D']
    CH = {'G': ('G2', ['B3', 'D4']), 'D': ('D2', ['A3', 'C4']), 'C': ('C3', ['E4', 'G3'])}
    bass, arp = [], []
    for h in harm:
        r, ns = CH[h]
        bass += [(r, 2), ('R', 2), (r, 2), ('R', 2)]
        arp += [('R', 1), (ns[0], 1), ('R', 1), (ns[1], 1), ('R', 1), (ns[0], 1), ('R', 1), (ns[1], 1)]
    return [events_from(m, 0, 44, e), events_from(arp, 1, 22, e), events_from(bass, 2, 42, e)]

def gymnopedie():
    """Satie - Gymnopedie No. 1 (3/4, slow), beat = 22 frames"""
    b = 22
    mel = [('R', 12),
           ('R', 1), ('F#5', 1), ('A5', 1), ('G5', 1), ('F#5', 1), ('C#5', 1), ('B4', 1), ('C#5', 1), ('D5', 1), ('A4', 3), ('F#4', 3), ('R', 3),
           ('R', 1), ('F#5', 1), ('A5', 1), ('G5', 1), ('F#5', 1), ('C#5', 1), ('B4', 1), ('C#5', 1), ('D5', 1), ('A4', 3), ('C#5', 3), ('F#5', 3),
           ('E5', 3), ('R', 3)]
    nbars = sum(d for _, d in mel) // 3
    bass, ch = [], []
    for i in range(nbars):
        if i % 2 == 0: bass += [('G2', 1), ('R', 2)]; ch += [('R', 1), ('D4', 2)]
        else: bass += [('D2', 1), ('R', 2)]; ch += [('R', 1), ('C#4', 2)]
    return [events_from(mel, 0, 34, b), events_from(ch, 1, 22, b), events_from(bass, 2, 38, b)]

def waves():
    out = []
    t = np.arange(16) / 16
    w0 = 0.6 * np.sign(np.sin(2 * np.pi * t + 0.1)) + 0.4 * np.sin(2 * np.pi * t)
    t = np.arange(32) / 32
    w1 = 0.7 * (2 * t - 1) + 0.3 * np.sin(2 * np.pi * 2 * t)
    t = np.arange(64) / 64
    w2 = 2 * np.abs(2 * t - 1) - 1
    return [S(w0 * 0.9), S(w1 * 0.9), S(w2 * 0.95)]

def main():
    os.makedirs(OUT, exist_ok=True)
    L = ['; generated by tools/make_sound.py']
    E = ['; generated by tools/make_sound.py']
    for i, (nm, _, _, _) in enumerate(SFX): E.append('SFX_%s\tequ\t%d' % (nm, i))
    E += ['MUS_NONE\tequ\t0', 'MUS_TITLE\tequ\t1', 'MUS_SCENE\tequ\t2', 'MUS_DOCK\tequ\t3']
    L.append('sfx_table:')
    for nm, b, rate, vol in SFX:
        L.append('\tdc.l\tsmp_%s\n\tdc.w\t%d,%d,%d' % (nm.lower(), len(b) // 2, round(CLOCK / rate), vol))
    for nm, b, rate, vol in SFX:
        L.append('smp_%s:' % nm.lower())
        for i in range(0, len(b), 32): L.append('\tdc.b\t' + ','.join(str(v) for v in b[i:i + 32]))
    W = waves()
    for i, w in enumerate(W):
        L.append('wave_%d:' % i); L.append('\tdc.b\t' + ','.join(str(v) for v in w))
    L.append('wavetab:')
    for i, w in enumerate(W): L.append('\tdc.l\twave_%d\n\tdc.w\t%d,0' % (i, len(w) // 2))
    tunes = [morning(), gymnopedie(), nachtmusik()]
    L.append('music_table:')
    for k in range(len(tunes)): L.append('\tdc.l\ttune%d_0,tune%d_1,tune%d_2,wavetab' % (k, k, k))
    for k, chans in enumerate(tunes):
        for c, ev in enumerate(chans):
            L.append('tune%d_%d:' % (k, c))
            for p, f, v in ev: L.append('\tdc.w\t%d,%d,%d' % (p, max(1, f), v))
            L.append('\tdc.w\t$ffff')
        tot = [sum(f for _, f, _ in ev) for ev in chans]
        print('tune %d: channel lengths %s frames' % (k, tot))
    open(os.path.join(OUT, 'sound.i'), 'w').write('\n'.join(L) + '\n\teven\n')
    open(os.path.join(OUT, 'sound_equ.i'), 'w').write('\n'.join(E) + '\n')
    print('sound: %d effects, %d bytes of samples' % (len(SFX), sum(len(b) for _, b, _, _ in SFX)))

if __name__ == '__main__':
    main()
