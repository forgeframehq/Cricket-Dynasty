#!/usr/bin/env python3
"""Packs the intro film's WebP frames into one file the game draws itself (no video decoder on the phone).
Usage: ffmpeg -i intro.mp4 -vf "fps=20,scale=960:540" -c:v libwebp -quality 72 /tmp/fr/f_%03d.webp
       python3 dev/pack_intro.py /tmp/fr 20 assets/intro_film.bin
Layout: b"CBF1", u32 count, u32 fps, count x (u32 offset, u32 length), then the WebP bytes."""
import struct, sys, glob, os
src, fps, out = sys.argv[1], int(sys.argv[2]), sys.argv[3]
frames = [open(f, "rb").read() for f in sorted(glob.glob(os.path.join(src, "*.webp")))]
head = 12 + 8 * len(frames)
idx, data, off = b"", b"", head
for fr in frames:
    idx += struct.pack("<II", off, len(fr))
    data += fr
    off += len(fr)
open(out, "wb").write(b"CBF1" + struct.pack("<II", len(frames), fps) + idx + data)
print(len(frames), "frames,", off, "bytes")
