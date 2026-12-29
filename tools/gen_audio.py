"""Generates all LUMEN audio assets with pure Python (no dependencies).

Usage: python tools/gen_audio.py
Outputs 16-bit mono WAVs into assets/audio/.
"""
import math
import os
import random
import struct
import wave

SR = 22050
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "audio")
os.makedirs(OUT, exist_ok=True)
TAU = math.tau


def write_wav(name, samples, peak=0.9):
    m = max(1e-9, max(abs(s) for s in samples))
    scale = peak / m if m > peak else 1.0
    frames = bytearray()
    for s in samples:
        v = int(max(-1.0, min(1.0, s * scale)) * 32767)
        frames += struct.pack("<h", v)
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(bytes(frames))
    print(f"  {name}.wav  {len(samples) / SR:.2f}s")


def env_decay(t, rate):
    return math.exp(-rate * t)


def sweep(t, f0, f1, dur, rate=5.0):
    f = f1 + (f0 - f1) * math.exp(-rate * t / max(dur, 1e-6))
    return math.sin(TAU * f * t)


def make_sfx():
    rng = random.Random(7)

    # --- shoot: quick downward laser chirp
    n = int(0.10 * SR)
    s = []
    phase = 0.0
    for i in range(n):
        t = i / SR
        f = 1050 * math.exp(-t * 16) + 260
        phase += TAU * f / SR
        v = math.sin(phase) * 0.7 + math.sin(phase * 2.0) * 0.2 + math.sin(phase * 0.5) * 0.25
        s.append(v * env_decay(t, 26) * 0.6)
    write_wav("shoot", s, 0.75)

    # --- hit: small click
    n = int(0.055 * SR)
    s = []
    for i in range(n):
        t = i / SR
        noise = rng.uniform(-1, 1) * env_decay(t, 70)
        tone = math.sin(TAU * 190 * t) * env_decay(t, 40) * 0.7
        s.append(noise * 0.55 + tone)
    write_wav("hit", s, 0.7)

    # --- kill: soft thump + noise burst
    n = int(0.24 * SR)
    s = []
    phase = 0.0
    for i in range(n):
        t = i / SR
        f = 240 * math.exp(-t * 11) + 48
        phase += TAU * f / SR
        noise = rng.uniform(-1, 1) * env_decay(t, 22)
        s.append(math.sin(phase) * env_decay(t, 13) * 0.8 + noise * 0.35)
    write_wav("kill", s, 0.8)

    # --- pickup blips
    for idx, (f0, f1, dur) in enumerate([(1250, 1850, 0.085), (1550, 2250, 0.09), (1900, 2600, 0.07)]):
        n = int(dur * SR)
        s = []
        ph = 0.0
        for i in range(n):
            t = i / SR
            u = t / dur
            f = f0 + (f1 - f0) * u
            ph += TAU * f / SR
            v = math.sin(ph) + 0.3 * math.sin(ph * 2.0)
            s.append(v * math.sin(math.pi * min(1.0, u * 4.0) * 0.5) * env_decay(t, 22))
        write_wav(f"pickup{idx}", s, 0.65)

    # --- level up: ascending bell arpeggio
    n = int(0.9 * SR)
    s = [0.0] * n
    notes = [(523.25, 0.0), (659.25, 0.075), (783.99, 0.15), (1046.5, 0.225), (1318.5, 0.32)]
    for f, off in notes:
        start = int(off * SR)
        for i in range(start, n):
            t = (i - start) / SR
            v = (math.sin(TAU * f * t) + 0.35 * math.sin(TAU * f * 2.01 * t) + 0.12 * math.sin(TAU * f * 3.02 * t))
            s[i] += v * env_decay(t, 4.5) * 0.28
    write_wav("levelup", s, 0.85)

    # --- upgrade select: rising shimmer
    n = int(0.5 * SR)
    s = []
    ph1 = 0.0
    ph2 = 0.0
    for i in range(n):
        t = i / SR
        f1 = 440 + 500 * (t / 0.5) ** 1.4
        f2 = f1 * 1.5
        ph1 += TAU * f1 / SR
        ph2 += TAU * f2 / SR
        v = math.sin(ph1) * 0.5 + math.sin(ph2) * 0.35 + math.sin(TAU * 1320 * t) * 0.15
        s.append(v * math.sin(math.pi * min(1.0, t / 0.5)) ** 0.7)
    write_wav("upgrade", s, 0.75)

    # --- hurt: rough low growl
    n = int(0.36 * SR)
    s = []
    ph = 0.0
    for i in range(n):
        t = i / SR
        f = 210 * math.exp(-t * 6.5) + 48
        ph += TAU * f / SR
        saw = ((ph / TAU) % 1.0) * 2.0 - 1.0
        v = saw * 0.55 + math.sin(ph * 0.5) * 0.4 + rng.uniform(-1, 1) * env_decay(t, 28) * 0.3
        s.append(v * env_decay(t, 5.5))
    write_wav("hurt", s, 0.85)

    # --- pulse: bass drop + rushing whoosh + sparkle
    n = int(0.65 * SR)
    s = [0.0] * n
    kiss_phase = 0.0
    for i in range(n):
        t = i / SR
        f = 115 * math.exp(-t * 6.5) + 38
        kiss_phase += TAU * f / SR
        whoosh = rng.uniform(-1, 1) * math.sin(math.pi * min(1.0, t / 0.65)) ** 2 * 0.22
        shim = math.sin(TAU * (1500 - 500 * t) * t) * env_decay(t, 12) * 0.12
        s[i] = math.sin(kiss_phase) * env_decay(t, 5.0) * 0.85 + whoosh + shim
    write_wav("pulse", s, 0.95)

    # --- dash: airy swish
    n = int(0.26 * SR)
    s = []
    lp = 0.0
    for i in range(n):
        t = i / SR
        raw = rng.uniform(-1, 1)
        cutoff = 0.08 + 0.5 * math.sin(math.pi * min(1.0, t / 0.26)) ** 2
        lp += (raw - lp) * cutoff
        s.append(lp * math.sin(math.pi * min(1.0, t / 0.26)) ** 1.4)
    write_wav("dash", s, 0.7)

    # --- boss arrival horn
    n = int(1.5 * SR)
    s = []
    ph1 = 0.0
    ph2 = 0.0
    for i in range(n):
        t = i / SR
        vib = 1.0 + 0.012 * math.sin(TAU * 5.2 * t)
        ph1 += TAU * 55 * vib / SR
        ph2 += TAU * 82.4 * vib / SR
        v = math.sin(ph1) * 0.5 + math.sin(ph2) * 0.35 + (((ph1 / TAU) % 1.0) * 2 - 1) * 0.3
        e = min(1.0, t / 0.06) * math.exp(-max(0.0, t - 0.7) * 3.2)
        s.append(v * e)
    write_wav("boss", s, 0.9)

    # --- game over: falling minor phrase
    n = int(1.8 * SR)
    s = [0.0] * n
    notes = [(392.0, 0.0), (311.13, 0.22), (261.63, 0.44), (196.0, 0.7), (130.81, 1.0)]
    for f, off in notes:
        start = int(off * SR)
        for i in range(start, n):
            t = (i - start) / SR
            v = math.sin(TAU * f * t) * 0.5 + 0.25 * math.sin(TAU * f * 2 * t) + 0.15 * (((TAU * f * t / TAU) % 1.0) * 2 - 1)
            s[i] += v * env_decay(t, 2.6) * 0.3
    write_wav("gameover", s, 0.85)

    # --- ui click
    n = int(0.055 * SR)
    s = []
    for i in range(n):
        t = i / SR
        s.append(math.sin(TAU * 880 * t) * env_decay(t, 55) + math.sin(TAU * 1760 * t) * env_decay(t, 80) * 0.3)
    write_wav("click", s, 0.6)

    # --- halo orb tick
    n = int(0.08 * SR)
    s = []
    ph = 0.0
    for i in range(n):
        t = i / SR
        f = 1400 - 900 * (t / 0.08)
        ph += TAU * f / SR
        s.append(math.sin(ph) * env_decay(t, 38))
    write_wav("orb", s, 0.55)


