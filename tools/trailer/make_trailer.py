#!/usr/bin/env python3
"""Cuts a game trailer from a Movie Maker recording (tools/trailer/capture.sh) and a plan file.

    python3 tools/trailer/make_trailer.py --plan tools/trailer/cricket_boss_plan.json \
        --rec /tmp/trailer --out /tmp/trailer/CricketBoss_Trailer.mp4 [--vo-dir DIR] [--music FILE]

What it does
- Voiceover: one line per section. If --vo-dir holds sNN.wav (NN = section number, 00 first) it is used as is,
  so lines recorded or generated elsewhere (VoiceStudio, a real voice actor) drop straight in. Otherwise the line
  is spoken by Kokoro (Apache-2.0 open model, runs on the CPU, `pip install kokoro-onnx soundfile`, model files
  from github.com/thewh1teagle/kokoro-onnx releases "model-files-v1.0", put in KOKORO_DIR, default /tmp/kok).
- Video: each shot is cut from raw.avi by the frame marks in cues.json; a section is stretched if its line is
  longer than its shots. Captions and the studio/end cards are drawn with the game's own Barlow fonts.
- Music: --music FILE (any audio; looped/trimmed, faded) or, by default, an original drum-and-bass bed made in
  code (no samples, nothing to licence). Music ducks under the voice; the mix is levelled to -14 LUFS (YouTube).
Needs ffmpeg, numpy, Pillow.
"""
import argparse, json, os, subprocess, sys, tempfile, wave
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
FONTS = os.path.join(ROOT, "assets", "fonts")
SR = 48000
GOLD = (255, 196, 46)


def font(name, size):
    return ImageFont.truetype(os.path.join(FONTS, name), size)


def run(cmd):
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0:
        sys.exit("command failed: " + " ".join(cmd) + "\n" + r.stderr[-2000:])


# ---------------------------------------------------------------- audio helpers

def read_wav(path):
    """Any audio file -> mono float32 at SR (through ffmpeg, so mp3/ogg/flac work too)."""
    r = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-f", "f32le", "-ac", "1", "-ar", str(SR), "-"],
                       capture_output=True, check=True)
    return np.frombuffer(r.stdout, dtype=np.float32).copy()


def write_wav(path, x, ch=1):
    x = np.clip(x, -1, 1)
    with wave.open(path, "wb") as w:
        w.setnchannels(ch)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())


def kokoro_line(text, voice, lang, speed, path):
    from kokoro_onnx import Kokoro
    d = os.environ.get("KOKORO_DIR", "/tmp/kok")
    if not hasattr(kokoro_line, "k"):
        kokoro_line.k = Kokoro(os.path.join(d, "kokoro-v1.0.onnx"), os.path.join(d, "voices-v1.0.bin"))
    import soundfile as sf
    s, sr = kokoro_line.k.create(text, voice=voice, speed=speed, lang=lang)
    sf.write(path, s, sr)


# ---------------------------------------------------------------- the music bed (made in code)

def onepole_lp(x, cutoff):
    a = np.exp(-2 * np.pi * cutoff / SR)
    from scipy.signal import lfilter  # noqa: F401  (scipy optional; fallback below)
    return lfilter([1 - a], [1, -a], x)


def lp(x, cutoff):
    try:
        return onepole_lp(x, cutoff)
    except ImportError:
        # cheap fallback: moving average of about one period of the cutoff
        n = max(1, int(SR / cutoff / 2))
        return np.convolve(x, np.ones(n) / n, mode="same")


