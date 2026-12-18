"""All game audio, from arithmetic. Run: tools/audio/.venv/bin/python tools/audio/synth.py [sfx|music|ambience] [name ...]"""
import subprocess, sys, zlib
from pathlib import Path
import numpy as np

SR = 44100
OUT = Path(__file__).resolve().parents[2] / "audio"
TAU = 2 * np.pi


def rng_for(name): return np.random.default_rng(zlib.crc32(name.encode()))
def secs(n): return np.arange(int(SR * n)) / SR
def env(t, a, d, p=1.0): return np.minimum(1, t / max(a, 1e-4)) * np.exp(-np.maximum(0, t - a) / d) ** p


def fade(x, a=0.003, b=0.02):
    x = x.copy(); n, m = int(SR * a), int(SR * b)
    r = np.linspace(0, 1, n); x[:n] *= r if x.ndim == 1 else r[:, None]
    r = np.linspace(1, 0, m); x[-m:] *= r if x.ndim == 1 else r[:, None]
    return x


def band(x, lo, hi, order=2, wrap=False):
    """Smooth band-pass in the frequency domain. `wrap` keeps loops seamless."""
    n = len(x); pad = 0 if wrap else 4096
    f = np.fft.rfftfreq(n + pad, 1 / SR); f[0] = 1e-3
    g = 1 / np.sqrt(1 + (lo / f) ** (2 * order)) / np.sqrt(1 + (f / hi) ** (2 * order))
    return np.fft.irfft(np.fft.rfft(x, n + pad, axis=0) * (g if x.ndim == 1 else g[:, None]), n + pad, axis=0)[:n]


def sweep_band(noise, f0, f1, width=0.7, curve=1.0):
    """Noise whose colour moves from f0 to f1: crossfaded between fixed bands."""
    n = len(noise); k = 8; pos = np.linspace(0, 1, n) ** curve * (k - 1); out = np.zeros(n)
    for i in range(k):
        c = f0 * (f1 / f0) ** (i / (k - 1))
        out += band(noise, c * (1 - width / 2), c * (1 + width)) * np.clip(1 - np.abs(pos - i), 0, 1)
    return out


def tone(t, f0, f1=None, drop=0.05):
    f = f0 if f1 is None else f1 + (f0 - f1) * np.exp(-t / drop)
    return np.sin(TAU * np.cumsum(np.broadcast_to(f, t.shape)) / SR)


def modal(t, freqs, decays, amps, rng):
    return sum(a * np.sin(TAU * f * t + rng.uniform(0, TAU)) * np.exp(-t / d) for f, d, a in zip(freqs, decays, amps))


def metal(t, base, decay, rng, bright=1.0, n=14):
    r = np.sort(rng.uniform(1, 9.5, n)); r[0] = 1
    return modal(t, base * r, decay / (1 + 0.35 * r), bright ** np.arange(n) / (1 + 0.3 * r), rng)


def bell(t, f, decay, rng):
    r = np.array([0.5, 1, 1.19, 1.5, 2.0, 2.52, 2.66, 3.01, 4.1, 5.4])
    d = np.array([1.3, 1, 0.8, 0.62, 0.55, 0.4, 0.36, 0.3, 0.2, 0.12]) * decay
    a = np.array([0.5, 0.9, 0.55, 0.35, 0.6, 0.25, 0.22, 0.2, 0.14, 0.1])
    x = modal(t, f * r, d, a, rng) + 0.5 * modal(t, f * r * 1.0021, d, a, rng)
    return x * np.minimum(1, t / 0.003)


def mix(*parts):
    n = max(len(p) for p in parts); return sum(np.pad(p, (0, n - len(p))) for p in parts)


def late(x, at): return np.pad(x, (int(at * SR), 0))
def drive(x, k=2.0): return np.tanh(x * k) / np.tanh(k)


def voice(t, f, formants, rng, rough=0.3, breath=0.2, sub=0.0):
    """Throat: a buzzy source through moving formants. `f` is an array of pitch."""
    f = np.broadcast_to(f, t.shape) * (1 + rough * 0.12 * band(rng.normal(size=len(t)), 8, 45) * 6)
    ph = np.cumsum(f) / SR
    src = 2 * (ph % 1) - 1
    if sub: src = src + sub * np.sign(np.sin(np.pi * ph))
    src = src * (1 + rough * np.sin(TAU * 31 * t)) + breath * rng.normal(size=len(t))
    return sum(a * band(src, c / 1.25, c * 1.25) for c, a in formants)


