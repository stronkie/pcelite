#!/usr/bin/env python3
"""make_audio.py - the music and sound effects of the PC Edition.
Music: the same classical pieces as on the Amiga (public domain), played
on a nicer synthesizer with reverb:
  title      Morning Mood (Edvard Grieg, 1875)
  scene      Gymnopedie No. 1 (Erik Satie, 1888)
  dock       Eine kleine Nachtmusik (W. A. Mozart, 1787)
  space      a calm space ambience (new)
Writes audio/music/*.ogg and audio/sfx/*.wav.   python3 tools/make_audio.py"""
import os, sys, subprocess, wave
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE)
sys.path.insert(0, os.path.join(HERE, 'amiga'))
sys.argv = [sys.argv[0], '/tmp/pcelite_gen']
R = 44100
rng = np.random.default_rng(5)

def save_wav(path, x, rate=R):
    x = np.clip(x, -1, 1)
    b = (x * 32000).astype(np.int16)
    with wave.open(path, 'wb') as w:
        w.setnchannels(1 if b.ndim == 1 else 2); w.setsampwidth(2); w.setframerate(rate)
        w.writeframes(b.tobytes())

def reverb(x, secs=2.2, wet=0.28, seed=1):
    n = int(secs * R)
    r = np.random.default_rng(seed)
    ir = r.normal(0, 1, n) * np.exp(-np.arange(n) / (n / 6))
    ir[0] = 0
    L = len(x) + n
    N = 1 << int(np.ceil(np.log2(L)))
    y = np.fft.irfft(np.fft.rfft(x, N) * np.fft.rfft(ir, N), N)[:L]
    y /= np.abs(y).max() + 1e-9
    out = np.zeros(L); out[:len(x)] = x
    return out * (1 - wet) + y * wet * np.abs(x).max()

NOTE = {'C': 0, 'C#': 1, 'D': 2, 'D#': 3, 'E': 4, 'F': 5, 'F#': 6, 'G': 7, 'G#': 8, 'A': 9, 'A#': 10, 'B': 11}
def freq(n):
    name, o = n[:-1], int(n[-1])
    return 440.0 * 2 ** ((NOTE[name] + 12 * (o - 4) - 9) / 12)

def piano(f, dur):
    n = int((dur + 0.6) * R); t = np.arange(n) / R
    x = sum((0.6 / k) * np.sin(2 * np.pi * f * k * t * (1 + 0.0004 * k)) * np.exp(-t * (1.5 + k * 0.9)) for k in range(1, 7))
    a = np.minimum(1, t / 0.004)
    rel = np.where(t > dur, np.exp(-(t - dur) * 9), 1)
    return x * a * rel

def strings(f, dur):
    n = int((dur + 0.4) * R); t = np.arange(n) / R
    vib = 1 + 0.003 * np.sin(2 * np.pi * 5.2 * t)
    ph = np.cumsum(f * vib) / R
    x = sum((0.5 / k) * np.sin(2 * np.pi * k * ph + k) for k in range(1, 9))
    env = np.minimum(1, t / 0.12) * np.where(t > dur, np.exp(-(t - dur) * 6), 1)
    return x * env * 0.5

def bassv(f, dur):
    n = int((dur + 0.3) * R); t = np.arange(n) / R
    x = np.sin(2 * np.pi * f * t) + 0.3 * np.sin(4 * np.pi * f * t)
    return x * np.minimum(1, t / 0.01) * np.exp(-t * 1.2) * np.where(t > dur, np.exp(-(t - dur) * 10), 1)

def render(chans, frame_s=0.02, voices=(piano, strings, bassv), vols=(0.5, 0.25, 0.45)):
    tracks = []
    for c, seq in enumerate(chans):
        tot = sum(f for _, f in seq) * frame_s
        buf = np.zeros(int((tot + 3) * R))
        t = 0.0
        for n, fr in seq:
            d = fr * frame_s
            if n != 'R':
                s = voices[c](freq(n), d * 0.95) * vols[c]
                i = int(t * R); buf[i:i + len(s)] += s[:len(buf) - i]
            t += d
        tracks.append(buf)
    L = max(len(b) for b in tracks)
    mix = sum(np.pad(b, (0, L - len(b))) for b in tracks)
    mix = reverb(mix)
    return mix / (np.abs(mix).max() + 1e-9) * 0.8

