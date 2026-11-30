#!/usr/bin/env python3
"""Story JSON -> finished vertical short (1080x1920, 30 fps, -14 LUFS). Fully automatic.
Run:  python3 tools/shorts/make_short.py tools/shorts/stories/higher_call.json [--frames-only] [--still=SEC]
Out:  build/shorts/<name>.mp4 (+ <name>.srt, <name>.timeline.json).  Setup: bash tools/shorts/setup.sh"""
import json, os, sys, math, hashlib, subprocess, wave
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import audio, scenes, pixfont  # noqa: E402
import glob as _glob, importlib  # noqa: E402
for _k in sorted(_glob.glob(os.path.join(HERE, "scenes_*.py"))):  # scene kits register into scenes.EXTRA
    importlib.import_module(os.path.basename(_k)[:-3])
from scenes import W, H, PAL, hexc  # noqa: E402

FPS = 30
CACHE = os.path.expanduser("~/.cache/shorts")
OUT = os.path.join(HERE, "..", "..", "build", "shorts")
SR = audio.SR
GAP = 0.30
COL = {"white": (255, 255, 255), "red": (255, 84, 72), "yellow": (255, 214, 90), "cyan": (110, 220, 255),
       "green": (140, 230, 120)}


# ---------------------------------------------------------------- voice
def tts(lines, voice, speed):
    from kokoro_onnx import Kokoro
    os.makedirs(os.path.join(OUT, "cache"), exist_ok=True)
    k = None
    outs = []
    for ln in lines:
        say = ln.get("say", ln["text"])
        key = hashlib.md5(f"{voice}|{speed}|{say}".encode()).hexdigest()[:16]
        p = os.path.join(OUT, "cache", key + ".npy")
        if not os.path.exists(p):
            if k is None:
                k = Kokoro(os.path.join(CACHE, "model_q8f16.onnx"), os.path.join(CACHE, "voices.npz"))
            a, sr = k.create(say, voice=voice, speed=speed, lang="en-gb" if voice.startswith("b") else "en-us")
            assert sr == SR, sr
            np.save(p, a.astype(np.float32))
        a = np.load(p)
        nz = np.where(np.abs(a) > 0.01)[0]  # trim silence
        a = a[max(0, nz[0] - 240): nz[-1] + 480] if len(nz) else a
        outs.append(a)
    return outs


def align(clips, lines):
    """Per-word times inside each clip. Whisper times when the word count matches the caption, else
    spread by character count across the spoken span."""
    os.environ.setdefault("HF_HUB_DISABLE_XET", "1")
    from faster_whisper import WhisperModel
    from scipy.signal import resample_poly
    m = WhisperModel("small.en", device="cpu", compute_type="int8")
    res = []
    for a, ln in zip(clips, lines):
        cap = ln["text"].split()
        seg, _ = m.transcribe(resample_poly(a, 2, 3).astype(np.float32), word_timestamps=True)
        ws = [w for s in seg for w in s.words]
        if len(ws) == len(cap):
            res.append([(w.start, w.end) for w in ws])
            continue
        t0 = ws[0].start if ws else 0.0
        t1 = ws[-1].end if ws else len(a) / SR
        wt = np.array([len(c) + 2 for c in cap], float)
        edges = t0 + (t1 - t0) * np.concatenate([[0], np.cumsum(wt)]) / wt.sum()
        res.append([(edges[i], edges[i + 1]) for i in range(len(cap))])
    return res