def room(x, rng, size=0.9, mix=0.25, wrap=False):
    """Stereo reverb from a shaped noise tail."""
    t = secs(size * 2.2); x2 = x if x.ndim == 2 else np.stack([x, x], 1); n = len(x2) + (0 if wrap else len(t))
    out = []
    for c in range(2):
        ir = band(rng.normal(size=len(t)), 180, 4200) * np.exp(-t / (size * 0.45)) * np.minimum(1, t / 0.012)
        ir /= np.sqrt((ir ** 2).sum())
        if len(ir) > n: ir = ir[:n]
        out.append(np.fft.irfft(np.fft.rfft(x2[:, c], n) * np.fft.rfft(ir, n), n))
    wet = np.stack(out, 1); dry = np.zeros((n, 2)); dry[:len(x2)] = x2
    return dry * (1 - mix * 0.4) + wet * mix


def save(folder, name, x, peak=0.85, quality=3):
    x = np.asarray(x, float); x = x - x.mean(0); x = x / max(1e-6, np.abs(x).max()) * peak
    p = OUT / folder / f"{name}.ogg"; p.parent.mkdir(parents=True, exist_ok=True)
    ch = 1 if x.ndim == 1 else 2
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "s16le", "-ar", str(SR), "-ac", str(ch), "-i", "-", "-map_metadata", "-1", "-fflags", "+bitexact",
                    "-c:a", "libvorbis", "-q:a", str(quality), str(p)], input=(x * 32767).astype("<i2").tobytes(), check=True)


# ---------------------------------------------------------------- effects

def whoosh(r, d, lo, hi, weight=0.0):
    t = secs(d); p = t / d
    x = sweep_band(r.normal(size=len(t)), lo, hi, 0.8, 1.4) * np.sin(np.pi * p ** 0.7) ** 2.4
    return x / np.abs(x).max() + weight * tone(t, 120, 60, 0.1) * np.sin(np.pi * p) ** 2


def thud(r, d, f, click=0.5, body=1.0):
    t = secs(d)
    return body * tone(t, f * 2.4, f, 0.025) * env(t, 0.001, d * 0.22) + click * band(r.normal(size=len(t)), 500, 3800) * env(t, 0.001, 0.018)


def flesh(r, d, f): # wet, short
    t = secs(d)
    return thud(r, d, f, 0.4) + 0.6 * band(r.normal(size=len(t)), 250, 1300) * env(t, 0.004, 0.05)


def fire(r, d):
    t = secs(d); crack = (r.random(len(t)) < 0.0016) * r.normal(size=len(t)) * 18
    return 0.8 * sweep_band(r.normal(size=len(t)), 250, 1100, 1.0) * env(t, 0.05, d * 0.35) * 3 + band(crack, 900, 6000) * env(t, 0.04, d * 0.5)


def ice(r, d):
    t = secs(d); x = np.zeros(len(t))
    for _ in range(16):
        s = int(r.uniform(0, 0.45) ** 1.5 * len(t)); u = t[:len(t) - s]
        x[s:] += r.uniform(0.3, 1) * np.sin(TAU * r.uniform(1800, 6800) * u) * np.exp(-u / r.uniform(0.03, 0.16))
    return x * 0.35 + band(r.normal(size=len(t)), 3000, 9000) * env(t, 0.01, 0.1)


def spark(r, d):
    t = secs(d); gate = band(r.normal(size=len(t)), 20, 90); gate = np.clip(gate / gate.std(), 0, 3)
    return band(drive(r.normal(size=len(t)) * gate, 2), 700, 9000) * env(t, 0.002, d * 0.3) + 0.5 * tone(t, 900, 70, 0.04) * env(t, 0.001, 0.12)


def shimmer(r, d, root, ratios, rise=False):
    t = secs(d); x = np.zeros(len(t))
    for i, q in enumerate(ratios):
        s = int(i * 0.055 * SR) if rise else 0; u = t[:len(t) - s]
        x[s:] += (np.sin(TAU * root * q * u) + 0.4 * np.sin(TAU * root * q * 2.004 * u)) * env(u, 0.02, d * 0.3)
    return x