def music_bed(total, starts, bpm, drums_from, end_at, seed=7):
    """An original trailer bed: pad + bass from the start, drums and a dhol-style tom pattern from drums_from,
    an impact on every section start, everything stops into a final hit and ring-out at end_at."""
    rng = np.random.default_rng(seed)
    n = int(total * SR)
    out = np.zeros(n, np.float32)
    beat = 60.0 / bpm
    t_all = np.arange(n) / SR

    def add(at, sig, gain=1.0):
        i = int(at * SR)
        if i >= n:
            return
        j = min(n, i + len(sig))
        out[i:j] += sig[: j - i] * gain

    # chords: A minor, F, C, G (one bar each)
    roots = [55.0, 43.65, 65.41, 49.0]
    chords = [[220, 261.6, 329.6], [174.6, 220, 261.6], [196, 261.6, 329.6], [196, 246.9, 293.7]]
    bar = beat * 4
    # pad: detuned saws, low-passed, swelling per bar
    pad = np.zeros(n, np.float32)
    for b in range(int(end_at / bar) + 1):
        a, e = b * bar, min((b + 1) * bar, end_at + 3.0)
        i0, i1 = int(a * SR), min(n, int(e * SR))
        tt = np.arange(i1 - i0) / SR
        env = np.minimum(1, tt / 0.6) * np.minimum(1, (e - a - tt) / 0.4).clip(0, 1)
        for f in chords[b % 4]:
            for det in (-0.25, 0.25):
                ph = (f + det) * tt
                pad[i0:i1] += (2 * (ph % 1) - 1) * env * 0.035
    out += lp(pad, 1400).astype(np.float32)
    # bass: eighth-note pulse on the root
    bt = np.arange(int(beat / 2 * SR * 0.9)) / SR
    for k in range(int(end_at / (beat / 2))):
        at = k * beat / 2
        f = roots[int(at / bar) % 4]
        sig = (2 * ((f * bt) % 1) - 1) * np.exp(-bt * 7)
        add(at, lp(sig, 380).astype(np.float32), 0.38 if at >= drums_from else 0.18)
    # drums
    kt = np.arange(int(0.45 * SR)) / SR
    kick = np.sin(2 * np.pi * (45 * kt + (120 - 45) / 28 * (1 - np.exp(-28 * kt)))) * np.exp(-kt * 9)
    st = np.arange(int(0.25 * SR)) / SR
    snare = rng.standard_normal(len(st)) * np.exp(-st * 22)
    snare = snare - lp(snare, 900) + 0.4 * np.sin(2 * np.pi * 190 * st) * np.exp(-st * 30)
    ht = np.arange(int(0.05 * SR)) / SR
    hat = rng.standard_normal(len(ht)) * np.exp(-ht * 90)
    hat = hat - lp(hat, 6000)
    tt_ = np.arange(int(0.3 * SR)) / SR
    tom = np.sin(2 * np.pi * (150 * tt_ + 60 / 18 * (1 - np.exp(-18 * tt_)))) * np.exp(-tt_ * 14)
    dha = np.sin(2 * np.pi * 330 * tt_) * np.exp(-tt_ * 30) * 0.5
    tom_pat = [0, 0.75, 1.5, 2, 2.75, 3.25, 3.5]
    t = drums_from
    while t < end_at - 1e-6:
        for q in range(4):
            at = t + q * beat
            if at >= end_at:
                break
            add(at, kick.astype(np.float32), 0.85)
            if q in (1, 3):
                add(at, snare.astype(np.float32), 0.35)
            add(at + beat / 2, hat.astype(np.float32), 0.12)
            add(at, hat.astype(np.float32), 0.07)
        for p in tom_pat:
            add(t + p * beat, tom.astype(np.float32), 0.32)
            add(t + p * beat + beat / 4, dha.astype(np.float32), 0.12)
        t += bar
    # riser into the drums
    rl = min(drums_from, 2.0)
    rt = np.arange(int(rl * SR)) / SR
    riser = rng.standard_normal(len(rt)) * (rt / rl) ** 2
    add(drums_from - rl, (riser - lp(riser, 2000) * 0.5).astype(np.float32), 0.10)
    # impacts
    it = np.arange(int(2.5 * SR)) / SR
    boom = np.sin(2 * np.pi * (38 * it + 50 / 6 * (1 - np.exp(-6 * it)))) * np.exp(-it * 2.2)
    crash = rng.standard_normal(len(it)) * np.exp(-it * 3)
    crash = crash - lp(crash, 3000)
    for s in starts:
        if s > 0.1:
            add(s, (boom * 0.55 + crash * 0.08).astype(np.float32))
    add(end_at, (boom * 0.9 + crash * 0.15).astype(np.float32))
    # final ring: the tonic chord, long
    rt2 = np.arange(int(max(0.1, total - end_at) * SR)) / SR
    ring = sum(np.sin(2 * np.pi * f * rt2) for f in (110, 220, 261.6, 329.6)) * np.exp(-rt2 * 0.7) * 0.06
    add(end_at, ring.astype(np.float32))
    return out / max(1e-6, np.abs(out).max()) * 0.8


# ---------------------------------------------------------------- pictures

