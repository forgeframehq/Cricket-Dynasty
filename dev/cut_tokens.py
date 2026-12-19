import numpy as np
from PIL import Image, ImageFilter
import sys
src = Image.open(sys.argv[1] if len(sys.argv) > 1 else '/mnt/project-files/cricket-dynasty/art/tokens_sheet.png').convert('RGB')
a = np.asarray(src).astype(np.int16)
names = ['plain','ball','glove','bat']
segs = [(45,500),(589,1042),(1131,1585),(1674,2128)]
out = '/home/user/cricket-dynasty/assets/tokens/'
import os; os.makedirs(out, exist_ok=True)
for n,(x0,x1) in zip(names,segs):
    c = a[120:632, x0-16:x1+16]
    r,g,b = c[...,0],c[...,1],c[...,2]
    # magenta-ness: how much r,b exceed g
    mg = np.minimum(r,b) - g
    alpha = np.clip(1.0 - (mg - 40) / 80.0, 0, 1)      # mg>=120 -> 0, mg<=40 -> 1
    # despill: pull r,b down toward g where tinted
    sp = np.clip(mg, 0, None)
    rr = r - sp*0.85*(1-alpha*0.0); bb = b - sp*0.85
    rgb = np.stack([np.clip(rr,0,255), g, np.clip(bb,0,255)], -1)
    rgb = np.where(alpha[...,None] > 0.98, c, rgb)
    lum = (0.3*c[...,0]+0.59*c[...,1]+0.11*c[...,2])
    sat = c.max(-1) - c.min(-1)
    h, w = lum.shape
    yy, xx = np.mgrid[0:h, 0:w]
    # enamel face = top ellipse of the puck; find from grey pixels
    grey = (sat < 18) & (lum > 140) & (lum < 222) & (alpha > 0.99)
    ys, xs = np.nonzero(grey)
    cy, cx = np.median(ys), np.median(xs)
    m = grey.astype(np.float32)
    # keep only the face region: within an ellipse fitted to grey pixel spread
    ry = np.percentile(np.abs(ys-cy), 97)+4; rx = np.percentile(np.abs(xs-cx), 97)+4
    ell = ((yy-cy)/ry)**2 + ((xx-cx)/rx)**2 <= 1
    m = m*ell
    mi = Image.fromarray((m*255).astype(np.uint8)).filter(ImageFilter.MinFilter(9)).filter(ImageFilter.MaxFilter(11))
    # keep only the face: the region joined to the top of the face
    from PIL import ImageDraw
    mb = mi.point(lambda v: 255 if v>127 else 0)
    seed=(int(cx), int(cy-ry*0.7))
    for dx in range(0,60,3):
        if mb.getpixel((seed[0]+dx,seed[1]))==255: seed=(seed[0]+dx,seed[1]); break
    ImageDraw.floodfill(mb, seed, 128)
    face = mb.point(lambda v: 255 if v==128 else 0)
    # fill the holes the icon leaves: flood the outside from a corner, the rest is face
    fb = face.copy(); ImageDraw.floodfill(fb, (0,0), 128)
    face = fb.point(lambda v: 0 if v==128 else 255).filter(ImageFilter.MinFilter(3))
    # the embossed white icon (and the brightest gloss) stay white: bright pixels, closed so
    # the icon's own shading inside it is kept too
    br = Image.fromarray(((lum >= 224) * 255).astype(np.uint8))
    icon = br.filter(ImageFilter.MaxFilter(7)).filter(ImageFilter.MinFilter(7)).filter(ImageFilter.MaxFilter(3))
    mi = Image.fromarray((np.asarray(face)/255.0*(1-np.asarray(icon)/255.0)*255).astype(np.uint8))
    mi = mi.filter(ImageFilter.GaussianBlur(1.5))
    rgba = np.dstack([rgb.astype(np.uint8), (alpha*255).astype(np.uint8)])
    im = Image.fromarray(rgba, 'RGBA')
    # crop to alpha bbox, then shrink to 160 px wide
    bb_ = im.getbbox(); im = im.crop(bb_); mi = mi.crop(bb_)
    W = 96; H = round(im.height*W/im.width)
    im = im.resize((W,H), Image.LANCZOS); mi = mi.resize((W,H), Image.LANCZOS)
    im.save(out+f'token_{n}.png'); mi.save(out+f'token_{n}_mask.png')
    print(n, im.size, 'face', cx, cy, rx, ry, 'mask cover', float(np.asarray(mi).mean()/255))
