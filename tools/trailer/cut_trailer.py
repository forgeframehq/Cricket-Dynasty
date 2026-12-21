#!/usr/bin/env python3
"""Cinematic trailer cutter: a timeline of film clips (e.g. Grok videos), game shots, big text and the logo,
cut to a music track.

    python3 tools/trailer/cut_trailer.py --edit tools/trailer/cricket_boss_edit.json --rec /tmp/trailer \
        --out /tmp/trailer/CricketBoss_Trailer.mp4

The edit file lists events in order; each has "d" (seconds, or "beats": n at the edit's bpm) and a kind:
  {"kind": "clip", "file": "grok/tunnel.mp4", "in": 0.5, "speed": 0.7}   film clip, cover-cropped to 16:9 (never stretched)
  {"kind": "game", "tag": "drs", "in": 1.0, "zoom": 1.08}                 a shot from cues.json, slow push-in
  {"kind": "text", "text": "YOU MAKE THE CALLS", "sub": ""}               big white words on black
  {"kind": "logo", "file": "logo.png", "lines": ["COMING SOON ON ANDROID"]}
Any event can carry "over": "TEXT" to put words over the picture. A missing clip file becomes a labelled
placeholder, so a rough cut can be made before the art arrives. Paths are relative to --assets.
Audio: the music (looped if short, faded at the end) plus optional voice lines {"vo": "file.wav", "at": seconds}.
"""
import argparse, json, os, subprocess, sys, tempfile
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
FONTS = os.path.join(ROOT, "assets", "fonts")
GOLD = (255, 196, 46)


def font(name, size):
    return ImageFont.truetype(os.path.join(FONTS, name), size)


def run(cmd):
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0:
        sys.exit("command failed: " + " ".join(cmd) + "\n" + r.stderr[-2500:])


def dur_of(path):
    return float(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", path],
                                capture_output=True, text=True).stdout or 0)


def words_png(text, sub, size, path, bg=False, scale=1.0):
    w, h = size
    im = Image.new("RGBA", size, (0, 0, 0, 255 if bg else 0))
    d = ImageDraw.Draw(im)
    f = font("BarlowCondensed-ExtraBold.ttf", int(h * 0.13 * scale))
    lines = text.split("\n")
    lh = int(h * 0.14 * scale)
    y = (h - lh * len(lines)) // 2 - (int(h * 0.03) if sub else 0)
    for ln in lines:
        tw = d.textlength(ln, font=f)
        if not bg:
            # soft shadow so words read over bright footage
            for dx, dy in ((4, 4), (-2, 2), (2, -2)):
                d.text(((w - tw) / 2 + dx, y + dy), ln, font=f, fill=(0, 0, 0, 160))
        d.text(((w - tw) / 2, y), ln, font=f, fill=(255, 255, 255, 255))
        y += lh
    if sub:
        f2 = font("BarlowCondensed-SemiBold.ttf", int(h * 0.05))
        tw = d.textlength(sub, font=f2)
        d.text(((w - tw) / 2, y + int(h * 0.01)), sub, font=f2, fill=GOLD + (255,))
    im.save(path)


