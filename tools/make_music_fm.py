#!/usr/bin/env python3
"""make_music_fm.py - the classical music of Frontier: Elite II, in new FM
synthesizer arrangements (Yamaha FM style operators, stereo, 44.1 kHz, hall
reverb).  The compositions are public domain; the arrangements are new.
  title.ogg    Mussorgsky - Pictures at an Exhibition: Promenade / The Great Gate of Kiev
  dock.ogg     Johann Strauss II - On the Beautiful Blue Danube (docking, docked)
  combat1.ogg  Richard Wagner - Ride of the Valkyries (combat)
  combat2.ogg  Edvard Grieg - In the Hall of the Mountain King (combat)
  scene.ogg    Mussorgsky - Promenade, quiet (cut scenes)
    python3 tools/make_music_fm.py"""
import os, subprocess, wave
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE)
R = 44100
NOTE = {'C': 0, 'C#': 1, 'Db': 1, 'D': 2, 'D#': 3, 'Eb': 3, 'E': 4, 'F': 5, 'F#': 6, 'Gb': 6, 'G': 7, 'G#': 8, 'Ab': 8, 'A': 9, 'A#': 10, 'Bb': 10, 'B': 11}

def midi(n):
    return NOTE[n[:-1]] + 12 * (int(n[-1]) + 1)
def hz(n):
    m = n if isinstance(n, (int, float)) else midi(n)
    return 440.0 * 2 ** ((m - 69) / 12)
def tr(n, k):
    """transpose a note name by k semitones -> midi number"""
    return (n if isinstance(n, (int, float)) else midi(n)) + k

# ------------------------------------------------------------------ FM voices
def adsr(n, a, d, s, r, gate):
    t = np.arange(n) / R
    e = np.where(t < a, t / max(a, 1e-4), s + (1 - s) * np.exp(-(t - a) / max(d, 1e-4)))
    rel = np.where(t > gate, np.exp(-(t - gate) / max(r, 1e-4)), 1.0)
    return e * rel

def fm(f, dur, inst, vel=1.0):
    p = INST[inst]
    tail = p.get('tail', 0.4)
    n = int((dur + tail) * R)
    t = np.arange(n) / R
    vib = 1.0
    if p.get('vib', 0):
        vib = 1 + p['vib'] * np.sin(2 * np.pi * 5.4 * t) * np.clip((t - 0.25) / 0.4, 0, 1)
    out = np.zeros(n)
    for det in p.get('detune', [0.0]):
        fc = f * (2 ** (det / 1200))
        ph_c = 2 * np.pi * np.cumsum(fc * vib * np.ones(n)) / R
        ph_m = ph_c * p['ratio']
        ienv = p['i1'] + (p['i0'] - p['i1']) * np.exp(-t / p['itime'])
        mod = ienv * np.sin(ph_m + p.get('fb', 0) * np.sin(ph_m))
        if p.get('ratio2'):
            mod = mod + p['i2'] * np.exp(-t / p['itime']) * np.sin(ph_c * p['ratio2'])
        out += np.sin(ph_c * p.get('cratio', 1.0) + mod)
    out /= len(p.get('detune', [0.0]))
    env = adsr(n, p['a'], p['d'], p['s'], p['r'], dur)
    if p.get('trem'):
        env = env * (0.6 + 0.4 * np.abs(np.sin(2 * np.pi * p['trem'] * t)))
    if p.get('noise'):
        out += p['noise'] * np.random.default_rng(int(f)).normal(0, 1, n) * np.exp(-t / 0.05)
    return out * env * vel

