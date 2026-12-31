"""Draw the three daylight parallax planes. Run with Python, Pillow and NumPy."""

from pathlib import Path
from math import sin, cos, exp
from random import Random

import numpy as np
from PIL import Image, ImageDraw


ART = Path(__file__).resolve().parents[1] / "art"
ART.mkdir(exist_ok=True)
SUN = 474
OFFSET = 192
W, H = 1024, 280


def rgb(s):
    return np.array(tuple(bytes.fromhex(s)), float)


def blend(a, b, t):
    t = np.clip(t, 0, 1)
    return a * (1 - t) + b * t


def ramp(palette, values):
    return np.stack([np.interp(values, list(palette), c)
                     for c in zip(*(rgb(v) for v in palette.values()))], -1)


def sky():
    r = Random(113)
    y, x = np.indices((360, 640))
    d = np.hypot(x - SUN, y - 76)
    blue = ramp({0: '408acb', 39: '63b8df', 73: '9ed9e4',
                 105: 'ffe4ac', 129: 'ffb991', 190: 'f49283'}, y // 3 * 3)
    glow = .5 * np.exp(-d / 94) + .65 * np.exp(-d / 26)
    blue = blend(blue, rgb('ffdf90'), (np.round(glow * 28) / 28)[..., None])
    for radius, opacity in [(54, .07), (37, .12), (28, .16), (23, .45), (20, 1)]:
        blue[d <= radius] = blend(blue[d <= radius], rgb('fff59c'), opacity)
    blue[d <= 18.2] = rgb('fffedc')
    image = Image.fromarray(blue.astype('uint8'))
    def puff(pen, cx, base, width, height, light):
        # Paint a scalloped crown, break up its underside into smaller lobes.
        toward = 1 if cx < SUN else -1
        for layer, tone in enumerate(light):
            rx = width - layer * (width // 12 + 1)
            ry = height - layer * (height // 16 + 1)
            if rx < 1 or ry < 1:
                break
            px = cx - toward * (width - rx)
            py = base + layer * (height // 7 + 1)
            pen.ellipse((px-rx, py-ry, px+rx, py+ry), '#' + tone)

    def cloud(cx, base, width, height, near=True):
        layer_image = Image.new('RGBA', image.size)
        pen = ImageDraw.Draw(layer_image)
        light = ['fff9d7', 'ffedbd', 'ffdbb4', 'f4c4b2', 'd9b9bc']
        if not near:
            light = ['fff1c2', 'ffe5b6', 'ffd2ad']
        for j in range(4):
            dx = r.randint(-width, width)
            left = cx + dx
            py = base - r.randrange(1, max(2, height//3))
            pen.line((left-16, py, left+r.randrange(5, 26), py), '#' + light[0])
        for layer in range(3):
            x0 = -width
            while x0 < width:
                f = max(.11, (1 - abs(x0 / width)) ** .65) * (.89+.23*sin((x0+cx)/12))
                h = max(2, round(height * f * r.uniform(.67, 1.25) * (.97 - .33*layer)))
                rad = max(3, int(h * r.uniform(.91, 1.5)))
                puff(pen, cx+x0, base + (layer-1)*height//9, rad, h, light[layer:])
                x0 += r.randint(max(2, rad//2), rad + 3)
        for j in range(5):
            px = cx + r.randint(-width, width//2)
            py = base + r.randint(-4, 2)
            pen.line((px, py, px + r.randint(9, width//2), py), '#' + light[r.randrange(3)])
        # Flat cloud bases and a few free-floating wisps.
        cutoff = np.interp(np.arange(640), np.arange(0,658,18),
                           [r.randint(0,4) for _ in range(0,658,18)])
        pen.polygon([(i,base+int(d)) for i,d in enumerate(cutoff)] +
                    [(639,359),(0,359)], (0,0,0,0))
        for j in range(3):
            px = cx + r.randint(-width, width//2)
            py = base + r.randint(4, 7)
            pen.line((px, py, px + r.randint(6, width//2), py), '#' + light[1])
        image.paste(layer_image, mask=layer_image)

    for c in [(51, 44, 74, 32), (285, 39, 36, 9, False),
              (596, 48, 85, 32), (230, 76, 81, 24), (32, 84, 78, 33),
              (378, 84, 50, 13, False), (559, 85, 59, 20, False),
              (476, 102, 92, 10, False)]:
        cloud(*c)
    return image


def noise(r, x, scale):
    knots = np.arange(-400, 1300, scale)
    return np.interp(x, knots, [r.uniform(-1, 1) for _ in knots])


def mountains():
    r = Random(73)
    canvas = np.zeros((H, W, 4), dtype='uint8')
    slate = np.array([rgb(c) for c in ('4267a2', '5683b5', '6a9bc2',
                                       '96bbc9', 'e4bdad', 'ffd5a0')])
    snow = np.array([rgb(c) for c in ('80a6cf', 'acc8da', 'd8dce1',
                                      'fff0d2', 'fff4d3', 'fffee2')])

    def peak(cx, top, span, haze):
        # Project fluted rock faces downwards from the crest.
        left = max(0, int(cx+OFFSET-2*span))
        clip = canvas[top:, left:int(cx+OFFSET+2*span)]
        y, x = np.indices(clip.shape[:2])
        dx = x + left - OFFSET - cx
        sign = 1 if cx < SUN else -1
        incline = (y+3) * span / (161-top)
        lean = sin(cx*2.19) * .33 + .14*cos(cx*1.2)
        spur = (np.maximum(0, np.sin(y/8 + cx)) * .21
                + np.maximum(0, np.cos(y/11 + cx*.5)) * .16)
        crack = noise(r, y, 7)*2.8 + noise(r, y, 3)*1.65 + noise(r, y, 1)
        bend = noise(r, dx + y*.68, 11)*3 + noise(r, dx-y*.7, 4)*1.6
        grain = noise(r, dx-y*.39, 2)*.8 + noise(r, dx+y, 3)
        u = ((sign*dx + (crack + bend*.48 + grain*.87) * np.minimum(y/7, 1))
             / incline - lean) / (.85 + spur)
        rim = noise(r, dx, 8)*.10 + noise(r, dx, 2)*.025
        mask = (np.abs(u) < .83 + rim + .25*y/(161-top))
        faces = np.digitize(u, [-.85,-.75,-.69,-.47,-.38,-.31,-.22,-.16,
                                -.09,.06,.13,.23,.33,.5,.58,.69,.86])
        tone = np.take([1,2,0,2,0,1,2,3,1,0,2,5,4,3,2,4,5,3], faces)
        stria = noise(r, u*63, 2) + grain*.61
        tone = np.clip(tone + (stria > .84) - (stria < -.89), 0, 5)
        cap = (161-top) * (.215 + noise(r, u*57, 11)*.12 + np.abs(u)*.119)
        cap += noise(r, dx, 4)*2.6 + noise(r, dx, 1)*1.6 + bend*.49
        stone = np.where((y < cap)[...,None], snow[tone], slate[tone])
        falloff = np.round(np.clip((y/(161-top)) * 1.1, 0, 1)*10)/10
        stone = blend(stone, rgb('78a8c7'), falloff[...,None]**1.6)
        stone = blend(stone, rgb('ffe3bb'), haze + .15 * falloff[...,None])
        stone = blend(stone, rgb('ffcf91'), .39*np.exp(-np.abs(x+left-OFFSET-SUN)/56)[...,None])
        clip[mask, :3] = stone[mask]
        clip[mask, 3] = 255

    canvas[139:, :] = [155, 192, 201, 255]
    for x in range(-213, 858, 45):
        peak(x, r.randrange(95,121), r.randrange(68,89), .63)
    for coords in [(-129,81,128), (34,85,90), (179,94,89), (229,81,108),
                   (274,98,75), (359,97,105), (394,104,83), (515,97,77),
                   (615,76,122), (782,93,80)]:
        peak(*coords, .34)
    for coords in [(-117,86,116), (-35,79,113), (87,81,111), (160,76,119),
                   (130,58,116), (51,99,81), (194,97,77), (277,101,103),
                   (317,92,106), (521,95,104), (576,72,119), (648,87,121),
                   (715,65,126), (819,86,116)]:
        peak(*coords, .06)
    # Close gaps under overhanging spurs before compositing with the sky.
    for row, above in zip(canvas[1:], canvas):
        clear = row[:, 3] == 0
        row[clear] = above[clear]
    return Image.fromarray(canvas)


def forest():
    r = Random(453)
    image = Image.new('RGBA', (W, H))
    pen = ImageDraw.Draw(image)
    xs = np.arange(W)-OFFSET

    def fir(x, y, h, c, lit):
        tip = y-h
        pen.line((x, tip, x, y), c)
        if h < 5:
            return
        scale = r.uniform(.15,.27)
        sign = 1 if x-OFFSET < SUN else -1
        for depth in range(2, h, max(2, h//6)):
            w = max(1, int(depth*scale + r.random()))
            low = tip + depth
            for side in (-1,1):
                outer = x+side*w
                pen.polygon([(x,low-w-2), (outer,low),
                             (x+side*(w//2),low), (x, low+1)], c)
                if side == sign and r.random() > .3:
                    pen.line((outer,low, outer-side*(w//2), low-w//2),lit)

    for layer, (base, relief, height, spacing, palette) in enumerate([
            (147, 26, 4, 1, ('639ac0','aad1c1','90bfc9')),
            (155, 29, 9, 2, ('437fa2','7eb3b0','81b7b7')),
            (163, 24, 14, 3, ('29718a','66a896','62a39d')),
            (175, 25, 19, 4, ('1b5971','418773','45917f')),
            (190, 24, 27, 6, ('15465d','3b8170','2b7065')),
            (210, 25, 34, 7, ('113c51','30634f','245c56'))]):
        floor = base - relief*(.5+.5*np.cos(xs/115+layer*.51-.64))
        floor += noise(r,xs,66)*7 + noise(r,xs,23)*3 + noise(r,xs,5)
        dark, shine, mist = map(rgb, palette)
        for i in range(W):
            y = int(floor[i])
            light = exp(-((xs[i]-440)/126)**2)*.47
            color = tuple(blend(dark, rgb('ffdd8d'), light).astype(int))
            pen.line((i,y,i,H),color)
        for i in range(0,W,spacing):
            hi = r.uniform(.41,1.24)
            y = int(floor[i]+height*.13)
            h = int(height*hi)
            light = exp(-((xs[i]-440)/126)**2)*.47
            c = blend(dark, mist, r.uniform(-.03,.42))
            c = tuple(blend(c,rgb('ffdd8d'),light).astype(int))
            lit = tuple(blend(shine,rgb('ffdd8d'),light).astype(int))
            fir(i+r.randint(0,spacing-1),y,h,c,lit)
    return image


if __name__ == '__main__':
    for name, plane in [('sky',sky), ('peaks',mountains), ('forest',forest)]:
        plane().save(ART / (name+'.png'))
