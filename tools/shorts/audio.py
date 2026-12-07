"""Generated sound for shorts: music bed, SFX, engine ambience, mix. All at SR (Kokoro's rate)."""
import numpy as np
from scipy.signal import butter, sosfilt

SR = 24000
rng = np.random.default_rng(11)


def n(sec):
    return max(1, int(SR * sec))


def filt(x, lo=None, hi=None, order=2):
    if lo and hi:
        sos = butter(order, [lo, hi], btype="band", fs=SR, output="sos")
    elif hi:
        sos = butter(order, hi, btype="low", fs=SR, output="sos")
    else:
        sos = butter(order, lo, btype="high", fs=SR, output="sos")
    return sosfilt(sos, x)


def env(k, a=0.01, r=0.2, hold=0.0):
    t = np.arange(k) / SR
    e = np.minimum(1, t / max(a, 1e-4))
    e *= np.where(t < a + hold, 1, np.exp(-(t - a - hold) / max(r, 1e-4)))
    return e


def norm(x, peak=1.0):
    return x / (np.max(np.abs(x)) + 1e-9) * peak


def hz(note):
    return 440.0 * 2 ** ((note - 69) / 12)


# ---------------------------------------------------------------- SFX
def whoosh(dur=0.42):
    k = n(dur)
    t = np.linspace(0, 1, k)
    x = rng.uniform(-1, 1, k)
    parts = []
    seg = k // 6
    for i in range(6):  # stepped band sweep, crossfaded
        c = 500 + 2600 * np.sin(np.pi * (i + 0.5) / 6)
        parts.append(filt(x, c * 0.6, min(c * 1.6, SR / 2 - 100)))
    y = np.zeros(k)
    for i, p in enumerate(parts):
        w = np.clip(1 - np.abs(np.arange(k) - (i + 0.5) * seg) / (seg * 1.2), 0, 1)
        y += p * w
    return norm(y * np.sin(np.pi * t) ** 1.5, 0.9)


def boom(dur=1.2):
    k = n(dur)
    t = np.arange(k) / SR
    f = 30 + 90 * np.exp(-t * 9)
    y = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 3.2)
    y += filt(rng.uniform(-1, 1, k), hi=900) * np.exp(-t * 18) * 0.8
    return norm(y, 1.0)


def mg(dur=0.6, rate=16):
    k = n(dur)
    y = np.zeros(k)
    shot = filt(rng.uniform(-1, 1, n(0.05)), 200, 3000) * env(n(0.05), 0.001, 0.015)
    shot += np.sin(2 * np.pi * 90 * np.arange(len(shot)) / SR) * env(len(shot), 0.001, 0.02)
    for i in range(int(dur * rate)):
        s = int(i * SR / rate)
        e = min(k, s + len(shot))
        y[s:e] += shot[: e - s] * (0.8 + 0.2 * rng.random())
    return norm(y, 0.9)


def ding(dur=1.6):
    k = n(dur)
    t = np.arange(k) / SR
    y = sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t * d) for f, a, d in
            [(1568, 1, 2.2), (2352, 0.5, 3), (3136, 0.3, 4.5), (4704, 0.15, 6)])
    return norm(y * env(k, 0.002, 9), 0.8)


def riser(dur=1.6):
    k = n(dur)
    t = np.arange(k) / SR
    f = 120 * 2 ** (3 * t / dur)
    y = np.sin(2 * np.pi * np.cumsum(f) / SR) * 0.4
    y += filt(rng.uniform(-1, 1, k), 2000, 7000) * 0.5
    return norm(y * (t / dur) ** 2, 0.8)


def tick():
    k = n(0.04)
    return norm(filt(rng.uniform(-1, 1, k), 1500, 6000) * env(k, 0.0005, 0.008), 0.7)


def thud():
    k = n(0.35)
    t = np.arange(k) / SR
    return norm(np.sin(2 * np.pi * (50 + 60 * np.exp(-t * 30)) * t) * np.exp(-t * 12), 1.0)


def engine(dur, base=86.0, wub=1.7):
    """Prop drone: rough saw at base Hz, slow beat between two engines."""
    k = n(dur)
    t = np.arange(k) / SR
    ph1 = np.cumsum(np.full(k, base)) / SR
    ph2 = np.cumsum(np.full(k, base + wub)) / SR
    y = (2 * (ph1 % 1) - 1) + (2 * (ph2 % 1) - 1)
    y = filt(y, hi=420) + filt(rng.uniform(-1, 1, k), 80, 300) * 0.4
    return norm(y, 1.0)


def alarm(dur=1.8, rate=3.0):
    """Two-tone bunker klaxon: square-ish pulses, low-passed so it sits under the voice."""
    k = n(dur)
    t = np.arange(k) / SR
    f = np.where((t * rate) % 1 < 0.5, 620.0, 830.0)
    y = np.tanh(3 * np.sin(2 * np.pi * np.cumsum(f) / SR))
    y = filt(y, hi=2400) * np.minimum(1, (dur - t) / 0.3)
    return norm(y, 0.55)


SFX = {"alarm": alarm, "whoosh": whoosh, "boom": boom, "mg": mg, "ding": ding, "riser": riser, "tick": tick, "thud": thud}

# ---------------------------------------------------------------- music
TENSE = [(50, [0, 3, 7]), (46, [0, 4, 7]), (43, [0, 3, 7]), (45, [0, 4, 7])]   # Dm Bb Gm A
WARM = [(46, [0, 4, 7]), (41, [0, 4, 7]), (48, [0, 4, 7]), (50, [0, 3, 7])]    # Bb F C Dm


def pad_chord(root, ivs, k):
    t = np.arange(k) / SR
    y = np.zeros(k)
    for iv in ivs + [12]:
        f = hz(root + 12 + iv)
        for det in (-0.12, 0.0, 0.13):
            ph = (f * (1 + det / 100)) * t + rng.random()
            y += 2 * (ph % 1) - 1
    y = filt(y, hi=1100)
    y += np.sin(2 * np.pi * hz(root - 12) * t) * 2.2  # sub
    return y


def music(total, warm_at=None, bar=4.0):
    k = n(total + bar)
    y = np.zeros(k)
    fade = n(0.6)
    i = 0
    while i * bar < total + bar:
        t0 = i * bar
        prog = WARM if (warm_at is not None and t0 >= warm_at) else TENSE
        root, ivs = prog[i % 4]
        seg = n(bar) + fade
        c = pad_chord(root, ivs, seg)
        w = np.ones(seg)
        w[:fade] = np.linspace(0, 1, fade)
        w[-fade:] = np.linspace(1, 0, fade)
        s = n(t0)
        e = min(k, s + seg)
        y[s:e] += (c * w)[: e - s]
        i += 1
    # slow heartbeat pulse in tense part
    beat = thud() * 0.6 * np.max(np.abs(y))
    t = 0.0
    while t < total:
        if warm_at is None or t < warm_at:
            s = n(t)
            e = min(k, s + len(beat))
            y[s:e] += beat[: e - s]
        t += 60 / 50
    return norm(y[: n(total)], 1.0)


def duck(music_, vo, depth=0.55):
    e = np.abs(vo)
    k = n(0.08)
    e = np.convolve(e, np.ones(k) / k, mode="same")
    g = 1 - depth * np.clip(e / 0.08, 0, 1)
    return music_ * g