INST = {
    'brass':   dict(ratio=1.0, i0=4.5, i1=2.2, itime=0.18, a=0.03, d=0.3, s=0.75, r=0.18, detune=[-4, 4], fb=0.3),
    'horn':    dict(ratio=1.0, i0=2.2, i1=1.3, itime=0.25, a=0.07, d=0.4, s=0.8, r=0.25, detune=[-3, 3]),
    'strings': dict(ratio=1.0, i0=1.6, i1=1.1, itime=0.5, a=0.14, d=0.5, s=0.85, r=0.35, detune=[-7, 0, 7], vib=0.004, tail=0.6),
    'trem':    dict(ratio=1.0, i0=1.5, i1=1.0, itime=0.5, a=0.05, d=0.5, s=0.9, r=0.2, detune=[-6, 6], trem=9.0),
    'pizz':    dict(ratio=1.0, i0=3.0, i1=0.3, itime=0.08, a=0.003, d=0.18, s=0.0, r=0.1, tail=0.3),
    'bass':    dict(ratio=0.5, i0=5.0, i1=1.2, itime=0.09, a=0.004, d=0.6, s=0.5, r=0.12, fb=0.2),
    'bassoon': dict(ratio=2.0, i0=2.4, i1=1.6, itime=0.2, a=0.02, d=0.3, s=0.8, r=0.08, detune=[0]),
    'flute':   dict(ratio=1.0, i0=0.7, i1=0.4, itime=0.3, a=0.06, d=0.4, s=0.85, r=0.15, vib=0.005, noise=0.04),
    'bell':    dict(ratio=3.5, i0=5.0, i1=0.5, itime=0.6, a=0.002, d=1.6, s=0.0, r=1.2, tail=2.5),
    'chime':   dict(ratio=2.76, i0=4.0, i1=0.3, itime=1.2, a=0.002, d=3.0, s=0.0, r=2.0, tail=4.0, ratio2=5.4, i2=1.5),
    'glock':   dict(ratio=4.0, i0=3.0, i1=0.2, itime=0.2, a=0.002, d=0.7, s=0.0, r=0.5, tail=1.2),
    'pad':     dict(ratio=1.0, i0=0.9, i1=0.6, itime=1.0, a=0.6, d=1.0, s=0.9, r=1.0, detune=[-9, 0, 9], vib=0.003, tail=1.5),
    'timp':    dict(ratio=1.5, i0=2.5, i1=0.2, itime=0.06, a=0.002, d=0.5, s=0.0, r=0.4, tail=0.9, noise=0.25),
}

def drum(kind, vel=1.0):
    rng = np.random.default_rng(len(kind))
    if kind == 'crash':
        n = int(2.2 * R); t = np.arange(n) / R
        x = rng.normal(0, 1, n); x = x - np.convolve(x, np.ones(6) / 6, 'same')
        return x * np.exp(-t / 0.7) * 0.35 * vel
    if kind == 'snare':
        n = int(0.3 * R); t = np.arange(n) / R
        return (rng.normal(0, 1, n) * 0.6 + np.sin(2 * np.pi * 190 * t) * 0.5) * np.exp(-t / 0.07) * 0.5 * vel
    if kind == 'kick':
        n = int(0.4 * R); t = np.arange(n) / R
        f = 50 + 90 * np.exp(-t / 0.03)
        return np.sin(2 * np.pi * np.cumsum(f) / R) * np.exp(-t / 0.18) * 0.9 * vel
    return np.zeros(10)

# ------------------------------------------------------------------ the mixer
class Song:
    def __init__(self, length_s):
        self.L = np.zeros(int((length_s + 6) * R)); self.Rr = np.zeros_like(self.L)
    def put(self, x, start_s, pan=0.0, vol=1.0):
        i = int(start_s * R)
        if i >= len(self.L): return
        x = x[:len(self.L) - i] * vol
        self.L[i:i + len(x)] += x * np.sqrt(0.5 * (1 - pan))
        self.Rr[i:i + len(x)] += x * np.sqrt(0.5 * (1 + pan))
    def note(self, n, start, dur, inst, pan=0.0, vol=0.3, vel=1.0):
        if n is None or n == 'R': return
        if isinstance(n, (list, tuple)):
            for m in n: self.note(m, start, dur, inst, pan, vol / max(1, len(n)) ** 0.5, vel)
            return
        self.put(fm(hz(n), dur, inst, vel), start, pan, vol)
    def render(self, wet=0.3, secs=2.6):
        out = []
        for ch, seed in ((self.L, 1), (self.Rr, 2)):
            nir = int(secs * R)
            ir = np.random.default_rng(seed).normal(0, 1, nir) * np.exp(-np.arange(nir) / (nir / 6.5))
            ir[:int(0.012 * R)] = 0
            N = 1 << int(np.ceil(np.log2(len(ch) + nir)))
            y = np.fft.irfft(np.fft.rfft(ch, N) * np.fft.rfft(ir, N), N)[:len(ch)]
            y *= np.abs(ch).max() / (np.abs(y).max() + 1e-9)
            out.append(ch * (1 - wet) + y * wet)
        st = np.stack(out, 1)
        st = np.tanh(st / (np.abs(st).max() + 1e-9) * 1.1) * 0.85
        return st