CREATURES = { # base pitch, formants, roughness, breath, length
    "wolf": (115, [(420, 1), (1100, .7), (2500, .3)], .5, .25, .75), "rime_wolf": (95, [(380, 1), (1400, .7), (3300, .45)], .5, .4, .85),
    "cinder_hound": (82, [(330, 1), (900, .9), (2100, .3)], .9, .35, .8), "rootbound": (48, [(160, 1), (420, .6), (900, .25)], 1.1, .5, 1.2),
    "brigand": (135, [(620, 1), (1150, .7), (2500, .25)], .25, .15, .5), "drowned": (88, [(350, 1), (800, .7), (1700, .2)], .9, .6, 1.0),
    "spitter": (150, [(300, 1), (950, .9), (1900, .6)], 1.2, .6, .6), "wisp": (520, [(900, 1), (1800, .8), (3600, .5)], .1, .2, .9),
    "scarab": (210, [(1500, 1), (3100, .9), (5200, .6)], 1.4, .7, .5), "reaver": (120, [(560, 1), (1000, .8), (2300, .3)], .5, .25, .55),
    "sentinel": (58, [(220, 1), (640, .8), (1500, .4)], .5, .3, 1.1), "revenant": (98, [(450, 1), (900, .7), (2900, .5)], .6, .7, 1.1),
    "ice_golem": (42, [(150, 1), (500, .7), (2600, .4)], .9, .6, 1.3), "ashen_soldier": (105, [(480, 1), (860, .8), (2000, .3)], .8, .5, .7),
    "magma_brute": (44, [(170, 1), (460, .9), (1100, .4)], 1.0, .5, 1.3), "shardling": (640, [(1400, 1), (2900, .9), (5600, .8)], .3, .3, .5),
    "mirror_knight": (110, [(700, 1), (1900, .7), (4100, .5)], .3, .4, .8), "wyrmlet": (190, [(600, 1), (1500, .9), (3300, .5)], .9, .4, .9),
    "hawk": (1250, [(2400, 1), (3800, .8), (6000, .4)], .35, .3, .55), "spark_post": (300, [(900, 1), (2400, .8), (5000, .5)], 1.4, .8, .5),
    "mending_post": (220, [(500, 1), (1200, .7), (2600, .3)], .1, .4, .8), "old_antler": (70, [(300, 1), (750, .8), (1700, .35)], .7, .5, 1.6),
    "human": (128, [(600, 1), (1100, .7), (2500, .25)], .25, .2, .5),
    "hroda": (52, [(240, 1), (620, .9), (1300, .4)], .9, .35, 2.2), "sallow": (165, [(520, 1), (1250, .9), (2700, .4)], .7, .6, 2.2),
    "azhkarat": (46, [(200, 1), (700, .8), (1900, .5)], .7, .4, 2.4), "jorund": (70, [(380, 1), (760, .9), (1600, .3)], .6, .3, 2.0),
    "vharn": (56, [(260, 1), (800, .9), (2200, .5)], 1.0, .5, 2.4), "osmerath": (62, [(330, 1), (880, .9), (2500, .5)], .4, .6, 2.8),
}