# ---------------------------------------------------------------- timeline
def build_timeline(story, clips, wtimes):
    t = story.get("lead", 0.0)
    words, shots, sfx = [], [], []
    starts = []
    for i, (ln, a, wt) in enumerate(zip(story["lines"], clips, wtimes)):
        starts.append(t)
        cap = ln["text"].split()
        hl = ln.get("hl", {})
        for j, (w, (s, e)) in enumerate(zip(cap, wt)):
            words.append({"w": w, "t0": t + s, "t1": t + e, "col": hl.get(w, "white"), "line": i})
        for sh in ln["shots"]:
            at = sh.get("at", 0)
            st = t if at == 0 else t + wt[at][0] - 0.05
            shots.append(dict(sh, t0=st, line=i))
            for name in sh.get("sfx", []):
                off = 0.0
                if ":" in name:
                    name, off = name.split(":")[0], float(name.split(":")[1])
                sfx.append((name, st + off))
        t += len(a) / SR + GAP + ln.get("pause", 0.0)
    total = t - GAP + story.get("tail", 0.05)
    for k, sh in enumerate(shots):
        sh["t1"] = shots[k + 1]["t0"] if k + 1 < len(shots) else total
    for k, w in enumerate(words):  # caption stays until the next word
        nxt = words[k + 1]["t0"] if k + 1 < len(words) else total
        w["t1"] = nxt if nxt - w["t0"] < 0.9 else w["t1"] + 0.25
    return dict(total=total, starts=starts, words=words, shots=shots, sfx=sfx)


# ---------------------------------------------------------------- audio mix
def mix(story, clips, tl):
    k = audio.n(tl["total"])
    vo = np.zeros(k)
    for a, s in zip(clips, tl["starts"]):
        i = audio.n(s)
        e = min(k, i + len(a))
        vo[i:e] += a[: e - i]
    vo = audio.norm(vo, 0.9)
    warm = tl["starts"][story["warm_line"]] if "warm_line" in story else None
    mus = audio.duck(audio.music(tl["total"], warm), vo) * story.get("music_vol", 0.16)
    fx = np.zeros(k)
    for name, s in tl["sfx"]:
        x = audio.SFX[name]() * story.get("sfx_vol", {}).get(name, 0.35)
        i = audio.n(s)
        e = min(k, i + len(x))
        fx[i:e] += x[: e - i]
    amb = np.zeros(k)
    eng = audio.engine(tl["total"]) * story.get("engine_vol", 0.05)
    for sh in tl["shots"]:
        if sh["scene"] in ("bomber", "fighter_in", "escort", "peel", "gunsight", "duo"):
            i, e = audio.n(sh["t0"]), min(k, audio.n(sh["t1"]))
            amb[i:e] = eng[i:e]
    amb = np.convolve(amb, np.ones(audio.n(0.05)) / audio.n(0.05), mode="same")
    y = vo + mus + fx + audio.duck(amb, vo, 0.4)
    y = np.clip(y / max(1.0, np.max(np.abs(y))), -1, 1)
    return y


def write_wav(path, y):
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((y * 32767).astype(np.int16).tobytes())


# ---------------------------------------------------------------- video
def ease_out(x):
    return 1 - (1 - min(1.0, max(0.0, x))) ** 3


DEFAULT_CAM = {"space": [0, 0, 1.0, 1.08], "planets": [0, 0, 1.0, 0.8], "surface": [0, 40, 0.9, 1.0],
               "station": [0, -10, 1.0, 1.15], "counter": [0, 0, 1.0, 1.0], "reviews": [0, 0, 1.0, 1.0], "studio": [0, 0, 0.85, 0.95],
               "lab": [0, 50, 0.72, 0.78], "moscow": [0, -30, 0.85, 0.92], "tug": [0, 10, 0.9, 1.0],
               "cinema": [0, -50, 0.95, 1.05], "flag": [0, -40, 0.9, 0.95], "duo_people": [0, 40, 0.56, 0.6],
               "handheld": [0, 0, 1.2, 1.3], "stamp": [0, 0, 1.0, 1.05], "card": [0, 0, 1.0, 1.0], "crt": [0, -30, 1.0, 1.1],
               "plane": [0, 0, 1.0, 1.0],
               "booth": [0, 60, 0.46, 0.5], "diner_ext": [0, -20, 0.9, 1.0], "plaque": [0, 0, 1.15, 1.3],
               "sink": [0, 50, 1.0, 1.12], "cups": [0, 0, 1.0, 1.1], "chart": [0, 0, 1.0, 1.0], "phone": [0, 0, 1.0, 1.06],
               "news": [0, 0, 1.0, 1.08], "board": [0, 20, 1.0, 1.08],
               "portrait": [0, 40, 1.0, 1.08], "pair": [0, 40, 0.56, 0.6], "paper": [0, 10, 1.0, 1.05],
               "medal": [0, 20, 1.0, 1.15], "gunsight": [0, 10, 1.0, 1.0], "parachute": [0, 20, 1.0, 1.1]}