def seq(song, notes, t0, beat, inst, pan=0.0, vol=0.3, legato=0.95, vel=1.0):
    """notes: [(note or chord or 'R', beats)] -> returns the end time"""
    t = t0
    for n, b in notes:
        song.note(n, t, b * beat * legato, inst, pan, vol, vel)
        t += b * beat
    return t

def save(st, name, trim_s):
    st = st[:int(trim_s * R)]
    fade = int(0.05 * R)
    st[:fade] *= np.linspace(0, 1, fade)[:, None]; st[-fade:] *= np.linspace(1, 0, fade)[:, None]
    p = os.path.join(ROOT, 'audio', 'music', name + '.wav')
    b = (np.clip(st, -1, 1) * 32000).astype(np.int16)
    with wave.open(p, 'wb') as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(R); w.writeframes(b.tobytes())
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', p, '-c:a', 'libvorbis', '-q:a', '6', p[:-4] + '.ogg'], check=True)
    os.remove(p)
    print(name, '%.1f s' % (len(st) / R))

# ================================================================== Blue Danube
def danube():
    beat = 60 / 168.0
    s = Song(100)
    t = 0.0
    # introduction: shimmering strings on A, the horn call D F# A
    for k in range(4):
        s.note(['A4', 'A5'], t + k * 3 * beat, 3 * beat, 'trem', 0.0, 0.10)
    call = [('D4', 1), ('F#4', 1), ('A4', 4), ('R', 6)]
    seq(s, call, t + 0 * beat, beat, 'horn', -0.3, 0.30)
    seq(s, [('D5', 1), ('F#5', 1), ('A5', 4), ('R', 6)], t + 12 * beat, beat, 'flute', 0.3, 0.22)
    for k in range(4):
        s.note(['A4', 'A5'], t + (12 + k * 3) * beat, 3 * beat, 'trem', 0.0, 0.08)
    t = 24 * beat
    def seg(a, b, c, x, y):
        return [(a, 1), (a, 1), (b, 1), (c, 3), (x, 1), ('R', 1), (x, 1), (y, 1), ('R', 1), (y, 1)]
    melody = (seg('D4', 'F#4', 'A4', 'A5', 'F#5') + seg('D4', 'F#4', 'A4', 'A5', 'G5') +
              seg('C#4', 'E4', 'B4', 'B5', 'G5') + seg('C#4', 'E4', 'B4', 'B5', 'F#5') +
              seg('D4', 'F#4', 'D5', 'D6', 'A5') + seg('D4', 'F#4', 'D5', 'D6', 'B5') +
              [('E4', 1), ('E4', 1), ('G4', 1), ('B4', 3), ('B4', 2), ('G#4', 1), ('A4', 3)] +
              [('F#5', 2), ('D5', 1), ('A4', 2), ('E4', 1), ('D4', 3), ('R', 3)])
    bars = ['D', 'D', 'D', 'D', 'D', 'D', 'A7', 'A7', 'A7', 'A7', 'A7', 'A7', 'A7', 'A7', 'D', 'D',
            'D', 'D', 'D', 'D', 'D', 'D', 'G', 'G', 'E7', 'E7', 'A7', 'A7', 'D', 'A7', 'D', 'D']
    CH = {'D': ('D3', ['F#4', 'A4', 'D5']), 'A7': ('A2', ['G4', 'A4', 'C#5']), 'G': ('G2', ['G4', 'B4', 'D5']),
          'E7': ('E3', ['G#4', 'B4', 'D5'])}
    for rep in range(2):
        t1 = seq(s, melody, t, beat, 'strings', -0.15, 0.34)
        seq(s, melody, t, beat, 'flute' if rep == 0 else 'glock', 0.25, 0.14 if rep == 0 else 0.08)
        for i, c in enumerate(bars):
            root, chord = CH[c]
            bt = t + i * 3 * beat
            s.note(root, bt, beat * 0.9, 'pizz', -0.35, 0.42)
            s.note(root, bt, beat * 0.9, 'bass', 0.0, 0.18)
            for k in (1, 2):
                s.note(chord, bt + k * beat, beat * 0.45, 'horn', 0.35, 0.22)
        t = t1
    st = s.render(0.32)
    save(st, 'dock', t + 1.0)

