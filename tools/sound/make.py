"""Synthesises every sound and piece of music in the game into audio/*.wav.

Nothing is sampled: it is all oscillators and noise, so there are no licences
to track. Needs numpy.  Run from the repository root:  python3 tools/sound/make.py
"""
import pathlib
import wave

import numpy as np

RATE = 22050
OUT = pathlib.Path(__file__).resolve().parents[2] / "audio"
rng = np.random.default_rng(5)


def t(seconds):
    return np.arange(int(seconds * RATE)) / RATE


def sweep(f0, f1, seconds, shape="square", duty=0.5):
    """An oscillator gliding from f0 to f1 (exponentially)."""
    n = int(seconds * RATE)
    freq = f0 * (f1 / f0) ** (np.arange(n) / max(n - 1, 1))
    phase = np.cumsum(freq) / RATE % 1.0
    if shape == "square":
        return np.where(phase < duty, 1.0, -1.0)
    if shape == "saw":
        return 2.0 * phase - 1.0
    if shape == "tri":
        return 4.0 * np.abs(phase - 0.5) - 1.0
    return np.sin(2 * np.pi * phase)


def noise(seconds):
    return rng.uniform(-1, 1, int(seconds * RATE))


def low(x, cutoff, poles=1):
    """One-pole low pass, applied `poles` times. cutoff may be an array."""
    a = np.broadcast_to(1 - np.exp(-2 * np.pi * np.asarray(cutoff, float) / RATE), x.shape)
    for _ in range(poles):
        out = np.empty_like(x)
        y = 0.0
        for i, (v, k) in enumerate(zip(x.tolist(), a.tolist())):
            y += k * (v - y)
            out[i] = y
        x = out
    return x


def high(x, cutoff):
    return x - low(x, cutoff)


def env(x, attack=0.002, decay=4.0, release=0.01):
    """Quick attack, exponential fall (decay = how many e-folds over the sound)."""
    n = len(x)
    e = np.exp(-decay * np.arange(n) / n)
    a = min(int(attack * RATE), n)
    r = min(int(release * RATE), n)
    e[:a] *= np.linspace(0, 1, a)
    e[n - r:] *= np.linspace(1, 0, r)
    return x * e


def crush(x, bits=6, hold=2):
    """The crunch: fewer levels and a lower sample rate."""
    held = np.repeat(x[::hold], hold)[: len(x)]
    levels = 2 ** (bits - 1)
    return np.round(held * levels) / levels


def mix(*parts):
    """Parts are arrays or (start seconds, array)."""
    parts = [p if isinstance(p, tuple) else (0.0, p) for p in parts]
    n = max(int(at * RATE) + len(x) for at, x in parts)
    out = np.zeros(n)
    for at, x in parts:
        i = int(at * RATE)
        out[i:i + len(x)] += x
    return out


def save(name, x, peak=0.85):
    x = x / max(np.abs(x).max(), 1e-9) * peak
    with wave.open(str(OUT / (name + ".wav")), "wb") as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((x * 32767).astype("<i2").tobytes())


def blip(freq, seconds=0.07, shape="square"):
    return env(sweep(freq, freq, seconds, shape), decay=2.0)