def sfx():
    S = {}
    def add(name, fn, n=1):
        for i in range(n):
            key = f"{name}_{i + 1}"; S[key] = (lambda f=fn, k=key: f(rng_for(k)))
    u = lambda r, a, b: r.uniform(a, b)
    add("swing_light", lambda r: whoosh(r, u(r, .2, .26), 500, 3400), 3)
    add("swing_heavy", lambda r: whoosh(r, u(r, .38, .46), 180, 1700, .5), 3)
    add("hit_light", lambda r: mix(flesh(r, .22, u(r, 85, 115)), .25 * whoosh(r, .1, 1500, 5000)), 4)
    add("hit_heavy", lambda r: drive(flesh(r, .42, u(r, 52, 66)), 2.5) + .12 * metal(secs(.42), 330, .12, r), 3)
    add("hit_crit", lambda r: drive(flesh(r, .5, 60), 3) + .3 * metal(secs(.5), u(r, 900, 1100), .22, r) + .4 * thud(r, .5, 42), 3)
    add("block", lambda r: .7 * metal(secs(.45), u(r, 260, 320), .12, r) + thud(r, .45, 95), 3)
    add("parry", lambda r: room(metal(secs(.8), u(r, 900, 1050), .35, r, 1.02, 18) + .5 * thud(r, .8, 150), r, .8, .3)[:, 0], 2)
    add("guard", lambda r: .5 * metal(secs(.2), 420, .05, r) + .5 * whoosh(r, .2, 400, 1500), 2)
    add("guard_break", lambda r: drive(metal(secs(.8), 170, .25, r) + 1.2 * thud(r, .8, 55), 2))
    add("stagger", lambda r: drive(thud(r, .4, 58), 2) + .3 * whoosh(r, .4, 300, 120), 2)
    add("riposte", lambda r: np.concatenate([.6 * metal(secs(.12), 1300, .1, r), drive(flesh(r, .6, 55), 3) + .3 * metal(secs(.6), 700, .25, r)]))
    add("glint", lambda r: shimmer(r, .5, 2100, [1, 1.5, 2.25]))
    add("dodge", lambda r: mix(whoosh(r, .34, 300, 1200), .35 * late(thud(r, .16, 80, .3), .18)), 3)
    add("jump", lambda r: .6 * whoosh(r, .2, 300, 900) + .3 * thud(r, .2, 110, .2))
    add("land", lambda r: thud(r, .25, 75, .35) + .4 * band(r.normal(size=len(secs(.25))), 200, 1500) * env(secs(.25), .003, .05), 2)
    add("exhausted", lambda r: band(r.normal(size=len(secs(.9))), 500, 2200) * np.sin(np.pi * secs(.9) / .9) ** 2 * (1 + np.sin(TAU * 2.2 * secs(.9))))
    add("charge", lambda r: (lambda t: tone(t, 90 + 260 * t / .9) * (t / .9) ** 2 + .4 * sweep_band(r.normal(size=len(t)), 300, 2600) * (t / .9) ** 2)(secs(.9)))
    add("bow_draw", lambda r: band((r.random(len(secs(.5))) < .004) * r.normal(size=len(secs(.5))) * 10, 300, 2400) * np.linspace(.3, 1, len(secs(.5))))
    add("bow_release", lambda r: modal(secs(.35), np.array([110, 227, 341, 560]), np.array([.09, .06, .05, .03]), np.array([1, .6, .4, .3]), r) + .6 * whoosh(r, .35, 4000, 900), 2)
    add("player_hurt", lambda r: voice(secs(.32), 150 * np.exp(-secs(.32) * 1.6) * u(r, .92, 1.08), [(650, 1), (1150, .7), (2600, .2)], r, .3, .25) * env(secs(.32), .01, .12) * 3 + .5 * flesh(r, .32, 80), 3)
    add("player_death", lambda r: room(bell(secs(3.2), 98, 2.2, r) + .5 * tone(secs(3.2), 60, 38, .8) * env(secs(3.2), .02, .9), r, 1.6, .5)[:, 0])
    add("drink", lambda r: np.concatenate([tone(secs(.13), u(r, 260, 320) + 260 * secs(.13) / .13) * np.sin(np.pi * secs(.13) / .13) ** 2 for _ in range(4)]) + .2 * band(r.normal(size=4 * len(secs(.13))), 500, 2500) * .4)
    add("pickup_coin", lambda r: mix(*[late(metal(secs(.3), f, .12, r, 1, 8), o) for o, f in [(0, 2300), (.05, 2900), (.1, 2600)]]), 2)
    add("pickup_item", lambda r: shimmer(r, .5, 660, [1, 1.5], True) + .3 * thud(r, .5, 140), 2)
    add("pickup_rare", lambda r: room(shimmer(r, 1.4, 440, [1, 1.25, 1.5, 2, 3], True), r, 1.2, .4)[:, 0])
    add("mount", lambda r: np.concatenate([thud(r, .16, 90), thud(r, .22, 70)]) + 0)
    add("level_up", lambda r: room(mix(bell(secs(2.6), 294, 1.4, r), .6 * late(bell(secs(2.2), 440, 1.2, r), .4), .5 * shimmer(r, 2.6, 587, [1, 1.5, 2, 3], True)), r, 1.6, .45))
    add("waybell", lambda r: room(bell(secs(6), 110, 3.6, r) + .25 * bell(secs(6), 220, 2.2, r), r, 2.4, .45), 1)
    add("knell", lambda r: room(bell(secs(8), 55, 5.5, r) + .5 * bell(secs(8), 82.4, 4, r), r, 3, .5), 1)
    add("boss_intro", lambda r: room(drive(tone(secs(3), 80, 36, .4) * env(secs(3), .01, 1.1) + .5 * bell(secs(3), 73, 1.8, r), 1.6), r, 2, .5))
    add("boss_phase", lambda r: room(drive(tone(secs(2.2), 140, 34, .3) * env(secs(2.2), .01, .8) + .5 * metal(secs(2.2), 95, .7, r), 2), r, 1.6, .45))
    add("door", lambda r: drive(band(r.normal(size=len(secs(1.4))), 60, 500) * (1 + .8 * np.sin(TAU * 13 * secs(1.4))) * np.sin(np.pi * secs(1.4) / 1.4) * 4, 1.5) * .7 + mix(np.zeros(len(secs(1.4))), late(thud(r, .38, 50), 1.0)))
    add("chest", lambda r: np.concatenate([.5 * band((r.random(len(secs(.35))) < .006) * r.normal(size=len(secs(.35))) * 10, 300, 2500), thud(r, .25, 110) + .3 * metal(secs(.25), 500, .06, r)]))
    add("ui_click", lambda r: modal(secs(.07), np.array([900, 1700]), np.array([.012, .008]), np.array([1, .5]), r))
    add("ui_open", lambda r: whoosh(r, .22, 400, 1400) * .6 + .3 * thud(r, .22, 180, .2))
    add("ui_error", lambda r: tone(secs(.22), 150) * env(secs(.22), .005, .07) + .5 * tone(secs(.22), 158) * env(secs(.22), .005, .07))
    add("quest", lambda r: room(mix(bell(secs(1.8), 392, .9, r), .7 * late(bell(secs(1.4), 587, .8, r), .4)), r, 1.3, .4))
    add("discover", lambda r: room(shimmer(r, 2.2, 196, [1, 1.5, 2, 2.25, 3], True), r, 1.8, .5))
    add("craft", lambda r: np.concatenate([metal(secs(.28), 620 * k, .12, r) + .6 * thud(r, .28, 120) for k in (1, 1.02, 1.15)]))
    add("talent", lambda r: room(shimmer(r, 1.0, 330, [1, 1.335, 2], True), r, 1, .4)[:, 0])
    for name, root, ratios in [("radiant", 523, [1, 1.25, 1.5, 2]), ("hollow", 147, [1, 1.06, 1.41, 2.12]), ("poison", 98, [1, 1.19, 1.41])]:
        add("cast_" + name, lambda r, a=root, q=ratios: shimmer(r, .8, a, q) + (.5 * spit(r, .8) if a == 98 else .3 * whoosh(r, .8, 300, 2000)), 2)
    add("cast_fire", lambda r: fire(r, .7), 2); add("cast_frost", lambda r: ice(r, .7), 2); add("cast_storm", lambda r: spark(r, .5), 2)
    add("cast_physical", lambda r: whoosh(r, .35, 220, 1800, .4), 2)
    add("explosion", lambda r: drive(thud(r, 1.1, 40, .8, 1.5) + 1.2 * band(r.normal(size=len(secs(1.1))), 60, 900) * env(secs(1.1), .005, .25) * 3, 2.2), 2)
    for i, (lo, hi, g) in {"grass": (900, 4200, .5), "stone": (300, 2600, .3), "sand": (600, 3000, .6), "snow": (700, 2400, .8), "water": (300, 1600, .7)}.items():
        add("step_" + i, lambda r, lo=lo, hi=hi, g=g: g * 2 * band(r.normal(size=len(secs(.17))), lo, hi) * env(secs(.17), .012, .035) + .5 * thud(r, .17, u(r, 70, 95), .15), 4)
    for c, (f, form, rough, breath, d) in CREATURES.items():
        def alert(r, f=f, form=form, rough=rough, breath=breath, d=d):
            t = secs(d); p = t / d; return voice(t, f * (1 + .35 * np.sin(np.pi * p) - .2 * p), form, r, rough, breath, .4) * np.sin(np.pi * np.minimum(1, p * 1.02)) ** .6
        def death(r, f=f, form=form, rough=rough, breath=breath, d=d):
            t = secs(d * 1.2); p = t / t[-1]; return voice(t, f * (1.25 - .75 * p), form, r, rough * 1.2, breath * 1.4, .3) * (1 - p) ** 1.1 * np.minimum(1, t / .015)
        add("alert_" + c, alert, 2); add("death_" + c, death, 2)
    return S


