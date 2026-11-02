"""Mix the alarm dramas, ending clips and mini-game sounds from the TTS lines.

Run:  uv run --with numpy --with scipy --with imageio-ffmpeg python -I Tools/make_audio.py
Needs Content/voice/*.mp3 from make_voices.py. Every sound effect is synthesized here,
so the app ships no third-party samples.

Writes into Mezame/Resources:
  <id>_drama.m4a   full drama played in the app while the mini-game runs
  <id>_alarm.wav   first ~29 s, the sound AlarmKit / notifications ring with
  <ending>.m4a     the clip for each ending
  sfx_*.wav        mini-game feedback
  scenarios.json   script with the real start time and length of every cue (for subtitles)
"""
import json, subprocess, sys
from pathlib import Path
import numpy as np
from scipy import signal
import imageio_ffmpeg

sys.path.insert(0, str(Path(__file__).resolve().parent))
from make_voices import line_jobs, CROWD  # noqa: E402

ROOT = Path(__file__).resolve().parents[1]
VOICE = ROOT / "Content" / "voice"
RES = ROOT / "Mezame" / "Resources"
SR = 44100
FFMPEG = imageio_ffmpeg.get_ffmpeg_exe()
rng = np.random.default_rng(7)


# ---------- io ----------
def load(path):
    out = subprocess.run([FFMPEG, "-v", "error", "-i", str(path), "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(out, dtype=np.float32).astype(np.float64)


def write(path, x, sr=SR, codec="wav"):
    x = np.asarray(x, dtype=np.float32)
    args = [FFMPEG, "-v", "error", "-y", "-f", "f32le", "-ac", "1", "-ar", str(SR), "-i", "-"]
    if codec == "wav":
        args += ["-ar", str(sr), "-c:a", "pcm_s16le", str(path)]
    else:
        args += ["-c:a", "aac", "-b:a", "128k", str(path)]
    subprocess.run(args, input=x.tobytes(), check=True)


# ---------- dsp ----------
def t_axis(sec):
    return np.arange(int(sec * SR)) / SR


def lp(x, hz, order=2):
    return signal.sosfilt(signal.butter(order, hz, "low", fs=SR, output="sos"), x)


def hp(x, hz, order=2):
    return signal.sosfilt(signal.butter(order, hz, "high", fs=SR, output="sos"), x)


def bp(x, lo, hi, order=2):
    return signal.sosfilt(signal.butter(order, [lo, hi], "band", fs=SR, output="sos"), x)


def env(n, a=0.005, r=0.3, curve=4.0):
    t = np.arange(n) / SR
    e = np.minimum(1.0, t / max(a, 1e-4)) * np.exp(-curve * np.maximum(0, t - a) / max(r, 1e-4))
    return e


_irs = {}


def reverb(x, size=1.8, wet=0.3, damp=4000):
    key = (size, damp)
    if key not in _irs:
        n = int(size * SR)
        ir = rng.standard_normal(n) * np.exp(-6.0 * np.arange(n) / n)
        ir = lp(ir, damp)
        ir[: int(0.012 * SR)] *= np.linspace(0, 1, int(0.012 * SR))
        _irs[key] = ir / np.sqrt(np.sum(ir ** 2))
    y = signal.fftconvolve(x, _irs[key])[: len(x) + int(size * SR * 0.6)]
    dry = np.pad(x, (0, len(y) - len(x)))
    return dry * (1 - wet * 0.5) + y * wet * 0.6


def resample(x, factor):
    """factor < 1 lowers pitch and slows down (tape style)."""
    n = int(len(x) / factor)
    return np.interp(np.linspace(0, len(x) - 1, n), np.arange(len(x)), x)


def mix(*clips):
    n = max(len(c) for c in clips)
    return sum(np.pad(c, (0, n - len(c))) for c in clips)


def norm(x, peak=0.9):
    m = np.max(np.abs(x)) or 1.0
    return x * (peak / m)


# ---------- voice fx ----------
def voice_fx(x, fx):
    x = norm(x, 0.9)
    if fx == "far":
        return reverb(lp(hp(x, 300), 1500), 2.2, 0.75) * 0.5
    if fx == "near":
        return reverb(x, 1.2, 0.18)
    if fx == "soft":
        return reverb(x, 1.6, 0.3) * 0.8
    if fx == "dark":
        low = resample(x, 0.8)
        dbl = np.pad(resample(x, 0.78), (int(0.012 * SR), 0))[: len(low)]
        y = lp(low * 0.75 + dbl[: len(low)] * 0.45, 3200)
        y = np.tanh(y * 1.6) / 1.2
        return reverb(y, 2.6, 0.5, 2500) * 0.9
    if fx == "halo":
        return reverb(hp(x, 120), 3.0, 0.45, 7000)
    if fx == "cave":
        return reverb(x, 3.4, 0.5, 5000) * 0.95
    return x


def crowd(base):
    parts = []
    for j in range(len(CROWD)):
        p = VOICE / f"{base}_c{j}.mp3"
        if p.exists():
            v = norm(load(p), 0.8)
            v = resample(v, 1.0 + (j - 2) * 0.03)
            parts.append(np.pad(v, (int(rng.uniform(0, 0.18) * SR), 0)))
    n = max(len(p) for p in parts)
    y = sum(np.pad(p, (0, n - len(p))) for p in parts)
    y = lp(hp(y, 180), 4500)
    return reverb(norm(y, 0.8), 2.4, 0.55, 3500) * 0.85


def render_line(key, fx):
    if fx == "crowd":
        return crowd(key)
    return voice_fx(load(VOICE / f"{key}.mp3"), fx)


# ---------- synthesized effects ----------
def s_drone(sec, base=55.0, bright=600):
    t = t_axis(sec)
    x = sum(np.sin(2 * np.pi * base * m * t + rng.uniform(0, 6)) * a for m, a in [(1, 1), (1.5, .4), (2, .3), (3.01, .15)])
    x *= 0.7 + 0.3 * np.sin(2 * np.pi * 0.07 * t)
    x += lp(rng.standard_normal(len(t)), bright) * 0.6
    fade = np.minimum(1, t / 4) * np.minimum(1, (sec - t) / 2)
    return x * fade * 0.25


def s_heart(strength=1.0):
    def thump(f0, dur):
        t = t_axis(dur)
        return np.sin(2 * np.pi * (f0 * np.exp(-t * 9)) * t * 1.0) * env(len(t), 0.004, dur, 5)
    a = thump(70, 0.18)
    b = thump(58, 0.22) * 0.7
    x = np.concatenate([a, np.zeros(int(0.12 * SR)), b])
    return lp(x, 300) * strength


def s_beep(dur=0.12, f=1000):
    t = t_axis(dur)
    e = np.minimum(1, t / 0.004) * np.minimum(1, (dur - t) / 0.01)
    return np.sin(2 * np.pi * f * t) * e * 0.5


def s_bell(f=660, dur=4.0, bright=1.0):
    t = t_axis(dur)
    x = np.zeros_like(t)
    for m, a, d in [(1, 1, 1), (2.76, .5 * bright, .55), (5.4, .3 * bright, .3), (8.9, .15 * bright, .2), (0.5, .4, 1.4)]:
        x += np.sin(2 * np.pi * f * m * t + rng.uniform(0, 6)) * a * np.exp(-t * 2.2 / (d * dur / 3))
    return x * np.minimum(1, t / 0.002) * 0.35


def s_furin(f=2100):
    return s_bell(f, 2.5, 0.6) * 0.6


def s_clash():
    dur = 1.2
    t = t_axis(dur)
    x = np.zeros_like(t)
    for f in rng.uniform(1800, 6800, 7):
        x += np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * np.exp(-t * rng.uniform(4, 9))
    noise = hp(rng.standard_normal(len(t)), 2000) * env(len(t), 0.001, 0.05, 6)
    return (x * 0.18 + noise * 0.6) * np.minimum(1, t / 0.001)


def s_impact(size=1.0):
    dur = 1.0 + size
    t = t_axis(dur)
    sweep = np.sin(2 * np.pi * np.cumsum(40 + 120 * np.exp(-t * 18)) / SR) * env(len(t), 0.002, 0.5 * size, 4)
    crack = lp(rng.standard_normal(len(t)), 3000) * env(len(t), 0.001, 0.06, 6)
    return np.tanh((sweep * 1.4 + crack * 0.7) * 1.5) * 0.8


def s_crack():
    dur = 0.9
    n = int(dur * SR)
    x = np.zeros(n)
    for _ in range(26):
        i = int(rng.uniform(0, 0.6) * SR)
        k = int(rng.uniform(0.002, 0.01) * SR)
        x[i:i + k] += rng.standard_normal(k) * rng.uniform(0.3, 1.0)
    return hp(x, 1200) * 0.7


def s_shatter():
    dur = 2.4
    t = t_axis(dur)
    x = s_impact(0.6)
    x = np.pad(x, (0, max(0, len(t) - len(x))))[: len(t)] * 0.7
    for _ in range(40):
        i = int(rng.uniform(0, 1.2) * SR)
        f = rng.uniform(2500, 9000)
        k = int(0.35 * SR)
        seg = np.sin(2 * np.pi * f * np.arange(k) / SR) * np.exp(-np.arange(k) / SR * 14) * rng.uniform(.05, .2)
        x[i:i + k] += seg[: len(x) - i]
    return reverb(x, 1.6, 0.35)


def s_rumble(dur=3.0):
    t = t_axis(dur)
    return lp(rng.standard_normal(len(t)), 90, 4) * np.sin(np.pi * t / dur) * 2.5


def s_swell(dur=6.0, f=55):
    t = t_axis(dur)
    x = sum(np.sin(2 * np.pi * f * m * t) * a for m, a in [(1, 1), (2.01, .5), (3, .3), (4.02, .2)])
    x += lp(rng.standard_normal(len(t)), 800) * 0.5
    return x * (t / dur) ** 2 * np.minimum(1, (dur - t) / 0.08) * 0.5


def s_clang_drop():
    a = s_clash()
    b = np.pad(s_clash() * 0.5, (int(0.22 * SR), 0))
    c = np.pad(s_clash() * 0.25, (int(0.38 * SR), 0))
    n = max(len(a), len(b), len(c))
    return sum(np.pad(v, (0, n - len(v))) for v in (a, b, c))


def s_cicada(dur=4.0):
    t = t_axis(dur)
    x = bp(rng.standard_normal(len(t)), 3800, 6500)
    am = 0.5 + 0.5 * np.sin(2 * np.pi * 55 * t)
    return x * am * np.sin(np.pi * t / dur) * 0.6


def s_flatline(dur=5.0):
    t = t_axis(dur)
    return np.sin(2 * np.pi * 1000 * t) * np.minimum(1, t / 0.005) * np.minimum(1, (dur - t) / 0.3) * 0.4


def s_pad(dur, root=220.0, chord=(1, 1.25, 1.5, 2)):
    t = t_axis(dur)
    x = np.zeros_like(t)
    for r in chord:
        for d in (-0.004, 0, 0.004):
            x += np.sin(2 * np.pi * root * r * (1 + d) * t + 0.6 * np.sin(2 * np.pi * 5.2 * t)) / 3
    x = lp(x, 2200)
    return x * np.minimum(1, t / 6) * np.minimum(1, (dur - t) / 3) * 0.18


def s_rise(dur=6.0):
    t = t_axis(dur)
    f = 220 * 2 ** (2 * t / dur)
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.5 * np.sin(2 * np.pi * np.cumsum(f * 1.5) / SR)
    return x * (t / dur) ** 1.5 * np.minimum(1, (dur - t) / 0.2) * 0.3


def s_sparkle():
    x = np.zeros(int(1.6 * SR))
    for k, f in enumerate([1568, 1976, 2349, 3136, 2637]):
        b = s_bell(f, 1.4, 0.5) * 0.5
        i = int(k * 0.09 * SR)
        x[i:i + len(b)] += b[: len(x) - i]
    return x


def s_tick():
    t = t_axis(0.03)
    return hp(rng.standard_normal(len(t)), 3000) * env(len(t), 0.0005, 0.01, 6) * 0.6


def s_whoosh(dur=2.0):
    t = t_axis(dur)
    x = rng.standard_normal(len(t))
    out = np.zeros_like(x)
    for i, c in enumerate(np.linspace(300, 5000, 16)):
        s, e = i * len(t) // 16, (i + 1) * len(t) // 16
        out[s:e] = bp(x, c * 0.7, c * 1.3)[s:e]
    return out * np.sin(np.pi * t / dur) * 0.9


def s_drop():
    t = t_axis(0.25)
    f = 900 + 1400 * t / 0.25
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * env(len(t), 0.002, 0.08, 5) * 0.35


def s_drum(gain=1.0):
    t = t_axis(0.7)
    x = np.sin(2 * np.pi * np.cumsum(55 + 70 * np.exp(-t * 20)) / SR) * env(len(t), 0.002, 0.45, 5)
    x += lp(rng.standard_normal(len(t)), 600) * env(len(t), 0.001, 0.05, 6) * 0.5
    return x * gain


def s_murmur(dur):
    t = t_axis(dur)
    x = bp(rng.standard_normal(len(t)), 250, 1800)
    am = 0.6 + 0.4 * lp(rng.standard_normal(len(t)), 3) * 8
    return x * np.clip(am, 0.2, 1.2) * np.minimum(1, t / 3) * np.minimum(1, (dur - t) / 2) * 0.5


def s_scream(dur=2.5):
    t = t_axis(dur)
    x = bp(rng.standard_normal(len(t)), 700, 2600) * (0.7 + 0.3 * np.sin(2 * np.pi * 6 * t))
    return x * np.sin(np.pi * t / dur) * 0.6


def s_wobble():
    t = t_axis(0.7)
    f = 260 + 120 * np.sin(2 * np.pi * 7 * t) * np.exp(-t * 3)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * env(len(t), 0.01, 0.5, 4) * 0.5


def s_stone():
    t = t_axis(0.35)
    x = lp(rng.standard_normal(len(t)), 1800) * env(len(t), 0.001, 0.08, 6)
    x += np.sin(2 * np.pi * np.cumsum(180 * np.exp(-t * 12) + 60) / SR) * env(len(t), 0.001, 0.12, 5) * 0.8
    return x * 0.9


# ---------- timeline ----------
class Track:
    def __init__(self, sec):
        self.x = np.zeros(int(sec * SR) + SR * 6)

    def add(self, t, clip, gain=1.0):
        i = int(t * SR)
        if i >= len(self.x):
            return
        clip = np.asarray(clip)[: len(self.x) - i]
        self.x[i:i + len(clip)] += clip * gain


def sfx_dark(tr, L):
    tr.add(0, s_drone(L, 41, 380), 1.0)
    for k in range(15):
        tr.add(0.4 + k * 1.35, s_heart(), 0.55)
    for t, g in [(11, .25), (14.5, .3), (23.5, .6), (24.1, .5), (39, .7), (64.5, .6), (75, .7), (80, .5)]:
        tr.add(t, s_clash(), g)
    for t, g in [(19.3, .9), (34.2, .9), (41.6, 1.0), (63.6, .9), (76.2, .9), (86.0, 1.0), (90.6, 1.0)]:
        tr.add(t, s_impact(), g)
    for t in (41.7, 69.0, 90.8):
        tr.add(t, s_crack(), 0.7)
    tr.add(45.0, s_clang_drop(), 0.8)
    tr.add(55.4, s_cicada(4.5), 0.35)
    tr.add(56.0, s_furin(2100), 0.5)
    tr.add(57.3, s_furin(2350), 0.4)
    tr.add(68.6, s_impact(1.6), 1.0)
    tr.add(69.0, s_rumble(3.5), 0.8)
    tr.add(82.0, s_swell(5.5, 44), 0.9)
    tr.add(92.5, s_rumble(3.0), 0.8)


def sfx_isekai(tr, L):
    for k in range(5):
        tr.add(k * 1.0, s_beep(0.12, 1000), 0.6)
    tr.add(5.0, s_flatline(5.0), 0.55)
    tr.add(10.5, s_pad(L - 10.5, 220), 1.0)
    for t, f, g in [(10.2, 660, .5), (19.5, 880, .4), (34, 660, .4), (52, 880, .45), (60, 990, .6), (68, 990, .7), (68.4, 1320, .6)]:
        tr.add(t, s_bell(f, 4.0), g)
    tr.add(25.5, s_rise(6.0), 0.8)
    tr.add(43.0, s_sparkle(), 0.5)
    for k in range(18):
        tr.add(78 + k * 1.0, s_tick(), 0.8)
    tr.add(89.5, s_whoosh(2.5), 0.8)
    tr.add(93.0, s_rise(3.0), 0.6)


def sfx_hero(tr, L):
    tr.add(0, s_drone(L, 49, 500), 0.8)
    for t in (1.5, 5.2, 8.1, 12.7, 19.0, 24.4):
        tr.add(t, s_drop(), 0.8)
    for k in range(int((L - 13) / 0.75)):
        t = 13 + k * 0.75
        tr.add(t, s_drum(), 0.25 + 0.65 * min(1, (t - 13) / 40))
    tr.add(26.0, s_murmur(L - 26), 0.35)
    tr.add(42.0, s_impact(2.0), 1.0)
    tr.add(42.3, s_rumble(4.0), 1.0)
    tr.add(42.5, s_crack(), 0.7)
    for t in sorted(rng.uniform(46, 92, 22)):
        tr.add(t, s_clash(), rng.uniform(0.3, 0.6))
    tr.add(56.0, s_scream(3.0), 0.5)
    tr.add(77.0, s_scream(2.5), 0.4)
    tr.add(87.5, s_rumble(4.0), 1.0)


SFX = {"dark": sfx_dark, "isekai": sfx_isekai, "hero": sfx_hero}


def ramp(n):
    """Starts distant and gets louder: half volume at 0 s, full by 32 s."""
    t = np.arange(n) / SR
    return 0.5 + 0.5 * np.clip(t / 32, 0, 1)


def master(x):
    x = hp(x, 35)
    x = np.tanh(norm(x, 1.0) * 1.3) / np.tanh(1.3)
    return norm(x, 0.93)


def build_drama(sc, keys):
    L = sc["length"]
    tr = Track(L)
    SFX[sc["id"]](tr, L)
    timed = []
    last_end = 0.0
    for i, cue in enumerate(sc["cues"]):
        clip = render_line(keys[("cue", sc["id"], i)], cue.get("fx", "near"))
        start = max(cue["t"], last_end + 0.25)
        tr.add(start, clip, 1.0)
        spoken = len(clip) / SR - (1.2 if cue.get("fx") in ("dark", "halo", "cave", "far", "crowd") else 0.4)
        last_end = start + max(0.8, spoken)
        timed.append({**{k: v for k, v in cue.items() if k not in ("voice", "fx", "rate")},
                      "t": round(start, 2), "dur": round(last_end - start, 2)})
    x = tr.x[: int(L * SR)] * ramp(int(L * SR))
    fade = np.minimum(1, (L - np.arange(len(x)) / SR) / 1.5)
    return master(x * fade), timed


STING = {3: lambda: mix(s_sparkle() * 0.8, s_bell(1320, 2.0) * 0.4),
         2: lambda: s_bell(990, 2.4) * 0.8,
         1: lambda: s_bell(660, 2.4) * 0.6,
         0: lambda: s_swell(2.5, 41) * 0.9}


def build_ending(sc, e, keys):
    tr = Track(14)
    tr.add(0, STING[e["rank"]](), 0.8)
    if e["id"] == "isekai_0":
        tr.add(3.6, s_wobble(), 0.8)
    if sc["id"] == "dark" and e["rank"] > 0:
        tr.add(0, s_shatter(), 0.7)
    if sc["id"] == "hero" and e["rank"] > 0:
        tr.add(0, s_shatter(), 0.6)
    t = 0.9
    for i, ln in enumerate(e["lines"]):
        clip = render_line(keys[("end", e["id"], i)], ln.get("fx", "near"))
        tr.add(t, clip, 1.0)
        t += len(clip) / SR - (1.0 if ln.get("fx") in ("dark", "halo", "cave", "crowd") else 0.3) + 0.5
    n = int((t + 1.5) * SR)
    return master(tr.x[:n] * np.minimum(1, (n - np.arange(n)) / (1.0 * SR)))


def main():
    script = json.loads((ROOT / "Content" / "script.json").read_text(encoding="utf-8"))
    keys = {}
    for sc in script["scenarios"]:
        for i in range(len(sc["cues"])):
            keys[("cue", sc["id"], i)] = f"{sc['id']}_cue_{i:02d}"
        for e in sc["endings"]:
            for i in range(len(e["lines"])):
                keys[("end", e["id"], i)] = f"{e['id']}_{i:02d}"
    missing = [k for k, *_ in line_jobs(script) if not (VOICE / f"{k}.mp3").exists()]
    if missing:
        raise SystemExit(f"missing voice files: {missing[:5]} ... run make_voices.py")
    RES.mkdir(parents=True, exist_ok=True)
    out = {"scenarios": []}
    for sc in script["scenarios"]:
        drama, timed = build_drama(sc, keys)
        write(RES / f"{sc['id']}_drama.m4a", drama, codec="aac")
        alarm = drama[: int(29 * SR)] * np.minimum(1, (29 - np.arange(int(29 * SR)) / SR) / 1.0)
        write(RES / f"{sc['id']}_alarm.wav", alarm, sr=22050)
        endings = []
        for e in sc["endings"]:
            clip = build_ending(sc, e, keys)
            write(RES / f"{e['id']}.m4a", clip, codec="aac")
            endings.append({k: v for k, v in e.items() if k != "lines"} | {"lines": [ln["text"] for ln in e["lines"]],
                                                                         "clipLength": round(len(clip) / SR, 2)})
        out["scenarios"].append({k: v for k, v in sc.items() if k not in ("cues", "endings")} | {"cues": timed, "endings": endings})
        print(sc["id"], "drama", round(len(drama) / SR, 1), "s, cues", len(timed))
    sfx = {"sfx_hit": s_impact(0.3) * 0.9, "sfx_perfect": mix(s_impact(0.4) * 0.7, s_bell(1760, 0.8, 0.4) * 0.5),
           "sfx_miss": lp(s_impact(0.2), 400) * 0.6, "sfx_heart": s_heart(1.2), "sfx_beep": s_beep(0.1, 1000) * 1.4,
           "sfx_stone": s_stone(), "sfx_shatter": s_shatter(), "sfx_awaken": s_sparkle()}
    for name, x in sfx.items():
        write(RES / f"{name}.wav", norm(np.asarray(x), 0.9))
    (RES / "scenarios.json").write_text(json.dumps(out, ensure_ascii=False, indent=1), encoding="utf-8")
    print("wrote", RES)


if __name__ == "__main__":
    main()
