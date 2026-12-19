#!/usr/bin/env python3
"""Cut a stadium sheet (3x2 grid, black gutters; panels 1-5 = levels 1-5, panel 6 black) into level images.
usage: cut_stadium.py SHEET.png N   -> assets/stadiums/s<N>_<level>.jpg"""
import sys
from PIL import Image
import numpy as np

src, n = sys.argv[1], int(sys.argv[2])
im = Image.open(src).convert("RGB")
a = np.asarray(im).astype(np.int16)
lum = a.mean(axis=2)


def runs(dark):
    # bright stretches between dark gutter lines
    out, start = [], None
    for i, d in enumerate(list(dark) + [True]):
        if not d and start is None:
            start = i
        elif d and start is not None:
            if i - start > 40:
                out.append((start, i))
            start = None
    return out


cols = runs(lum.mean(axis=0) < 10)
rows = runs(lum.mean(axis=1) < 10)
# the black sixth panel makes the last column too dark in row 2: work out the grid from the top row
if len(cols) < 3:
    top = lum[: im.height // 2]
    cols = runs(top.mean(axis=0) < 10)
if len(rows) < 2:
    left = lum[:, : im.width // 3]
    rows = runs(left.mean(axis=1) < 10)
assert len(cols) >= 3 and len(rows) >= 2, (cols, rows)
level = 1
for r in rows[:2]:
    for c in cols[:3]:
        if level > 5:
            break
        box = (c[0] + 2, r[0] + 2, c[1] - 2, r[1] - 2)
        im.crop(box).save("assets/stadiums/s%d_%d.jpg" % (n, level), quality=86)
        level += 1
print("cut", level - 1, "panels", cols, rows)