def spit(r, d):
    t = secs(d); x = np.zeros(len(t))
    for _ in range(14):
        s = int(r.uniform(0, .7) * len(t)); u = secs(.09)[:len(t) - s]
        x[s:s + len(u)] += tone(u, r.uniform(180, 420) + 2600 * u) * np.sin(np.pi * np.minimum(1, u / .09)) ** 2 * r.uniform(.3, 1)
    return x


# ---------------------------------------------------------------- music
# Circular mixing: notes that ring past the end wrap to the start, so every loop is seamless.

class Track:
    def __init__(self, name, beats, bpm):
        self.r = rng_for(name); self.beat = 60 / bpm; self.n = int(beats * self.beat * SR); self.dry = np.zeros((self.n, 2)); self.wet = np.zeros((self.n, 2))

    def put(self, at, x, gain=1.0, pan=0.0, send=0.5):
        i = (int(at * self.beat * SR) + np.arange(len(x))) % self.n
        st = x[:, None] * np.array([np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)]) * gain * 1.4
        np.add.at(self.dry, i, st * (1 - send * .5)); np.add.at(self.wet, i, st * send)

    def done(self, size=2.2):
        return self.dry + room(self.wet, self.r, size, 1.0, True) * .9


def hz(m): return 440 * 2 ** ((m - 69) / 12)


def pluck(f, d, r, bright=.5):
    """Plucked string: stacked decaying harmonics, higher ones dying sooner, with a little inharmonicity."""
    t = secs(d); x = np.zeros(len(t))
    for k in range(1, 16):
        fk = f * k * np.sqrt(1 + .00025 * k * k)
        if fk > 9000: break
        x += np.sin(TAU * fk * t + r.uniform(0, TAU)) * np.exp(-t * (1.1 + .55 * k) / (d * .33)) * np.abs(np.sin(np.pi * k * .21)) / k ** (1.5 - bright)
    return fade(x * np.minimum(1, t / .002), .001, .05)


def strings(f, d, r, bright=.4, attack=.35):
    t = secs(d); x = np.zeros(len(t))
    for det in (-.0035, 0, .0041):
        vib = 1 + det + .0035 * np.sin(TAU * r.uniform(4.6, 5.6) * t + r.uniform(0, 6)) * np.minimum(1, t / .8)
        ph = TAU * np.cumsum(f * vib) / SR + r.uniform(0, TAU)
        for k in range(1, 12):
            if f * k > 6500: break
            x += np.sin(ph * k) / k ** (1.7 - bright)
    a = int(min(attack, d * .4) * SR); b = int(min(.6, d * .4) * SR)
    e = np.ones(len(t)); e[:a] = np.sin(np.linspace(0, np.pi / 2, a)) ** 2; e[-b:] = np.cos(np.linspace(0, np.pi / 2, b)) ** 2
    return x * e * .3