def logo_png(ev, assets, size, path):
    w, h = size
    im = Image.new("RGB", size, (3, 5, 14))
    d = ImageDraw.Draw(im)
    lf = os.path.join(assets, ev.get("file", "")) if ev.get("file") else ""
    y = int(h * 0.12)
    if lf and os.path.exists(lf):
        lg = Image.open(lf).convert("RGBA")
        bbox = lg.getbbox()
        lg = lg.crop(bbox) if bbox else lg
        s = min(w * 0.62 / lg.width, h * 0.56 / lg.height)
        lg = lg.resize((int(lg.width * s), int(lg.height * s)), Image.LANCZOS)
        im.paste(lg, ((w - lg.width) // 2, y), lg)
        y += lg.height + int(h * 0.04)
    else:
        f1 = font("BarlowCondensed-ExtraBold.ttf", int(h * 0.19))
        f2 = font("BarlowCondensed-ExtraBold.ttf", int(h * 0.12))
        for t, f, c in (("CRICKET BOSS", f1, (255, 255, 255)), ("2027", f2, GOLD)):
            d.text(((w - d.textlength(t, font=f)) / 2, y), t, font=f, fill=c)
            y += int(f.size * 1.05)
        y += int(h * 0.03)
    f3 = font("BarlowCondensed-SemiBold.ttf", int(h * 0.05))
    for ln in ev.get("lines", []):
        d.text(((w - d.textlength(ln, font=f3)) / 2, y), ln, font=f3, fill=(230, 232, 240))
        y += int(h * 0.07)
    fp = ev.get("fine", "")
    if fp:
        f4 = font("Barlow-Medium.ttf", int(h * 0.022))
        d.text(((w - d.textlength(fp, font=f4)) / 2, int(h * 0.93)), fp, font=f4, fill=(150, 155, 170))
    im.save(path)


ENC = ["-c:v", "libx264", "-preset", "veryfast", "-crf", "17", "-pix_fmt", "yuv420p", "-an"]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--edit", required=True)
    ap.add_argument("--rec", default="/tmp/trailer")
    ap.add_argument("--assets", default="/mnt/project-files/cricket-dynasty/trailer")
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    ed = json.load(open(a.edit))
    W, H = ed.get("size", [1920, 1080])
    fps = ed.get("fps", 30)
    beat = 60.0 / ed.get("bpm", 120)
    cues = {}
    cf = os.path.join(a.rec, "cues.json")
    if os.path.exists(cf):
        cues = {c["tag"]: c for c in json.load(open(cf))}
    raw = os.path.join(a.rec, "raw.avi")
    tmp = tempfile.mkdtemp(prefix="cut_")
    print("work folder", tmp)
    grade = ed.get("grade", "eq=contrast=1.08:saturation=1.1,vignette=PI/5")
    pieces, t = [], 0.0
    for i, ev in enumerate(ed["events"]):
        d = ev["d"] if "d" in ev else ev["beats"] * beat
        nf = max(1, round(d * fps))
        d = nf / fps
        outp = os.path.join(tmp, "e%03d.mp4" % i)
        over = ""
        if ev.get("over"):
            op = os.path.join(tmp, "o%03d.png" % i)
            words_png(ev["over"], ev.get("sub", ""), (W, H), op, bg=False, scale=ev.get("scale", 0.8))
            over = op
        k = ev["kind"]
        fade = ""
        if ev.get("fade_in"):
            fade += ",fade=in:st=0:d=%.2f" % ev["fade_in"]
        if ev.get("fade_out"):
            fade += ",fade=out:st=%.3f:d=%.2f" % (d - ev["fade_out"], ev["fade_out"])
        if k == "clip":
            f = os.path.join(a.assets, ev["file"])
            if not os.path.exists(f):
                ph = os.path.join(tmp, "ph%03d.png" % i)
                words_png("[ %s ]" % ev.get("label", ev["file"]), "film clip goes here", (W, H), ph, bg=True, scale=0.45)
                src = ["-loop", "1", "-framerate", str(fps), "-i", ph]
                chain = "[0:v]scale=%d:%d,setsar=1%s" % (W, H, fade)
            else:
                sp = ev.get("speed", 1.0)
                src = ["-ss", "%.3f" % ev.get("in", 0.0), "-i", f]
                # cover-crop to 16:9, never stretch; slow motion by stretching timestamps with frame blending
                chain = ("[0:v]scale=%d:%d:force_original_aspect_ratio=increase,crop=%d:%d,setsar=1,setpts=PTS/%.3f,"
                         "fps=%d%s,%s" % (W, H, W, H, sp, fps, ",minterpolate=fps=%d:mi_mode=blend" % fps if sp < 0.95 else "", grade))
                chain += fade
                if ev.get("tpad", True):
                    chain += ",tpad=stop_mode=clone:stop_duration=%.2f" % d
        elif k == "game":
            c = cues[ev["tag"]]
            z = ev.get("zoom", 1.06)
            src = ["-ss", "%.3f" % (c["start"] / fps + ev.get("in", 0.0)), "-i", raw]
            # slow push-in toward a focus point (fx, fy as 0-1 of the frame)
            fx, fy = ev.get("fx", 0.5), ev.get("fy", 0.5)
            chain = ("[0:v]scale=%d:%d,setsar=1,tpad=stop_mode=clone:stop_duration=%.2f,"
                     "zoompan=z='1+(%.4f)*on/%d':d=1:x='(iw-iw/zoom)*%.3f':y='(ih-ih/zoom)*%.3f':s=%dx%d:fps=%d%s"
                     % (W * 2, H * 2, d, z - 1, nf, fx, fy, W, H, fps, fade))
        elif k == "text":
            tp = os.path.join(tmp, "t%03d.png" % i)
            words_png(ev["text"], ev.get("sub", ""), (W, H), tp, bg=True, scale=ev.get("scale", 1.0))
            src = ["-loop", "1", "-framerate", str(fps), "-i", tp]
            chain = ("[0:v]zoompan=z='1.0+0.05*on/%d':d=1:x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':s=%dx%d:fps=%d%s"
                     % (nf, W, H, fps, fade))
        elif k == "logo":
            lp = os.path.join(tmp, "l%03d.png" % i)
            logo_png(ev, a.assets, (W, H), lp)
            src = ["-loop", "1", "-framerate", str(fps), "-i", lp]
            chain = ("[0:v]zoompan=z='1.08-0.08*min(1,on/%d)':d=1:x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':s=%dx%d:fps=%d%s"
                     % (max(1, int(fps * 0.35)), W, H, fps, fade))
        elif k == "black":
            src = ["-f", "lavfi", "-i", "color=c=black:s=%dx%d:r=%d" % (W, H, fps)]
            chain = "[0:v]null"
        else:
            sys.exit("unknown kind " + k)
        if over:
            src += ["-loop", "1", "-framerate", str(fps), "-i", over]
            chain += "[b];[1:v]format=rgba,fade=in:st=0:d=0.12:alpha=1[o];[b][o]overlay=0:0"
        run(["ffmpeg", "-v", "error", "-y"] + src + ["-filter_complex", chain + ",format=yuv420p[v]", "-map", "[v]",
             "-frames:v", str(nf), "-r", str(fps)] + ENC + [outp])
        pieces.append(outp)
        print("%6.2f  %-5s %s" % (t, k, ev.get("tag") or ev.get("file") or ev.get("text", "")))
        t += d
    lst = os.path.join(tmp, "list.txt")
    open(lst, "w").write("".join("file '%s'\n" % p for p in pieces))
    video = os.path.join(tmp, "video.mp4")
    run(["ffmpeg", "-v", "error", "-y", "-f", "concat", "-safe", "0", "-i", lst, "-c", "copy", video])
    total = dur_of(video)
    # audio: music looped to length with a tail fade, voice lines on top with the music dipped under them
    mus = os.path.join(a.assets, ed["music"])
    inputs = ["-stream_loop", "-1", "-i", mus]
    flt = "[1:a]atrim=0:%.3f,afade=t=out:st=%.3f:d=%.2f,volume=%.2f[m]" % (
        total, max(0, total - ed.get("music_fade", 1.5)), ed.get("music_fade", 1.5), ed.get("music_gain", 1.0))
    vos = ed.get("vo", [])
    if vos:
        mix = []
        for j, v in enumerate(vos):
            inputs += ["-i", os.path.join(a.assets, v["vo"])]
            ms = int(v["at"] * 1000)
            flt += ";[%d:a]adelay=%d|%d,volume=%.2f[v%d]" % (j + 2, ms, ms, v.get("gain", 1.0), j)
            mix.append("[v%d]" % j)
        flt += ";%samix=inputs=%d:normalize=0[vo];[vo]asplit[vo1][vo2];[m][vo1]sidechaincompress=threshold=0.05:ratio=6:release=400[md];" \
               "[md][vo2]amix=inputs=2:normalize=0[a0]" % ("".join(mix), len(mix))
    else:
        flt += ";[m]anull[a0]"
    flt += ";[a0]loudnorm=I=-14:TP=-1.5:LRA=11,aresample=48000[a]"
    run(["ffmpeg", "-v", "error", "-y", "-i", video] + inputs + ["-filter_complex", flt, "-map", "0:v", "-map", "[a]",
         "-c:v", "copy", "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", "-t", "%.3f" % total, a.out])
    print("done:", a.out, "%.1f s" % total)


if __name__ == "__main__":
    main()