def caption_png(text, size, path):
    w, h = size
    im = Image.new("RGBA", size, (0, 0, 0, 0))
    if text:
        f = font("BarlowCondensed-ExtraBold.ttf", int(h * 0.058))
        d = ImageDraw.Draw(im)
        tw = d.textlength(text, font=f)
        pad = int(h * 0.025)
        x0, y1 = int(w * 0.05), int(h * 0.90)
        bh = int(h * 0.058) + pad * 2
        box = Image.new("RGBA", (int(tw + pad * 3 + 14), bh), (8, 12, 26, 225))
        bd = ImageDraw.Draw(box)
        bd.rectangle([0, 0, 13, bh], fill=GOLD + (255,))
        bd.text((14 + pad * 1.5, pad * 0.55), text, font=f, fill=(255, 255, 255, 255))
        # lean like the game's panels
        box = box.transform((box.width + bh // 4, bh), Image.AFFINE, (1, 0.25, -bh * 0.25, 0, 1, 0), Image.BICUBIC)
        im.alpha_composite(box, (x0, y1 - bh))
    im.save(path)


def card_png(kind, plan, size, path):
    w, h = size
    bg = Image.open(os.path.join(ROOT, "assets", "title_bg.jpg")).convert("RGB")
    s = max(w / bg.width, h / bg.height)
    bg = bg.resize((int(bg.width * s + 1), int(bg.height * s + 1)), Image.LANCZOS)
    bg = bg.crop(((bg.width - w) // 2, (bg.height - h) // 2, (bg.width - w) // 2 + w, (bg.height - h) // 2 + h))
    if kind == "studio":
        im = Image.new("RGB", size, (0, 0, 0))
        logo = Image.open(os.path.join(ROOT, "assets", "forgeframe.png")).convert("RGBA")
        lh = int(h * 0.42)
        logo = logo.resize((int(logo.width * lh / logo.height), lh), Image.LANCZOS)
        im.paste(logo, ((w - logo.width) // 2, int(h * 0.22)), logo)
        d = ImageDraw.Draw(im)
        f = font("BarlowCondensed-SemiBold.ttf", int(h * 0.045))
        t = "FORGEFRAME PRESENTS"
        d.text(((w - d.textlength(t, font=f)) / 2, int(h * 0.70)), t, font=f, fill=(220, 220, 230))
        im.save(path)
        return
    im = bg.filter(ImageFilter.GaussianBlur(3))
    dark = Image.new("RGB", size, (4, 6, 16))
    im = Image.blend(im, dark, 0.55)
    d = ImageDraw.Draw(im)
    f1 = font("BarlowCondensed-ExtraBold.ttf", int(h * 0.19))
    f2 = font("BarlowCondensed-ExtraBold.ttf", int(h * 0.12))
    f3 = font("BarlowCondensed-SemiBold.ttf", int(h * 0.05))
    f4 = font("Barlow-Medium.ttf", int(h * 0.022))
    t1, t2 = "CRICKET BOSS", "2027"
    y = int(h * 0.20)
    d.text(((w - d.textlength(t1, font=f1)) / 2, y), t1, font=f1, fill=(255, 255, 255))
    d.text(((w - d.textlength(t2, font=f2)) / 2, y + int(h * 0.20)), t2, font=f2, fill=GOLD)
    y2 = y + int(h * 0.36)
    for line in plan.get("end_lines", []):
        d.text(((w - d.textlength(line, font=f3)) / 2, y2), line, font=f3, fill=(230, 232, 240))
        y2 += int(h * 0.07)
    fp = plan.get("fine_print", "")
    d.text(((w - d.textlength(fp, font=f4)) / 2, int(h * 0.92)), fp, font=f4, fill=(160, 165, 180))
    im.save(path)


# ---------------------------------------------------------------- main

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--plan", required=True)
    ap.add_argument("--rec", default="/tmp/trailer", help="folder with raw.avi and cues.json")
    ap.add_argument("--out", required=True)
    ap.add_argument("--vo-dir", default="", help="sNN.wav files to use instead of Kokoro")
    ap.add_argument("--music", default="", help="music file; default: the code-made bed")
    ap.add_argument("--music-gain", type=float, default=0.8)
    a = ap.parse_args()
    plan = json.load(open(a.plan))
    W, H = plan.get("size", [1920, 1080])
    fps = plan.get("fps", 30)
    rec_fps = plan.get("rec_fps", fps)
    cues = {c["tag"]: c for c in json.load(open(os.path.join(a.rec, "cues.json")))}
    raw = os.path.join(a.rec, "raw.avi")
    tmp = tempfile.mkdtemp(prefix="trailer_")
    print("work folder", tmp)

    # 1. voice lines and section lengths
    secs = []
    t = 0.0
    for i, s in enumerate(plan["sections"]):
        vo_len, vo_path = 0.0, ""
        if s.get("vo"):
            given = os.path.join(a.vo_dir, "s%02d.wav" % i) if a.vo_dir else ""
            vo_path = given if given and os.path.exists(given) else os.path.join(tmp, "s%02d.wav" % i)
            if vo_path != given:
                kokoro_line(s["vo"], plan.get("voice", "bm_george"), plan.get("voice_lang", "en-gb"),
                            plan.get("voice_speed", 1.0), vo_path)
            vo_len = len(read_wav(vo_path)) / SR
        base = s.get("secs", sum(d for _, d in s.get("shots", [])))
        need = vo_len + 0.6
        scale = max(1.0, need / base) if base > 0 else 1.0
        secs.append({"i": i, "start": t, "len": base * scale, "scale": scale, "vo": vo_path, "vo_len": vo_len, "s": s})
        t += base * scale
    total = t
    print("trailer length %.1f s" % total)

    # 2. video pieces
    pieces = []
    for sc in secs:
        s = sc["s"]
        cap = os.path.join(tmp, "cap%02d.png" % sc["i"])
        caption_png(s.get("caption", ""), (W, H), cap)
        if s.get("card"):
            png = os.path.join(tmp, "card%02d.png" % sc["i"])
            card_png(s["card"], plan, (W, H), png)
            outp = os.path.join(tmp, "p%02d_card.mp4" % sc["i"])
            d = sc["len"]
            fade_out = 0.6 if sc is secs[-1] else 0.25
            run(["ffmpeg", "-v", "error", "-y", "-loop", "1", "-framerate", str(fps), "-i", png, "-t", "%.3f" % d,
                 "-vf", "zoompan=z='1+0.04*on/(%d)':d=1:x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':s=%dx%d:fps=%d,"
                        "fade=in:st=0:d=0.35,fade=out:st=%.3f:d=%.2f" % (int(d * fps), W, H, fps, d - fade_out, fade_out),
                 "-c:v", "libx264", "-preset", "veryfast", "-crf", "18", "-pix_fmt", "yuv420p", outp])
            pieces.append(outp)
            continue
        for k, (tag, dur) in enumerate(s["shots"]):
            c = cues[tag]
            d = dur * sc["scale"]
            have = (c["end"] - c["start"]) / rec_fps
            pad = max(0.0, d - have)
            outp = os.path.join(tmp, "p%02d_%d.mp4" % (sc["i"], k))
            vf = "[0:v]scale=%d:%d,setsar=1,fps=%d%s[v];[v][1:v]overlay=0:0" % (
                W, H, fps, (",tpad=stop_mode=clone:stop_duration=%.3f" % pad) if pad > 0 else "")
            run(["ffmpeg", "-v", "error", "-y", "-ss", "%.3f" % (c["start"] / rec_fps), "-i", raw, "-i", cap,
                 "-filter_complex", vf, "-t", "%.3f" % d, "-an",
                 "-c:v", "libx264", "-preset", "veryfast", "-crf", "18", "-pix_fmt", "yuv420p", outp])
            pieces.append(outp)
    lst = os.path.join(tmp, "list.txt")
    open(lst, "w").write("".join("file '%s'\n" % p for p in pieces))
    video = os.path.join(tmp, "video.mp4")
    run(["ffmpeg", "-v", "error", "-y", "-f", "concat", "-safe", "0", "-i", lst, "-c", "copy", video])
    total = float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", video],
                                 capture_output=True, text=True).stdout)

    # 3. audio: voice track, music, ducking
    n = int(total * SR)
    vo = np.zeros(n, np.float32)
    for sc in secs:
        if sc["vo"]:
            x = read_wav(sc["vo"])
            x = x / max(1e-6, np.abs(x).max()) * 0.9
            i = int((sc["start"] + 0.25) * SR)
            j = min(n, i + len(x))
            vo[i:j] += x[: j - i]
    starts = [sc["start"] for sc in secs]
    end_at = secs[-1]["start"]
    if a.music:
        mus = read_wav(a.music)
        if len(mus) < n:
            mus = np.tile(mus, n // len(mus) + 1)
        mus = mus[:n]
        fade = np.ones(n, np.float32)
        fl = int(2.5 * SR)
        fade[-fl:] = np.linspace(1, 0, fl)
        fade[: int(0.8 * SR)] = np.linspace(0, 1, int(0.8 * SR))
        mus = mus * fade / max(1e-6, np.abs(mus).max()) * 0.8
    else:
        drums_from = secs[2]["start"] if len(secs) > 2 else 0.0
        mus = music_bed(total, starts, plan.get("bpm", 120), drums_from, end_at)
    # duck the music under the voice (smoothed envelope of the voice)
    env = np.abs(vo)
    k = int(0.25 * SR)
    env = np.convolve(env, np.ones(k) / k, mode="same")
    env = np.clip(env / (env.max() + 1e-6) * 4, 0, 1)
    duck = 1.0 - 0.55 * env
    mix = vo + mus * a.music_gain * duck
    premix = os.path.join(tmp, "mix.wav")
    write_wav(premix, mix / max(1e-6, np.abs(mix).max()) * 0.9)
    write_wav(os.path.join(tmp, "music.wav"), mus)
    write_wav(os.path.join(tmp, "voice.wav"), vo)

    # 4. final file
    run(["ffmpeg", "-v", "error", "-y", "-i", video, "-i", premix, "-map", "0:v", "-map", "1:a",
         "-af", "loudnorm=I=-14:TP=-1.5:LRA=11", "-ar", "48000",
         "-c:v", "copy", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", "-shortest", a.out])
    print("done:", a.out, "%.1f s" % total)


if __name__ == "__main__":
    main()