def choir(f, d, r, vowel=((600, 1), (1000, .6), (2700, .2))):
    t = secs(d); src = np.zeros(len(t))
    for _ in range(4):
        ph = np.cumsum(f * (1 + r.uniform(-.006, .006) + .004 * np.sin(TAU * r.uniform(4.5, 5.8) * t + r.uniform(0, 6)))) / SR
        src += 2 * ((ph + r.random()) % 1) - 1
    src += .25 * r.normal(size=len(t)); x = sum(a * band(src, c / 1.2, c * 1.2) for c, a in vowel)
    k = int(min(.8, d * .4) * SR); e = np.ones(len(t)); e[:k] = np.linspace(0, 1, k) ** 1.5; e[-k:] = np.linspace(1, 0, k) ** 1.5
    return x * e * .5


def flute(f, d, r):
    t = secs(d); vib = 1 + .006 * np.sin(TAU * 5.1 * t) * np.minimum(1, t / .6); ph = TAU * np.cumsum(f * vib) / SR
    e = np.minimum(1, t / .07) * np.minimum(1, (d - t) / .12).clip(0)
    return (np.sin(ph) + .28 * np.sin(2 * ph) + .1 * np.sin(3 * ph) + .25 * band(r.normal(size=len(t)), f * .9, f * 2.4)) * e * .6


def drum(r, f=62, d=.7, skin=.35):
    t = secs(d); return tone(t, f * 2.1, f, .03) * env(t, .002, d * .28) + skin * band(r.normal(size=len(t)), 180, 1600) * env(t, .001, .035)


def shaker(r): t = secs(.09); return band(r.normal(size=len(t)), 3500, 9000) * np.sin(np.pi * t / .09) ** 2


MODES = {"dorian": [0, 2, 3, 5, 7, 9, 10], "aeolian": [0, 2, 3, 5, 7, 8, 10], "phrygian": [0, 1, 3, 5, 7, 8, 10], "harmonic": [0, 2, 3, 5, 7, 8, 11], "hijaz": [0, 1, 4, 5, 7, 8, 10], "lydian": [0, 2, 4, 6, 7, 9, 11]}

# root midi, mode, bpm, chord roots (scale degrees, 4 beats each, 16 chords), and which players sit in
MUSIC = {
    "title": (50, "aeolian", 54, [0, 0, 5, 5, 3, 3, 4, 4, 0, 0, 6, 6, 5, 3, 4, 0], dict(drone=.5, choir=.55, bells=.8, strings=.5, lead="bell")),
    "gloamwood": (50, "dorian", 66, [0, 0, 3, 3, 0, 6, 3, 0, 2, 2, 3, 3, 6, 4, 0, 0], dict(drone=.3, pluck=.8, strings=.4, lead="flute", shaker=.12)),
    "mirefen": (45, "phrygian", 52, [0, 0, 1, 1, 0, 0, 5, 1, 3, 3, 1, 1, 6, 1, 0, 0], dict(drone=.6, choir=.35, pluck=.35, lead="choir", drops=.5)),
    "saltbone": (47, "hijaz", 72, [0, 0, 1, 0, 3, 3, 1, 0, 0, 6, 1, 1, 3, 1, 0, 0], dict(drone=.45, pluck=.75, lead="reed", hand=.6)),
    "hoarpeaks": (48, "aeolian", 56, [0, 0, 5, 5, 2, 2, 6, 6, 3, 3, 0, 0, 5, 6, 0, 0], dict(drone=.3, strings=.75, bells=.35, lead="flute", low=.4)),
    "cinderreach": (43, "harmonic", 63, [0, 0, 0, 5, 3, 3, 4, 4, 0, 0, 1, 1, 5, 4, 0, 0], dict(drone=.65, strings=.45, low=.8, lead="strings", choir=.25)),
    "glasswild": (52, "lydian", 60, [0, 0, 1, 1, 4, 4, 1, 0, 5, 5, 1, 1, 2, 4, 0, 0], dict(glass=.8, choir=.45, strings=.3, lead="glass")),
    "dungeon": (45, "phrygian", 48, [0, 0, 0, 0, 1, 1, 0, 0, 5, 5, 1, 1, 3, 1, 0, 0], dict(drone=.8, choir=.3, low=.35, bells=.3)),
    "settlement": (55, "dorian", 80, [0, 3, 0, 4, 2, 3, 6, 0, 0, 3, 5, 4, 2, 6, 3, 0], dict(pluck=.9, strings=.3, lead="flute", shaker=.2, hand=.25)),
    "combat": (50, "aeolian", 112, [0, 0, 5, 5, 0, 0, 6, 4, 0, 0, 3, 3, 5, 6, 0, 0], dict(drone=.4, low=1, ostinato=.8, strings=.4, hand=.6)),
    "boss": (46, "harmonic", 126, [0, 0, 5, 5, 3, 3, 4, 4, 0, 1, 5, 4, 3, 3, 4, 4], dict(drone=.4, low=1.1, ostinato=.9, strings=.5, choir=.6, lead="strings", hand=.6)),
    "court": (49, "phrygian", 132, [0, 0, 1, 1, 0, 0, 6, 1, 5, 5, 3, 3, 1, 1, 4, 0], dict(drone=.5, low=1.1, ostinato=.8, choir=.8, bells=.6, lead="bell", hand=.5)),
}