def make_music():
    """19.2s looping synthwave bed: 8 bars at 100 BPM. Tails wrap seamlessly."""
    bpm = 100.0
    beat = 60.0 / bpm
    bar = beat * 4.0
    bars = 8
    total = bar * bars
    n = int(round(total * SR))
    rng = random.Random(21)
    buf = [0.0] * n

    def add(t, v):
        idx = int(t * SR) % n
        buf[idx] += v

    # Progression: Am  F  C  G | Am  F  C  G
    chords = [
        (110.00, [220.00, 261.63, 329.63]),
        (87.31, [174.61, 220.00, 261.63]),
        (130.81, [196.00, 261.63, 329.63]),
        (98.00, [196.00, 246.94, 293.66]),
        (110.00, [220.00, 261.63, 329.63]),
        (87.31, [174.61, 220.00, 261.63]),
        (130.81, [196.00, 261.63, 329.63]),
        (98.00, [196.00, 246.94, 293.66]),
    ]

    # --- warm detuned pad per bar
    for b, (root, notes) in enumerate(chords):
        t0 = b * bar
        dur = bar + 0.55
        steps = int(dur * SR)
        for i in range(steps):
            t = i / SR
            atk = min(1.0, t / 0.28)
            rel = 1.0 if t < bar else max(0.0, 1.0 - (t - bar) / 0.55)
            e = atk * rel * 0.55
            lfo = 0.8 + 0.2 * math.sin(TAU * 0.42 * (t0 + t))
            v = 0.0
            for f in notes:
                ph = TAU * (f * 0.9975) * t
                ph2 = TAU * (f * 1.0025) * t
                v += math.sin(ph) + math.sin(ph2) + 0.22 * math.sin(2 * ph) + 0.12 * math.sin(3 * ph)
            add(t0 + t, v / len(notes) * e * lfo * 0.085)

    # --- bass: eighth-note pulse
    for b, (root, notes) in enumerate(chords):
        for step in range(8):
            t0 = b * bar + step * beat * 0.5
            f = root
            dur = 0.27
            for i in range(int(dur * SR)):
                t = i / SR
                e = min(1.0, t / 0.008) * env_decay(t, 7.5)
                ph = TAU * f * t
                v = math.sin(ph) + 0.42 * math.sin(2 * ph) + 0.18 * math.sin(3 * ph) + 0.2 * (((ph / TAU) % 1.0) * 2 - 1)
                accent = 1.0 if step in (0, 3, 6) else 0.72
                add(t0 + t, v * e * 0.115 * accent)

    # --- drums
    for b in range(bars):
        for k in range(4):
            t0 = b * bar + k * beat
            # kick
            for i in range(int(0.3 * SR)):
                t = i / SR
                f = 46 + 95 * math.exp(-t * 38)
                add(t0 + t, math.sin(TAU * (46 * t + (95 / 38) * (1 - math.exp(-38 * t)))) * env_decay(t, 13) * 0.24)
            # clap/snare on 2 & 4
            if k in (1, 3):
                for i in range(int(0.16 * SR)):
                    t = i / SR
                    nz = rng.uniform(-1, 1)
                    add(t0 + t, (nz * 0.65 + math.sin(TAU * 185 * t) * 0.35) * env_decay(t, 24) * 0.085)
            # hats on offbeat eighths
            for hk in (0.5,):
                th = t0 + beat * hk
                for i in range(int(0.045 * SR)):
                    t = i / SR
                    nz = rng.uniform(-1, 1)
                    add(th + t, nz * env_decay(t, 85) * 0.04)
        # open-ish hat on the last eighth for lift
        t0 = b * bar + beat * 3.5
        for i in range(int(0.1 * SR)):
            t = i / SR
            add(t0 + t, rng.uniform(-1, 1) * env_decay(t, 32) * 0.035)

    # --- shimmering 16th-note arpeggio with dotted-eighth echo
    patterns = [
        [0, 2, 1, 2, 3, 2, 1, 2, 0, 2, 1, 2, 4, 3, 2, 1],
        [0, 1, 2, 1, 3, 2, 1, 2, 0, 1, 2, 3, 4, 3, 2, 1],
    ]
    for b, (root, notes) in enumerate(chords):
        tones = [notes[0] * 2, notes[1] * 2, notes[2] * 2, notes[0] * 4, notes[2] * 4]
        pat = patterns[b % 2]
        for step in range(16):
            f = tones[pat[step] % len(tones)]
            t0 = b * bar + step * beat * 0.25
            dur = 0.36
            for i in range(int(dur * SR)):
                t = i / SR
                e = min(1.0, t / 0.004) * env_decay(t, 11.5)
                ph = TAU * f * t
                v = math.sin(ph) + 0.3 * math.sin(2 * ph)
                add(t0 + t, v * e * 0.042)

    # normalize with soft clipping
    m = max(abs(x) for x in buf)
    g = 0.82 / m
    for i in range(n):
        x = buf[i] * g
        buf[i] = math.tanh(x * 1.15) / math.tanh(1.15) * 0.85
    write_wav("music", buf, 0.88)


if __name__ == "__main__":
    print("Generating SFX...")
    make_sfx()
    print("Generating music loop...")
    make_music()
    print("Done.")