def tunes():
    import make_sound as M
    M.events_from = lambda seq, ch, vol, beat: [(n, int(round(b * beat))) for n, b in seq]
    return {'title': (M.morning(), 0.02 * 1.15), 'scene': (M.gymnopedie(), 0.02 * 1.1), 'dock': (M.nachtmusik(), 0.02 * 1.1)}

def ambience(secs=48):
    n = secs * R; t = np.arange(n) / R
    x = np.zeros(n)
    for f, a in ((55, .3), (82.4, .22), (110, .15), (164.8, .1), (220, .06)):
        x += a * np.sin(2 * np.pi * f * t + 2 * np.sin(2 * np.pi * 0.05 * t * f / 55))
    x *= 0.6 + 0.4 * np.sin(2 * np.pi * t / secs * 2) ** 2
    noise = np.convolve(rng.normal(0, 1, n), np.ones(400) / 400, 'same') * 2
    x = x * 0.7 + noise * 0.3
    fade = np.minimum(1, np.minimum(t, secs - t) / 3)
    return x * fade / np.abs(x).max() * 0.6

def ogg(path_wav, path_ogg, loop=True):
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', path_wav, '-c:a', 'libvorbis', '-q:a', '5', path_ogg], check=True)
    os.remove(path_wav)

# ------------------------------------------------------------------ effects
def env(n, a=0.003, curve=2.0):
    t = np.arange(n) / n; e = (1 - t) ** curve
    na = int(a * R)
    if na: e[:na] *= np.linspace(0, 1, na)
    return e
def sweep(f0, f1, dur, kind='sin'):
    n = int(dur * R); f = np.geomspace(f0, f1, n); ph = np.cumsum(f) / R
    if kind == 'sq': return np.tanh(np.sin(2 * np.pi * ph) * 4)
    if kind == 'saw': return 2 * (ph % 1) - 1
    return np.sin(2 * np.pi * ph)
def noise(n, smooth=1):
    x = rng.uniform(-1, 1, n)
    if smooth > 1: x = np.convolve(x, np.ones(smooth) / smooth, 'same'); x /= np.abs(x).max() + 1e-9
    return x
def lowpass(x, k): return np.convolve(x, np.ones(k) / k, 'same')