def effects():
    save("gun", crush(env(mix(0.7 * sweep(1500, 180, 0.11, duty=0.25), 0.5 * high(noise(0.05), 2500)), decay=4), 6, 2), 0.7)
    save("enemy_gun", crush(env(sweep(620, 110, 0.16, "saw"), decay=3.5), 5, 3), 0.6)
    save("missile", crush(mix(env(low(noise(0.7), np.linspace(400, 5000, int(0.7 * RATE))), 0.05, 2.5),
                              0.25 * env(sweep(120, 700, 0.5, "saw"), 0.02, 3)), 7, 2))
    save("spark", crush(env(mix(high(noise(0.06), 1500), 0.4 * sweep(2400, 900, 0.06)), decay=5), 5, 2), 0.5)
    save("blast", crush(mix(env(low(noise(0.5), 1800, 2), decay=5) * 3, env(sweep(160, 40, 0.3, "sine"), decay=3)), 6, 3))
    rumble = env(low(noise(1.6), np.linspace(3000, 150, int(1.6 * RATE)), 2), 0.004, 4) * 3
    crackle = env(noise(1.0) * (rng.random(int(1.0 * RATE)) > 0.985), decay=3)
    save("boom", crush(mix(rumble, (0.05, crackle), env(sweep(110, 28, 0.9, "sine"), decay=3)), 6, 3), 0.95)
    save("shield_hit", crush(mix(env(sweep(900, 2200, 0.18, "square", 0.5) * (0.5 + 0.5 * sweep(70, 70, 0.18)), decay=3),
                                 0.5 * env(high(noise(0.18), 3000), decay=4)), 6, 2), 0.75)
    clang = sum(env(sweep(f, f * 0.96, 0.4, "square"), decay=d) for f, d in ((173, 6), (261, 8), (419, 10)))
    save("hull_hit", crush(mix(0.35 * clang, env(low(noise(0.3), 2200), decay=6) * 3), 5, 3), 0.95)
    save("shield_down", crush(mix(*[(i * 0.11, blip(f, 0.1)) for i, f in enumerate((880, 660, 440, 220))]), 6, 2), 0.6)
    save("lost", crush(mix(env(low(noise(2.6), np.linspace(5000, 80, int(2.6 * RATE)), 2), 0.004, 3.5) * 3,
                           0.6 * env(sweep(440, 30, 2.2, "saw"), decay=2)), 5, 3), 0.95)
    save("alarm", crush(mix(blip(740, 0.16), (0.2, blip(554, 0.16))), 7, 1), 0.45)
    save("warning", crush(mix(*[(i * 0.22, env(sweep(330, 620, 0.17, "square", 0.3), decay=1)) for i in range(3)]), 6, 2), 0.55)
    save("click", crush(env(sweep(1100, 700, 0.035), decay=3), 6, 2), 0.35)
    save("arm", crush(mix(blip(330), (0.07, blip(495)), (0.14, blip(660, 0.14))), 6, 2), 0.5)
    save("disarm", crush(mix(blip(660), (0.07, blip(495)), (0.14, blip(330, 0.14))), 6, 2), 0.45)
    save("target", crush(mix(blip(1320, 0.04), (0.06, blip(1760, 0.05))), 6, 1), 0.35)
    save("cleared", crush(mix(*[(i * 0.09, blip(f, 0.09, "tri")) for i, f in enumerate((523, 659, 784))], (0.27, blip(1047, 0.25, "tri"))), 7, 1), 0.6)
    save("deny", crush(mix(blip(160, 0.14), (0.18, blip(130, 0.22))), 5, 2), 0.55)
    save("bump", crush(mix(env(low(noise(0.35), 600, 2), decay=5) * 4, env(sweep(90, 45, 0.25, "sine"), decay=3)), 6, 3), 0.9)
    clunk = mix(env(sweep(120, 50, 0.18, "square"), decay=4), env(low(noise(0.12), 900), decay=4) * 2)
    save("dock", crush(mix(clunk, (0.28, clunk * 0.7), (0.45, 0.35 * env(high(noise(0.8), 2500), 0.15, 3))), 6, 2), 0.8)
    n = int(1.5 * RATE)
    save("launch", crush(mix(env(low(noise(1.5), np.linspace(150, 3000, n), 2), 0.25, 1.5, 0.5) * 3,
                             0.3 * env(sweep(45, 180, 1.5, "saw"), 0.2, 1.0, 0.5)), 6, 2), 0.8)
    ratchet = env(mix(high(noise(0.04), 1200), 0.6 * sweep(420, 300, 0.04)), decay=3)
    save("repair", crush(mix(*[(i * 0.055, ratchet) for i in range(9)], (0.56, blip(880, 0.12, "tri"))), 6, 2), 0.6)