# ================================================================== Valkyries
def valkyries():
    e = 60 / 300.0                # an eighth (9/8, dotted quarter = 100)
    s = Song(80)
    t = 0.0
    def bar(a, b, c):
        return [(a, 1), (b, 2), (a, 1), (b, 1), (c, 3), (b, 1)]
    A = bar('F#3', 'B3', 'D4') + bar('B3', 'D4', 'F#4') + bar('D4', 'F#4', 'A4') + [('F#4', 9)]
    B = bar('A3', 'D4', 'F#4') + bar('D4', 'F#4', 'A4') + bar('F#4', 'A4', 'C#5') + [('A4', 9)]
    C = bar('B3', 'D4', 'F#4') + bar('D4', 'F#4', 'B4') + bar('F#4', 'B4', 'D5') + [('B4', 6), ('A#4', 3)]
    chords = {'A': ['Bm', 'D', 'D', 'F#'], 'B': ['D', 'D', 'F#m', 'A'], 'C': ['Bm', 'Bm', 'Bm', 'F#']}
    CHN = {'Bm': ['B2', 'D3', 'F#3'], 'D': ['D3', 'F#3', 'A3'], 'F#': ['F#2', 'A#2', 'C#3'], 'F#m': ['F#2', 'A2', 'C#3'], 'A': ['A2', 'C#3', 'E3']}
    def swirl(t0, chord, bars_n=1):
        # the rushing strings: quick runs up and down the chord
        notes = [tr(n, 24) for n in chord]
        run = notes + [notes[0] + 12] + notes[::-1][1:]
        k = 0; tt = t0
        while tt < t0 + bars_n * 9 * e - 1e-6:
            s.note(run[k % len(run)], tt, e * 0.3, 'strings', 0.4 if k % 2 else -0.4, 0.06)
            tt += e / 3; k += 1
    # four bars of swirling strings first
    for i, c in enumerate(['Bm', 'Bm', 'Bm', 'Bm']):
        swirl(t + i * 9 * e, CHN[c])
        s.note(CHN[c][0], t + i * 9 * e, 8 * e, 'trem', 0.0, 0.12)
    s.put(drum('crash'), t, 0.3, 0.5)
    t += 4 * 9 * e
    for rep, ph in enumerate(['A', 'B', 'A', 'C']):
        mel = {'A': A, 'B': B, 'C': C}[ph]
        seq(s, mel, t, e, 'brass', -0.1, 0.34)
        seq(s, [(tr(n, -12) if n != 'R' else n, b) for n, b in mel], t, e, 'horn', 0.2, 0.2)
        if rep >= 2: seq(s, [(tr(n, 12) if n != 'R' else n, b) for n, b in mel], t, e, 'strings', 0.4, 0.12)
        for i, c in enumerate(chords[ph]):
            bt = t + i * 9 * e
            swirl(bt, CHN[c])
            s.note(tr(CHN[c][0], -12), bt, 9 * e * 0.9, 'bass', 0.0, 0.2)
            for k in (0, 3, 6):
                s.note(tr(CHN[c][0], -12), bt + k * e, e * 0.8, 'timp', -0.2, 0.35, 1.0 if k == 0 else 0.6)
            s.note(CHN[c], bt + 3 * e, 2 * e, 'horn', 0.35, 0.1)
            s.note(CHN[c], bt + 6 * e, 2 * e, 'horn', 0.35, 0.1)
        s.put(drum('crash'), t, 0.3, 0.45)
        t += 4 * 9 * e
    st = s.render(0.28)
    save(st, 'combat1', t + 1.5)