def effects():
    S = {}
    n = int(.18 * R); S['laser'] = (sweep(2400, 380, .18, 'sq') * 0.5 + sweep(1200, 190, .18) * 0.5) * env(n, curve=1.4) * .7
    n = int(.22 * R); S['elaser'] = (sweep(900, 160, .22, 'saw') * .6 + noise(n, 3) * .2) * env(n) * .7
    n = int(.12 * R); S['mlaser'] = (sweep(3000, 900, .12, 'sq') * .5 + sweep(1500, 600, .12) * .5) * env(n, curve=1) * .7
    n = int(1.6 * R); b = lowpass(noise(n), 30) * 3; S['boom'] = np.tanh(b * env(n, curve=2.2) * 3) * .9
    n = int(3.0 * R); b = lowpass(noise(n), 60) * 4; S['bigboom'] = np.tanh(b * env(n, curve=1.6) * 3) * .95
    n = int(.1 * R); S['hit'] = noise(n, 4) * env(n) * .7
    n = int(.35 * R); S['hurt'] = (noise(n, 6) * .6 + sweep(220, 70, .35, 'saw') * .5) * env(n) * .8
    n = int(.8 * R); S['missile'] = (lowpass(noise(n), 8) * 2 * .6 + sweep(300, 900, .8, 'saw') * .3) * env(n, a=.05, curve=1) * .7
    n = int(.6 * R); t = np.arange(n) / R
    S['ecm'] = np.tanh(np.sin(2 * np.pi * (600 + 300 * np.sin(2 * np.pi * 18 * t)) * t) * 3) * env(n, curve=1) * .5
    n = int(.8 * R); t = np.arange(n) / R
    S['alarm'] = np.sin(2 * np.pi * np.where((t * 5).astype(int) % 2, 880, 660) * t) * .45 * env(n, curve=.3)
    n = int(.07 * R); t = np.arange(n) / R; S['beep'] = np.sin(2 * np.pi * 1320 * t) * .4 * env(n, curve=.5)
    n = int(.05 * R); t = np.arange(n) / R; S['click'] = np.sin(2 * np.pi * 900 * t) * .3 * env(n, curve=2)
    n = int(.25 * R); S['scoop'] = sweep(300, 1600, .25) * env(n, curve=.7) * .5
    n = int(1.2 * R); S['jump'] = (sweep(60, 900, 1.2, 'saw') * .5 + lowpass(noise(n), 10) * 2 * .3) * env(n, a=.3, curve=1) * .7
    n = int(2.0 * R); S['gate'] = (sweep(50, 2500, 2.0, 'saw') * .45 + lowpass(noise(n), 6) * 2 * .35) * env(n, a=.5, curve=.9) * .75
    n = int(.015 * R); t = np.arange(n) / R; S['type'] = np.sin(2 * np.pi * 2400 * t) * .25
    n = int(3.0 * R); t = np.arange(n) / R
    S['charge'] = sweep(80, 600, 3.0, 'saw') * np.minimum(1, t / 2.8) * .35 + lowpass(noise(n), 20) * .2 * np.minimum(1, t / 3)
    n = int(1.5 * R); S['cruise'] = (lowpass(noise(n), 4) * 2 * .5 + sweep(600, 120, 1.5) * .4) * env(n, a=.02, curve=1.5) * .8
    n = int(.4 * R); S['dock'] = (lowpass(noise(n), 40) * 6 * env(n, curve=4) + sweep(120, 60, .4) * env(n, curve=2)) * .7
    n = int(.5 * R); t = np.arange(n) / R
    S['cash'] = (np.sin(2 * np.pi * 1760 * t) * np.exp(-t * 10) + np.sin(2 * np.pi * 2637 * t) * np.exp(-np.maximum(0, t - .08) * 10) * (t > .08)) * .4
    n = int(.4 * R); S['error'] = np.tanh(np.sin(2 * np.pi * 140 * np.arange(n) / R) * 4) * env(n, curve=.6) * .35
    # loops (seamless)
    n = int(2.0 * R); t = np.arange(n) / R
    hum = (np.sin(2 * np.pi * 55 * t) * .5 + np.sin(2 * np.pi * 110 * t) * .25 + np.sin(2 * np.pi * 82.5 * t) * .15)
    S['engine'] = (hum + np.convolve(np.concatenate([noise(n), noise(n)[:300]]), np.ones(300) / 300, 'valid')[:n] * 3 * .3) * .5
    S['tractor'] = np.sin(2 * np.pi * (300 + 20 * np.sin(2 * np.pi * 4 * t)) * t) * .25
    S['lane'] = lowpass(np.concatenate([noise(n), noise(n)[:200]]), 200)[:n] * 8 * .5 + np.sin(2 * np.pi * 70 * t) * .3
    # ---- PC Edition V1.1: more and richer sounds
    def fmtone(f, ratio, idx, dur, dec):
        n = int(dur * R); t = np.arange(n) / R
        return np.sin(2 * np.pi * f * t + idx * np.exp(-t / dec) * np.sin(2 * np.pi * f * ratio * t))
    n = int(.25 * R); t = np.arange(n) / R
    S['laser'] = (sweep(2600, 420, .25, 'sq') * .35 + sweep(1300, 200, .25) * .45 + lowpass(noise(n), 3) * .15) * env(n, curve=1.6) * .8
    n = int(.4 * R); t = np.arange(n) / R
    S['shield_hit'] = (sweep(900, 300, .4) * .4 + np.sin(2 * np.pi * 120 * t) * .3 + noise(n, 3) * .25) * env(n, curve=2) * .8
    n = int(.7 * R); t = np.arange(n) / R
    S['hull_hit'] = (fmtone(180, 1.41, 6, .7, .15) * .5 + lowpass(noise(n), 6) * 2 * .4) * env(n, curve=2.5) * .9
    n = int(2.4 * R); t = np.arange(n) / R
    low = np.sin(2 * np.pi * np.cumsum(40 + 60 * np.exp(-t / .2)) / R) * np.exp(-t / .5)
    crack = lowpass(noise(n), 12) * 3 * np.exp(-t / .9) * (0.6 + 0.4 * (noise(n) > 0.96))
    S['boom'] = np.tanh((low * .9 + crack * .6) * 1.6) * .9
    n = int(4.0 * R); t = np.arange(n) / R
    low = np.sin(2 * np.pi * np.cumsum(30 + 50 * np.exp(-t / .3)) / R) * np.exp(-t / 1.0)
    S['bigboom'] = np.tanh((low + lowpass(noise(n), 30) * 4 * np.exp(-t / 1.4)) * 1.5) * .95
    n = int(.5 * R); t = np.arange(n) / R
    S['lock'] = np.sin(2 * np.pi * 1760 * t) * ((t * 12).astype(int) % 2) * .35 * env(n, curve=.4)
    n = int(1.0 * R); t = np.arange(n) / R
    S['warn_shield'] = np.sin(2 * np.pi * (700 + 200 * ((t * 4).astype(int) % 2)) * t) * .3 * env(n, curve=.3)
    S['warn_hull'] = np.tanh(np.sin(2 * np.pi * (440 + 440 * ((t * 6).astype(int) % 2)) * t) * 3) * .3 * env(n, curve=.3)
    n = int(.35 * R); t = np.arange(n) / R
    S['radio'] = (lowpass(noise(n), 2) * .4 * np.exp(-t / .08) + np.sin(2 * np.pi * 1200 * t) * .25 * (t > .12) * np.exp(-(t - .12) / .1))
    n = int(4.0 * R); t = np.arange(n) / R
    S['launch'] = (sweep(60, 500, 4.0, 'saw') * .3 + lowpass(noise(n), 5) * 2.5 * .4) * np.minimum(1, t / 1.5) * np.exp(-np.maximum(0, t - 3) / .5) * .8
    S['reentry'] = lowpass(noise(n), 30) * 5 * .6 * np.sin(np.pi * t / 4.0) ** .7 + np.sin(2 * np.pi * 45 * t) * .3 * np.sin(np.pi * t / 4.0)
    n = int(.8 * R); t = np.arange(n) / R
    S['clamp'] = (fmtone(90, 1.5, 4, .8, .08) * .7 + lowpass(noise(n), 20) * 4 * np.exp(-t / .05)) * env(n, curve=3) * .9
    n = int(.9 * R); t = np.arange(n) / R
    S['door'] = (lowpass(noise(n), 10) * 3 * np.sin(np.pi * t / .9) * .5 + sweep(200, 90, .9) * .2 * np.sin(np.pi * t / .9))
    n = int(.6 * R); t = np.arange(n) / R
    S['whoosh'] = lowpass(noise(n), 8) * 3 * np.sin(np.pi * t / .6) ** 2 * .5
    n = int(.04 * R); t = np.arange(n) / R
    S['hover'] = np.sin(2 * np.pi * 2200 * t) * .12 * env(n, curve=2)
    # loops for the station rooms and flying
    n = int(4.0 * R); t = np.arange(n) / R
    def loopnoise(k):
        x = lowpass(np.concatenate([noise(n), noise(n)[:k]]), k)[:n]
        return x / (np.abs(x).max() + 1e-9)
    S['amb_hangar'] = loopnoise(80) * .35 + np.sin(2 * np.pi * 60 * t) * .12 + np.sin(2 * np.pi * 120 * t) * .05
    murmur = loopnoise(25) * (0.7 + 0.3 * np.sin(2 * np.pi * 0.5 * t))
    clinks = np.zeros(n)
    rr = np.random.default_rng(9)
    for k in range(10):
        i = rr.integers(0, n - 4000); f = rr.uniform(2500, 4200)
        clinks[i:i + 4000] += np.sin(2 * np.pi * f * np.arange(4000) / R) * np.exp(-np.arange(4000) / 600) * .25
    S['amb_bar'] = murmur * .35 + clinks
    S['amb_market'] = loopnoise(40) * .3 + np.sin(2 * np.pi * 900 * t) * .08 * ((t * 1.5 % 2) < .15)
    S['afterburn'] = loopnoise(6) * .45 + np.sin(2 * np.pi * 80 * t) * .2
    S['cruise_loop'] = loopnoise(3) * .3 + np.sin(2 * np.pi * 110 * t) * .15 + np.sin(2 * np.pi * 165 * t) * .08
    return S

def main():
    md = os.path.join(ROOT, 'audio', 'music'); sd = os.path.join(ROOT, 'audio', 'sfx')
    os.makedirs(md, exist_ok=True); os.makedirs(sd, exist_ok=True)
    # (the music is made by make_music_fm.py)
    x = reverb(ambience(), 3.0, 0.4)
    p = os.path.join(md, 'space.wav'); save_wav(p, x / np.abs(x).max() * .6); ogg(p, p[:-4] + '.ogg')
    for k, v in effects().items():
        save_wav(os.path.join(sd, k + '.wav'), v)
    print('sfx', len(effects()))

if __name__ == '__main__':
    main()