def loop_noise(seconds, cutoff, poles=2):
    """Filtered noise that joins up with itself."""
    x = noise(seconds)
    return low(np.concatenate([x, x]), cutoff, poles)[len(x):]


def loops():
    # Whole numbers of cycles in two seconds, so the ends meet.
    s = t(2.0)
    hum = (np.sin(2 * np.pi * 55 * s) + 0.5 * np.sin(2 * np.pi * 110.5 * s)
           + 0.22 * (2 * (82.5 * s % 1) - 1) + 0.12 * np.sin(2 * np.pi * 165 * s))
    hum *= 1 + 0.08 * np.sin(2 * np.pi * 7 * s)
    save("engine", hum + loop_noise(2.0, 500) * 1.6, 0.6)
    hiss = loop_noise(2.0, 4500, 1)
    save("drift", (hiss - loop_noise(2.0, 900, 1)) * (1 + 0.15 * np.sin(2 * np.pi * 3 * s)), 0.4)


def note(n):
    """MIDI note number to Hz."""
    return 440.0 * 2 ** ((n - 69) / 12)


class Track:
    """A loop: anything that rings past the end wraps round to the start."""

    def __init__(self, bpm, bars):
        self.beat = 60.0 / bpm
        self.n = int(round(bars * 4 * self.beat * RATE))
        self.dry = np.zeros(self.n)
        self.wet = np.zeros(self.n)

    def add(self, beat, x, gain=1.0, echo=0.0):
        i = (int(beat * self.beat * RATE) + np.arange(len(x))) % self.n
        np.add.at(self.dry, i, x * gain)
        np.add.at(self.wet, i, x * gain * echo)

    def render(self, delay_beats=0.75, feedback=0.45):
        d = int(delay_beats * self.beat * RATE)
        tail = np.zeros(self.n)
        tap = self.wet
        for k in range(1, 6):
            tap = low(np.roll(tap, d), 2500)
            tail += tap * feedback ** (k - 1) * 0.7
        return np.tanh((self.dry + tail) * 1.1)


def pad(notes, seconds, cutoff=900):
    s = t(seconds)
    x = np.zeros_like(s)
    for n in notes:
        for detune in (-0.07, 0.07):
            x += 2 * ((note(n + detune) * s) % 1) - 1
    x = low(x, cutoff * (1 + 0.35 * np.sin(2 * np.pi * s / seconds * 1.0)), 2)
    a = int(min(0.9, seconds / 3) * RATE)
    r = int(min(0.9, seconds / 3) * RATE)
    x[:a] *= np.linspace(0, 1, a)
    x[-r:] *= np.linspace(1, 0, r)
    return x / (len(notes) * 1.4)


def pluck(n, seconds, shape="square", cutoff=2500, decay=5.0, duty=0.25):
    return low(env(sweep(note(n), note(n), seconds, shape, duty), 0.004, decay, 0.02), cutoff)


def kick():
    return env(sweep(140, 42, 0.22, "sine"), decay=4)


def snare():
    return crush(env(mix(high(noise(0.18), 1200), 0.6 * sweep(190, 160, 0.09, "tri")), decay=5), 7, 2)


def hat(length=0.04):
    return env(high(noise(length), 6000), decay=4)


def music_flight():
    """Meridian Combine space: slow, wide and a little lonely."""
    m = Track(76, 16)
    chords = [[57, 60, 64, 71], [53, 57, 60, 64], [48, 55, 59, 64], [55, 59, 62, 64]] * 2
    for i, chord in enumerate(chords):
        at = i * 8
        m.add(at, pad(chord, 8 * m.beat + 0.9, 750), 0.55)
        root = chord[0] - 24 if chord[0] > 50 else chord[0] - 12
        for b in (0, 3.5, 4, 6):
            m.add(at + b, pluck(root, 1.2, "tri", 400, 3.0), 0.55)
        # The arpeggio only joins for the second half of each pair of bars at first.
        for k in range(16):
            if i >= 2 or k >= 8:
                m.add(at + k * 0.5, pluck(chord[(0, 2, 1, 3)[k % 4]] + 12, 0.28, "square", 1800, 5), 0.085, 0.8)
    melody = [(32, 76, 3), (35, 74, 1), (36, 72, 4), (40, 69, 6), (48, 71, 3), (51, 72, 1), (52, 67, 4),
              (56, 71, 2), (58, 74, 2), (60, 76, 4)]
    for at, n, length in melody:
        m.add(at, pluck(n, length * m.beat, "tri", 2200, 2.2), 0.2, 0.9)
    save("music_flight", m.render(), 0.7)