def frame(story, tl, f):
    t = f / FPS
    sh = next(s for s in reversed(tl["shots"]) if s["t0"] <= t + 1e-6)
    tl_ = t - sh["t0"]
    u = tl_ / max(1e-3, sh["t1"] - sh["t0"])
    a = sh
    cam = a.get("cam") or DEFAULT_CAM.get(a["scene"], [0, 6, 1.6, 1.7])
    if len(cam) == 4:
        cam = [cam[0], cam[1], cam[2], cam[0], cam[1], cam[3]]
    e = ease_out(u) if a.get("ease", True) else u
    cx = cam[0] + (cam[3] - cam[0]) * e
    cy = cam[1] + (cam[4] - cam[1]) * e
    z = cam[2] + (cam[5] - cam[2]) * e
    if a.get("punch", True):
        z *= 1 + 0.14 * (1 - ease_out(tl_ / 0.22))
    if "shake" in a.get("fx", []):
        amp = 3.0 * max(0.0, 1 - tl_ / 0.6)
        cx += amp * math.sin(t * 61)
        cy += amp * math.cos(t * 47)
    pal = PAL[a.get("pal", "day")]
    a["_t"] = tl_  # shot-local time for scene kits
    img = scenes.draw_scene(a["scene"], a, t, u, (cx, cy, z), pal)
    c = scenes.Cam(img, cx, cy, z)
    # paper text in world coords
    if a["scene"] == "paper":
        if a.get("mode", "ad") == "ad":
            x, y = c.p(-60, -88)
            pixfont.draw_text(img, "JAGERBLATT", x + 2, y + 3, 1, color=(239, 230, 207), outline=None, shadow=False)
            x, y = c.p(-52, 16)
            for j, ln in enumerate(a.get("lines", [])):
                pixfont.draw_text(img, ln, x, y + j * 10, 1, color=(40, 30, 24), outline=None, shadow=False)
        else:
            full = a.get("type", "")
            nch = int(len(full) * min(1, tl_ / max(0.3, a.get("type_time", 1.2))))
            x, y = c.p(-60, -60)
            for j, ln in enumerate(full[:nch].split("|")):
                pixfont.draw_text(img, ln, x, y + j * 18, 2, color=(30, 40, 80), outline=None, shadow=False)
    for fx in a.get("fx", []):
        if fx.startswith("ring"):
            _, rx, ry, rr = fx.split(":")
            pul = 1 + 0.12 * math.sin(t * 10)
            c.ring(float(rx), float(ry), float(rr) * pul, COL["red"], 1.6)
        if fx == "lines":
            d = c.d
            for i in range(14):
                y = int(scenes.hsh(i, 61) * H)
                x = int((scenes.hsh(i, 62) * 400 - t * 900) % 400) - 100
                d.line([(x, y), (x + 20 + int(30 * scenes.hsh(i, 63)), y)], fill=(255, 255, 255), width=1)
        if fx == "vignette":
            d = c.d
            for y in range(H):
                for x in (0, 1, W - 2, W - 1):
                    if (x + y) % 2 == 0:
                        d.point((x, y), fill=(0, 0, 0))
    if a.get("card"):
        scenes.draw_card(img, a["card"], y=a.get("card_y", 30))
    if a.get("title"):
        pixfont.draw_centered(img, a["title"], W // 2, 96, 5, max_w=W - 10, color=COL["yellow"])
    if a.get("flash", True) and tl_ < 2 / FPS and sh is not tl["shots"][0]:
        img = Image_blend_white(img, 0.35)
    # caption
    w = next((w for w in tl["words"] if w["t0"] <= t < w["t1"]), None)
    if w:
        s = w["w"].upper()
        pop = (t - w["t0"]) < 2 / FPS
        pixfont.draw_centered(img, s, W // 2, 214 - (3 if pop else 0), 3 if pop else 2, max_w=W - 12,
                              color=COL[w["col"]])
    return img


def Image_blend_white(img, k):
    from PIL import Image
    return Image.blend(img, Image.new("RGB", img.size, (255, 255, 255)), k)


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    opts = {a.split("=")[0]: (a.split("=") + [""])[1] for a in sys.argv[1:] if a.startswith("--")}
    story = json.load(open(args[0]))
    name = os.path.splitext(os.path.basename(args[0]))[0]
    os.makedirs(OUT, exist_ok=True)
    clips = tts(story["lines"], story.get("voice", "bm_george"), story.get("speed", 1.05))
    tlp = os.path.join(OUT, name + ".timeline.json")
    key = hashlib.md5(json.dumps(story, sort_keys=True).encode()).hexdigest()
    tl = None
    if os.path.exists(tlp):
        old = json.load(open(tlp))
        if old.get("key") == key:
            tl = old
    if tl is None:
        wt = align(clips, story["lines"])
        tl = build_timeline(story, clips, wt)
        tl["key"] = key
        json.dump(tl, open(tlp, "w"), indent=1)
    print(f"[shorts] {name}: {tl['total']:.1f} s, {len(tl['shots'])} shots, {len(tl['words'])} words")
    if "--still" in opts:  # one frame per given second(s) -> png
        for sec in opts["--still"].split(","):
            f = int(float(sec) * FPS)
            frame(story, tl, f).resize((W * 3, H * 3), 0).save(os.path.join(OUT, f"{name}_{sec}.png"))
        return
    wav = os.path.join(OUT, name + ".wav")
    write_wav(wav, mix(story, clips, tl))
    # srt
    with open(os.path.join(OUT, name + ".srt"), "w") as fsrt:
        def ts(x):
            return f"{int(x // 3600):02}:{int(x % 3600 // 60):02}:{int(x % 60):02},{int(x * 1000 % 1000):03}"
        for i, ln in enumerate(story["lines"]):
            ws = [w for w in tl["words"] if w["line"] == i]
            fsrt.write(f"{i + 1}\n{ts(ws[0]['t0'])} --> {ts(ws[-1]['t1'])}\n{ln['text']}\n\n")
    # loudness pass 1
    meas = subprocess.run(["ffmpeg", "-hide_banner", "-i", wav, "-af", "loudnorm=I=-14:TP=-1.5:LRA=11:print_format=json",
                           "-f", "null", "-"], capture_output=True, text=True).stderr
    j = json.loads(meas[meas.rindex("{"):meas.rindex("}") + 1])
    ln = (f"loudnorm=I=-14:TP=-1.5:LRA=11:measured_I={j['input_i']}:measured_TP={j['input_tp']}:"
          f"measured_LRA={j['input_lra']}:measured_thresh={j['input_thresh']}:offset={j['target_offset']}:linear=true")
    mp4 = os.path.join(OUT, name + ".mp4")
    nf = int(tl["total"] * FPS)
    p = subprocess.Popen(["ffmpeg", "-v", "error", "-y", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{W}x{H}",
                          "-r", str(FPS), "-i", "-", "-i", wav, "-vf", "scale=1080:1920:flags=neighbor",
                          "-af", ln + ",aresample=48000", "-c:v", "libx264", "-preset", "medium", "-crf", "16",
                          "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart",
                          "-shortest", mp4], stdin=subprocess.PIPE)
    for f in range(nf):
        p.stdin.write(frame(story, tl, f).tobytes())
        if f % 300 == 0:
            print(f"[shorts] frame {f}/{nf}", flush=True)
    p.stdin.close()
    p.wait()
    print(f"[shorts] wrote {os.path.relpath(mp4)}")


if __name__ == "__main__":
    main()