def compose(name):
    root, mode, bpm, chords, p = MUSIC[name]; scale = MODES[mode]; T = Track(name, 64, bpm); r = T.r; b = T.beat
    note = lambda deg, octv=0: hz(root + 12 * (octv + deg // 7) + scale[deg % 7])
    if "drone" in p:
        for i in range(0, 64, 16):
            for q, g in ((0, 1), (4, .5)): T.put(i, strings(note(q, -1), 17.5 * b, r, .1, 2.0), p["drone"] * g * .5, (q - 2) * .15, .4)
    for c, deg in enumerate(chords):
        at = c * 4; tri = [deg, deg + 2, deg + 4]
        if "strings" in p:
            for j, d in enumerate(tri): T.put(at, strings(note(d), 4.4 * b, r, .25, .5), p["strings"] * .42, (j - 1) * .5, .6)
        if "choir" in p:
            for j, d in enumerate(tri[:2] + [deg + 7]): T.put(at, choir(note(d), 4.6 * b, r), p["choir"] * .42, (1 - j) * .5, .8)
        if "pluck" in p:
            pat = [0, 2, 4, 7, 4, 2, 4, 2]
            for k in range(8):
                if r.random() < .86: T.put(at + k * .5 + r.normal() * .012, pluck(note(deg + pat[k]), 2.2, r, .35), p["pluck"] * (.5 if k % 4 == 0 else .34), -.35 + .1 * k, .45)
        if "ostinato" in p:
            for k in range(16):
                d = deg + [0, 0, 7, 0, 4, 0, 2, 0][k % 8]
                T.put(at + k * .25, strings(note(d, -1), .24 * b, r, .7, .02), p["ostinato"] * (.62 if k % 4 == 0 else .4), -.2, .2)
        if "glass" in p:
            for k in range(6):
                d = deg + int(r.choice([0, 2, 4, 6, 7, 9, 11])); f = note(d, 1); t = secs(3)
                T.put(at + k * .667, (np.sin(TAU * f * t) + .35 * np.sin(TAU * f * 2.76 * t) * np.exp(-t * 5)) * env(t, .004, .8), p["glass"] * .22, r.uniform(-.8, .8), .8)
        if "bells" in p and c % 2 == 0: T.put(at, bell(secs(6), note(deg, 0), 2.6, r), p["bells"] * .3, .2, .7)
        if "drops" in p:
            for _ in range(2): T.put(at + r.uniform(0, 4), tone(secs(.12), r.uniform(500, 1300) + 1500 * secs(.12)) * env(secs(.12), .01, .04), p["drops"] * .22, r.uniform(-.9, .9), .9)
        if "low" in p:
            for k, g in ([(0, 1), (1.5, .55), (2, .85), (3.5, .6)] if bpm > 100 else [(0, 1), (2.5, .45)]): T.put(at + k, drum(r), p["low"] * g * .75, 0, .3)
        if "hand" in p:
            for k in range(8):
                if k in (0, 3, 6) or r.random() < .35: T.put(at + k * .5, drum(r, 150, .22, .5), p["hand"] * (.4 if k in (0, 3, 6) else .18), .3, .25)
        if "shaker" in p:
            for k in range(8): T.put(at + k * .5, shaker(r), p["shaker"] * (1 if k % 2 else .55), -.45, .2)
    # One motif, stated, answered, varied and resolved, so that each place has a tune and not just a texture.
    if "lead" in p:
        shape = [int(x) for x in np.cumsum(r.choice([-2, -1, 1, 1, 2, 3], 4))]; rhythm = [[1.5, .5, 2, 2, 2], [1, 1, 2, 1.5, 2.5], [2, 1, 1, 3, 1]][r.integers(3)]
        play = {"flute": lambda f, d: flute(f, d, r), "bell": lambda f, d: bell(secs(max(d, 3)), f, 1.5, r) * .6, "choir": lambda f, d: choir(f, d, r, ((800, 1), (1150, .7), (2900, .3))),
                "reed": lambda f, d: drive(flute(f, d, r) * 2.2, 2) * .45, "strings": lambda f, d: strings(f, d, r, .5, .12) * 1.2, "glass": lambda f, d: np.sin(TAU * f * secs(max(d, 2.5))) * env(secs(max(d, 2.5)), .01, .9) * .7}[p["lead"]]
        octv = {"reed": 1, "strings": 1, "choir": 1, "flute": 1, "bell": 1, "glass": 1}[p["lead"]]
        for ph, start in enumerate([8, 24, 40, 48]):
            at = start
            for k, d in enumerate(rhythm):
                deg = chords[int(at // 4) % 16]; step = 0 if k == len(rhythm) - 1 else shape[k % 4] + (2 if ph == 2 else 0)
                # Long notes settle on chord tones.
                target = deg + step
                if d >= 2: target = deg + min([0, 2, 4, 7, -3], key=lambda q: abs(q - step))
                T.put(at, play(note(target, octv - (1 if target > 7 else 0)), d * b * 1.05), .42 if ph != 1 else .3, .12, .65); at += d
    return T.done(2.8 if bpm < 100 else 1.4)


# ---------------------------------------------------------------- ambience (24 s loops)

def ambience(name):
    r = rng_for("amb_" + name); n = SR * 24; t = np.arange(n) / SR; lfo = lambda k, ph=0: .5 + .5 * np.sin(TAU * k * t / 24 + ph)
    noise = lambda lo, hi: (lambda x: x / x.std())(band(r.normal(size=n), lo, hi, 2, True))
    wind = lambda lo, hi, g: noise(lo, hi) * (.25 + .75 * lfo(2, 1) * lfo(3, 2)) * g
    x = np.zeros(n)
    def at(s, y, g):
        i = (int(s * SR) + np.arange(len(y))) % n; np.add.at(x, i, y * g)
    if name == "gloamwood":
        x += wind(200, 900, .25) + wind(2000, 6000, .07)
        for _ in range(9):
            f = r.uniform(1900, 3600); s = r.uniform(0, 24)
            for k in range(r.integers(2, 5)): u = secs(.13); at(s + k * .19, tone(u, f * (1 + .12 * np.sin(TAU * 9 * u))) * np.sin(np.pi * u / .13) ** 2, .16)
    elif name == "mirefen":
        x += wind(90, 400, .25) + noise(3800, 5200) * (.5 + .5 * np.sign(np.sin(TAU * 18 * t))) * lfo(4) * .035
        for _ in range(16): u = secs(.16); at(r.uniform(0, 24), tone(u, r.uniform(160, 420) + 1400 * u) * np.sin(np.pi * u / .16) ** 2, .3)
        for _ in range(6): at(r.uniform(0, 24), voice(secs(.4), 95., [(320, 1), (700, .6)], r, 1.3, .3) * np.sin(np.pi * secs(.4) / .4), .5)
    elif name == "saltbone": x += wind(250, 1100, .35) + noise(4000, 9000) * lfo(3, 2) ** 3 * .12
    elif name == "hoarpeaks": x += wind(300, 800, .4) + band(r.normal(size=n), 640, 700, 4, True) * 6 * lfo(2) ** 2 * .25
    elif name == "cinderreach":
        x += noise(30, 120) * .35 + wind(150, 600, .15)
        for _ in range(60): at(r.uniform(0, 24), band(r.normal(size=len(secs(.03))), 1200, 6000) * env(secs(.03), .001, .006), r.uniform(.2, .8))
    elif name == "glasswild":
        x += wind(500, 1400, .1)
        for k, f in enumerate([329.6, 493.9, 740, 1108.7]): x += np.sin(TAU * round(f * 24) / 24 * t) * lfo(k + 2, k) ** 2 * .12
    elif name == "dungeon":
        x += noise(35, 160) * .3 + wind(200, 500, .08)
        for _ in range(8): u = secs(.5); at(r.uniform(0, 24), tone(u, 1100 + 900 * np.exp(-u * 30)) * env(u, .002, .06), .25)
    return x


if __name__ == "__main__":
    want = sys.argv[1] if len(sys.argv) > 1 else "all"; only = sys.argv[2:]
    pick = lambda names: [k for k in names if not only or any(k.startswith(o) for o in only)]
    if want in ("all", "sfx"):
        S = sfx()
        for k in pick(S):
            x = S[k](); save("sfx", k, fade(x, .001, .03), .8, 2)
    if want in ("all", "music"):
        for k in pick(MUSIC): save("music", k, compose(k), .8, 2); print(k)
    if want in ("all", "ambience"):
        for k in pick(["gloamwood", "mirefen", "saltbone", "hoarpeaks", "cinderreach", "glasswild", "dungeon"]): save("ambience", k, ambience(k), .6, 1)