def music_fight():
    m = Track(132, 16)
    roots = [33, 33, 29, 31] * 4
    for bar, root in enumerate(roots):
        at = bar * 4
        for k in range(8):
            n = root + (12 if k in (3, 7) else 0)
            m.add(at + k * 0.5, pluck(n, 0.2, "saw", 700, 3.0), 0.5)
        for k in range(4):
            m.add(at + k, kick(), 0.8)
        for k in (1, 3):
            m.add(at + k, snare(), 0.35, 0.15)
        for k in range(8):
            m.add(at + k * 0.5 + 0.25, hat(), 0.16)
        chord = [root + 24, root + 27 + (1 if root != 33 else 0), root + 31]
        if bar % 2 == 0:
            m.add(at, pad(chord, 8 * m.beat, 1400), 0.3)
        if bar >= 8:
            for k in range(16):
                m.add(at + k * 0.25, pluck(chord[k % 3] + 12, 0.1, "square", 3000, 4), 0.08, 0.5)
    save("music_fight", m.render(0.5, 0.35), 0.75)


def music_hangar():
    """Indoors: warm keys and a soft beat."""
    m = Track(84, 8)
    chords = [[53, 57, 60, 64], [52, 55, 59, 62], [50, 53, 57, 60], [55, 58, 62, 65]]
    for i, chord in enumerate(chords):
        at = i * 8
        for b, g in ((0, 1.0), (2.5, 0.6), (4, 0.8)):
            for n in chord:
                m.add(at + b, pluck(n, 1.6, "tri", 1500, 4.0), 0.14 * g, 0.4)
        for b in (0, 1.5, 4, 5.5, 6):
            m.add(at + b, pluck(chord[0] - 12, 0.6, "sine", 800, 3.0), 0.4)
        for b in (0, 4):
            m.add(at + b, kick(), 0.35)
        for b in (2, 6):
            m.add(at + b, snare(), 0.1, 0.3)
        for k in range(16):
            m.add(at + k * 0.5, hat(0.025), 0.05 if k % 2 else 0.09)
    save("music_hangar", m.render(), 0.6)


def mining():
    """Made after everything else, so the noise in the older files stays as it was."""
    s = t(2.0)
    buzz = 0.5 * np.sign(np.sin(2 * np.pi * 110 * s)) + 0.35 * np.sin(2 * np.pi * 331 * s)
    buzz = buzz * (0.75 + 0.25 * np.sin(2 * np.pi * 14 * s))
    save("laser", crush(low(np.concatenate([buzz, buzz]), 1600)[len(buzz):] + 0.18 * loop_noise(2.0, 3000, 1)[: len(buzz)], 6, 2), 0.6)
    save("scan", crush(mix(*[(i * 0.16, env(sweep(420, 1680, 0.22, "tri"), decay=3)) for i in range(3)]), 7, 1), 0.55)
    save("scoop", crush(mix(blip(392, 0.06, "tri"), (0.05, blip(784, 0.09, "tri"))), 7, 1), 0.5)


if __name__ == "__main__":
    OUT.mkdir(exist_ok=True)
    effects()
    loops()
    music_flight()
    music_fight()
    music_hangar()
    mining()
    total = sum(p.stat().st_size for p in OUT.glob("*.wav"))
    print("%d files, %.1f MB" % (len(list(OUT.glob("*.wav"))), total / 1e6))