# ================================================================== Mountain King
def mountain_king():
    s = Song(90)
    A = [('B3', .5), ('C#4', .5), ('D4', .5), ('E4', .5), ('F#4', .5), ('D4', .5), ('F#4', 1),
         ('F4', .5), ('C#4', .5), ('F4', 1), ('E4', .5), ('C4', .5), ('E4', 1),
         ('B3', .5), ('C#4', .5), ('D4', .5), ('E4', .5), ('F#4', .5), ('D4', .5), ('F#4', .5), ('B4', .5),
         ('A4', .5), ('F#4', .5), ('D4', .5), ('F#4', .5), ('A4', 2)]
    bassline = ['B2', 'F#2', 'B2', 'F#2', 'C#3', 'G#2', 'C3', 'G2', 'B2', 'F#2', 'B2', 'F#2', 'D3', 'A2', 'D3', 'A2']
    blocks = [0, 0, 7, 0, 0, 0, 7, 0, 0, 7, 0, 0]       # transpositions (up a fifth = 7)
    t = 0.0
    total_beats = len(blocks) * 16
    bpm0, bpm1 = 100, 210
    done = 0
    for bi, k in enumerate(blocks):
        layer = min(3, bi // 3)
        # accelerando: the tempo grows block by block
        bpm = bpm0 + (bpm1 - bpm0) * (bi / (len(blocks) - 1)) ** 1.4
        beat = 60 / bpm
        mel = [(tr(n, k), b) for n, b in A]
        seq(s, [(tr(n, -12), b) for n, b in mel], t, beat, 'bassoon', -0.2, 0.30, 0.8)
        if layer >= 1: seq(s, mel, t, beat, 'strings', 0.3, 0.2, 0.8)
        if layer >= 2: seq(s, [(tr(n, 12), b) for n, b in mel], t, beat, 'brass', 0.0, 0.18, 0.8)
        if layer >= 3: seq(s, [(tr(n, 12), b) for n, b in mel], t, beat, 'glock', 0.4, 0.06, 0.8)
        for i, bn in enumerate(bassline):
            bt = t + i * beat
            s.note(tr(bn, k), bt, beat * 0.5, 'pizz', -0.4, 0.4)
            if layer >= 2 and i % 2 == 0: s.note(tr(bn, k - 12), bt, beat * 0.5, 'timp', 0.0, 0.3)
            if layer >= 3:
                s.put(drum('snare', 0.6), bt + beat * 0.5, 0.2, 0.4)
        if layer >= 3 and bi % 2 == 0: s.put(drum('crash'), t, -0.3, 0.4)
        t += 16 * beat
    # the end: big chords
    beat = 60 / bpm1
    for k, c in enumerate([['B2', 'F#3', 'B3', 'D4'], ['F#2', 'C#3', 'F#3', 'A#3'], ['B2', 'F#3', 'B3', 'D4']]):
        s.note(c, t + k * beat * 2, beat * 1.5, 'brass', 0.0, 0.5)
        s.note(c[0], t + k * beat * 2, beat, 'timp', 0.0, 0.5)
        s.put(drum('crash'), t + k * beat * 2, 0.0, 0.5)
    t += 6 * beat
    st = s.render(0.25)
    save(st, 'combat2', t + 2.0)

# ================================================================== Promenade / Great Gate
PROM = [('G4', 1), ('F4', 1), ('Bb4', 1), ('C5', 1), ('F5', .5), ('D5', .5),
        ('C5', 1), ('Bb4', 1), ('C5', 1), ('G4', 1), ('F4', 2)]
PROM_CH = [['Eb3', 'G3', 'Bb3'], ['Bb2', 'D3', 'F3'], ['Bb2', 'D3', 'F3'], ['F2', 'A3', 'C3'], ['Bb2', 'D3', 'F3'], ['Bb2', 'F3', 'D3'],
           ['F2', 'A3', 'C3'], ['G2', 'D3', 'Bb3'], ['C3', 'Eb3', 'G3'], ['Eb3', 'G3', 'Bb3'], ['Bb2', 'D3', 'F3']]

def promenade(s, t, beat, solo_inst, choir_inst, vol=1.0, grand=False):
    # solo statement, then answered in full harmony
    t1 = seq(s, PROM, t, beat, solo_inst, -0.2, 0.32 * vol)
    tt = t1
    for (n, b), ch in zip(PROM, PROM_CH):
        s.note([n] + [tr(x, 12) for x in ch], tt, b * beat * 0.97, choir_inst, 0.15, 0.42 * vol)
        s.note(tr(ch[0], -12), tt, b * beat * 0.97, 'bass', 0.0, 0.2 * vol)
        if grand:
            s.note(tr(ch[0], -12), tt, b * beat * 0.5, 'timp', -0.2, 0.25 * vol)
        tt += b * beat
    return tt

def title():
    beat = 60 / 84.0
    s = Song(120)
    t = 0.0
    t = promenade(s, t, beat, 'horn', 'brass', 0.9)
    s.put(drum('crash'), t, 0.2, 0.4)
    t = promenade(s, t, beat * 0.95, 'brass', 'brass', 1.0, grand=True)
    # the Great Gate: big E-flat chords with ringing bells
    gate = [(['Eb3', 'G3', 'Bb3', 'Eb4'], 3), (['Ab2', 'C3', 'Eb3', 'Ab3'], 3), (['Eb3', 'G3', 'Bb3', 'Eb4'], 3),
            (['Bb2', 'D3', 'F3', 'Bb3'], 3), (['Eb3', 'G3', 'Bb3', 'Eb4'], 3), (['Ab2', 'C3', 'Eb3', 'C4'], 3),
            (['Bb2', 'F3', 'Bb3', 'D4'], 3), (['Eb3', 'G3', 'Bb3', 'Eb4'], 6)]
    s.put(drum('crash'), t, -0.2, 0.5)
    for k, (ch, b) in enumerate(gate):
        s.note([tr(x, 12) for x in ch], t, b * beat * 0.95, 'brass', 0.0, 0.5)
        s.note(ch, t, b * beat * 0.95, 'strings', -0.3, 0.3)
        s.note(tr(ch[0], -12), t, b * beat, 'bass', 0.0, 0.3)
        s.note(tr(ch[0], -12), t, beat * 0.6, 'timp', 0.2, 0.45)
        for j, bell in enumerate(['Eb5', 'Bb4', 'G4']):
            s.note(bell, t + j * beat, beat * 2, 'chime', 0.5 - j * 0.4, 0.16)
        t += b * beat
    s.put(drum('crash'), t - 6 * beat, 0.2, 0.5)
    st = s.render(0.38, 3.2)
    save(st, 'title', t + 3.5)

def scene():
    beat = 60 / 66.0
    s = Song(90)
    t = 0.0
    for k in range(2):
        s.note(['Bb2', 'F3', 'D4'], t, 12 * beat, 'pad', 0.0, 0.18)
        t = promenade(s, t, beat, 'flute', 'strings', 0.6)
        s.note(['Eb3', 'Bb3', 'G4'], t, 6 * beat, 'pad', 0.0, 0.18)
        t += 2 * beat
    st = s.render(0.42, 3.0)
    save(st, 'scene', t + 3.0)

def main():
    os.makedirs(os.path.join(ROOT, 'audio', 'music'), exist_ok=True)
    danube(); valkyries(); mountain_king(); title(); scene()

if __name__ == '__main__':
    main()
