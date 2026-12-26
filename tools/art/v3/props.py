"""Furniture, rugs, small props and the extra hallway cast (v3)."""
import os
import numpy as np
from PIL import Image
from scipy import ndimage as nd
from paint import C, RAMP as R, INK, OUT, rng, pick, hx
from stage import pot, books, jar, globe


def desk(style, k):
    """36x30: top face 17 px, apron, metal legs. k picks what is lying on it."""
    c = C(36, 32, clear=True)
    q = R['oak'] if style == 'us' else [hx(x) for x in '#6b5238 #96754c #c4a06a #e2c28a #f4dcae #fff1d0'.split()]
    for x in (3, 29):
        c.r(x, 20, 4, 11, INK); c.r(x + 1, 20, 2, 10, R['metal'][3] if style == 'us' else R['leaf'][2])
    c.r(7, 22, 22, 5, hx('#4a3a46'))                 # knee space
    c.box(0, 2, 36, 15, 7, q)
    p, l = R['paper'], R['paper'][0]
    if k == 0:                                        # worksheet + pencil
        c.r(9, 5, 13, 9, l); c.r(9, 5, 12, 8, p[5]); c.r(11, 7, 7, 1, R['navy'][4]); c.r(11, 9, 8, 1, l); c.r(11, 11, 5, 1, l)
        c.r(24, 6, 1, 7, R['gold'][3]); c.r(24, 13, 1, 1, INK); c.r(24, 5, 1, 1, R['coral'][3])
    elif k == 1:                                      # open book
        c.r(8, 5, 20, 9, INK); c.r(9, 5, 9, 8, p[4]); c.r(18, 5, 9, 8, p[5]); c.r(17, 5, 1, 8, p[1])
        for i in range(3):
            c.r(10, 7 + i * 2, 6, 1, l); c.r(20, 7 + i * 2, 6, 1, l)
    elif k == 2:                                      # notebook + eraser
        c.r(7, 4, 12, 10, INK); c.r(8, 5, 10, 8, R['teal'][3]); c.r(8, 5, 2, 8, R['teal'][1]); c.r(12, 7, 5, 2, p[5])
        c.r(22, 8, 6, 3, R['coral'][4]); c.r(22, 8, 2, 3, R['navy'][4]); c.r(27, 5, 4, 1, R['leaf'][3])
    else:                                             # fraction strips
        for i, (n, r_) in enumerate(((2, 'coral'), (4, 'gold'), (3, 'teal'))):
            c.r(8, 4 + i * 4, 20, 3, R[r_][1]); 
            for j in range(n):
                c.r(8 + j * 20 // n, 4 + i * 4, 20 // n - 1, 3, R[r_][4 if j == 0 else 3])
    c.save('props/desk_%s_%d.png' % (style, k))


def chair(style):
    c = C(26, 24, clear=True)
    q = R['navy'] if style == 'us' else R['oak']
    for x in (4, 19):
        c.r(x, 14, 3, 10, INK); c.r(x + 1, 14, 1, 9, R['metal'][3])
    c.box(2, 8, 22, 6, 4, q)
    c.r(3, 0, 20, 7, INK); c.r(4, 1, 18, 5, q[3]); c.r(4, 1, 18, 1, q[5]); c.r(9, 3, 8, 1, q[1])
    c.save('props/chair_%s.png' % style)


def teacher_desk():
    c = C(72, 44, clear=True)
    c.box(1, 8, 70, 18, 18, 'wood')
    for x in (6, 26, 46):
        c.r(x, 29, 18, 11, R['wood'][1]); c.r(x + 1, 30, 16, 9, R['wood'][3]); c.r(x + 1, 30, 16, 1, R['wood'][4]); c.r(x + 7, 33, 5, 2, R['gold'][3])
    c.r(26, 0, 22, 16, INK); c.r(27, 1, 20, 13, R['metal'][4]); c.r(28, 2, 18, 11, R['navy'][1]); c.r(30, 4, 9, 1, R['sky'][4]); c.r(30, 7, 13, 1, R['sky'][2]); c.r(24, 16, 26, 5, INK); c.r(25, 16, 24, 4, R['metal'][3])
    c.r(7, 11, 13, 10, INK); c.r(8, 11, 11, 9, R['paper'][5]); c.r(10, 13, 6, 1, R['coral'][3]); c.r(10, 15, 7, 1, R['paper'][0])
    c.r(56, 9, 9, 10, INK); c.r(57, 10, 7, 8, R['coral'][3]); c.r(57, 10, 7, 2, hx('#4a2a22')); c.r(65, 12, 2, 4, INK)
    c.disc(54, 7, 3, 3, INK); c.disc(54, 7, 2, 2, R['coral'][2]); c.px([(54, 4)], R['leaf'][3])
    c.save('props/teacher_desk.png')


def backpack(k):
    c = C(18, 22, clear=True)
    q = R[['coral', 'navy', 'gold', 'plum', 'leaf', 'teal'][k]]
    c.r(6, 0, 6, 4, INK); c.r(7, 1, 4, 2, q[1])
    c.r(2, 3, 14, 18, INK); c.r(1, 6, 16, 14, INK); c.r(3, 4, 12, 16, q[2]); c.r(2, 7, 14, 12, q[2]); c.r(3, 4, 5, 15, q[3]); c.r(4, 5, 3, 2, q[4])
    c.r(4, 11, 10, 7, INK); c.r(5, 12, 8, 5, q[3]); c.r(5, 12, 8, 1, q[5]); c.r(9, 13, 1, 2, R['gold'][4])
    c.save('props/backpack_%d.png' % k)


def cushion(k):
    c = C(32, 22, clear=True)
    q = R[['coral', 'gold', 'plum'][k]]
    c.disc(16, 12, 15, 9, INK); c.disc(16, 12, 14, 8, q[2]); c.disc(15, 10, 12, 6, q[3]); c.disc(13, 8, 6, 3, q[4]); c.r(15, 10, 2, 2, q[1])
    c.save('props/cushion_%d.png' % k)


def floor_plant():
    c = C(34, 58, clear=True)
    c.r(9, 40, 17, 17, INK); c.r(10, 41, 15, 15, R['coral'][2]); c.r(10, 41, 15, 3, R['coral'][4]); c.r(10, 44, 4, 12, R['coral'][3])
    q = R['leaf']
    for (x, y, rx, ry) in ((17, 24, 9, 17), (8, 28, 7, 10), (26, 28, 7, 10), (11, 14, 6, 9), (23, 13, 6, 9)):
        c.disc(x, y, rx + 1, ry + 1, INK)
    for (x, y, rx, ry) in ((17, 24, 9, 17), (8, 28, 7, 10), (26, 28, 7, 10), (11, 14, 6, 9), (23, 13, 6, 9)):
        c.disc(x, y, rx, ry, q[2]); c.disc(x - 1, y - 2, rx * .7, ry * .7, q[3]); c.r(x - 1, y - ry * .6, 1, int(ry * 1.3), q[4])
    c.save('props/floor_plant.png')


def rug(name, ramp, w=96, h=96):
    """nine-slice rug, margin 20"""
    mix = lambda a, b, t: a * (1 - t) + b * t
    q = [mix(v, hx('#b79a78'), .34) for v in R[ramp]]   # worn, a little of the floor in it
    c = C(w, h, clear=True)
    c.r(1, 0, w - 2, h, INK); c.r(0, 1, w, h - 2, INK)
    c.r(1, 1, w - 2, h - 2, q[2])
    c.frame(3, 3, w - 6, h - 6, q[4], 2); c.frame(7, 7, w - 14, h - 14, q[1], 1)
    for i in range(10, w - 10, 8):
        for y in (9, h - 13):
            c.r(i + 1, y, 3, 3, q[5]); c.px([(i + 2, y + 1)], q[2])
    for i in range(10, h - 10, 8):
        for x in (9, w - 13):
            c.r(x, i + 1, 3, 3, q[5]); c.px([(x + 1, i + 2)], q[2])
    c.frame(14, 14, w - 28, h - 28, q[3], 1)
    for y in range(16, h - 16):
        for x in range(16, w - 16):
            if (x + y) % 8 == 0 or (x - y) % 8 == 0:
                c.r(x, y, 1, 1, q[2] * 1.10)
            elif (x * 3 + y * 5) % 11 == 0:
                c.r(x, y, 1, 1, q[2] * .94)
    for x in range(2, w - 2, 3):                      # fringe
        c.r(x, 0, 1, 1, q[4]); c.r(x, h - 1, 1, 1, q[4])
    c.save('props/rug_%s.png' % name)


def paper():
    c = C(16, 13, clear=True)
    c.r(0, 1, 16, 12, R['paper'][1]); c.r(0, 0, 16, 11, R['paper'][5]); c.r(2, 2, 7, 1, R['navy'][4]); c.r(2, 4, 9, 1, R['paper'][1]); c.r(2, 6, 5, 1, R['paper'][1])
    c.save('props/paper.png')


def bubble():
    """talk marker: a small cream speech bubble with three dots (24x22, 2 frames)"""
    c = C(48, 22, clear=True)
    for f in range(2):
        x = f * 24
        c.r(x + 2, 1, 20, 14, INK); c.r(x + 1, 2, 22, 12, INK); c.r(x + 2, 2, 20, 12, R['paper'][5]); c.r(x + 2, 12, 20, 2, R['paper'][2])
        c.r(x + 5, 14, 6, 3, INK); c.r(x + 5, 17, 3, 2, INK); c.r(x + 6, 13, 4, 3, R['paper'][3]); c.r(x + 6, 16, 1, 1, R['paper'][3])
        for i in range(3):
            c.r(x + 5 + i * 5, 7 - (1 if (i == 1) == bool(f) else 0), 3, 3, R['teal'][2])
    c.save('props/bubble.png')


def leaf_tex():
    c = C(6, 5, clear=True)
    c.r(1, 1, 4, 3, R['leaf'][4]); c.r(0, 2, 6, 1, R['leaf'][3]); c.r(2, 0, 2, 5, R['leaf'][4])
    c.save('props/leaf.png')


# ---------------------------------------------------------------- extra hallway cast
def _lum(a):
    return a[..., :3].astype(np.float32) @ np.array([.3, .59, .11], np.float32)


def recolor(sheet, rules):
    """rules: (mask_fn, ramp) - keeps each pixel's own light/dark step, swaps the colour family"""
    a = sheet.copy()
    rgb = a[..., :3].astype(np.float32)
    mx, mn = rgb.max(-1), rgb.min(-1)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    d = np.maximum(mx - mn, 1)
    hue = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60
    sat = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1), 0)
    yy = np.arange(a.shape[0])[:, None] % 64 * np.ones((1, a.shape[1]))
    vis = a[..., 3] > 0
    lum = _lum(a)
    for fn, ramp in rules:
        m = fn(hue, sat, lum, yy) & vis & (lum > 26)
        if not m.any():
            continue
        q = np.array([hx(x) for x in ramp.split()])
        lo, hi = np.percentile(lum[m], 4), np.percentile(lum[m], 96)
        t = ((lum[m] - lo) / max(hi - lo, 1)).clip(0, 1) * (len(q) - 1)
        i = np.floor(t).astype(int).clip(0, len(q) - 2)
        f = (t - i)[:, None]
        a[m, :3] = (q[i] * (1 - f) + q[i + 1] * f).astype(np.uint8)
    return a


def load(pid):
    return np.asarray(Image.open(os.path.join(OUT, 'cast/%s_walk.png' % pid))).copy()


def put(a, name):
    Image.fromarray(a, 'RGBA').save(os.path.join(OUT, 'cast/%s_walk.png' % name), optimize=True)


def extras():
    """Staff and other classes' students, recoloured from the cast (new outfit and hair each)."""
    hair = lambda top, bot: (lambda h, s, l, y: (y < bot) & (y >= top) & (l < 120) & ((h < 45) | (s < .3)))
    t = load('teacher')
    cardigan = lambda h, s, l, y: (y > 32) & (y < 51) & (h > 15) & (h < 45) & (s > .45)
    trousers = lambda h, s, l, y: (y > 44) & (s < .35) & (l < 110)
    hair_t = lambda h, s, l, y: (y < 33) & (h > 12) & (h < 42) & (s > .38) & (l < 172) & (l > 26)
    # Coach Vee: silver-dark curls, gold cardigan, teal shirt
    d = load('deshawn_offtask')
    vee = t.copy()
    cut = 31
    for r in range(4):
        for c in range(3):
            cell = np.s_[r * 64:r * 64 + 64, c * 32:c * 32 + 32]
            v, s = vee[cell], d[cell]
            v[:cut] = 0
            m = s[:cut, :, 3] > 0
            v[:cut][m] = s[:cut][m]
    vee = recolor(vee, [
        (lambda h, s, l, y: (y < 27) & (h < 50) & (l < 92), '#2a2230 #4b4350 #7d7480 #b5adb4'),
        (cardigan, '#8a5a12 #c98a1e #f0b93c #ffe08a'),
        (lambda h, s, l, y: (y > 31) & (y < 46) & (s < .25) & (l > 150), '#1c5f69 #2b8288 #46a5a4'),
        (trousers, '#1f2a44 #31436c #4b629a')])
    put(vee, 'coach_vee')
    # Mr. Hollis: grey hair, light blue shirt; Principal Reyes: black hair, charcoal suit
    n = load('noah_g5_fractions')
    hol = recolor(n, [
        (lambda h, s, l, y: (y < 32) & (h > 10) & (h < 42) & (l < 140) & (s > .35), '#6a6672 #96929c #c4c0c6 #e6e3e4'),
        (lambda h, s, l, y: (y > 32) & (y < 46) & ((l > 170) & (s < .35) | (h > 180) & (h < 240)), '#5a7fc0 #86a8dc #b0caee'),
        (lambda h, s, l, y: (y > 45) & (h > 180) & (h < 250), '#5a4632 #806648 #a68a64')])
    put(hol, 'mr_hollis')
    put(recolor(t, [(hair_t, '#17131f #2c2636 #4a4258 #6d6480'), (cardigan, '#2a2c3a #41455a #5d637c'),
                    (trousers, '#22222e #34364a #4a4d64')]), 'principal_reyes')
    # students of other classes
    put(recolor(load('noah_g5_fractions'), [
        (lambda h, s, l, y: (y < 32) & (h > 10) & (h < 42) & (l < 140) & (s > .35), '#8a4a18 #b96a24 #e0983e #f6c56c'),
        (lambda h, s, l, y: (y > 32) & (y < 46) & (h > 180) & (h < 240), '#2f7a4a #4f9f63'),
    ]), 'extra_a')
    put(recolor(load('talia_dominator'), [
        (lambda h, s, l, y: (y < 34) & (h > 10) & (h < 42) & (l < 130) & (s > .35), '#17131f #2c2636 #4a4258 #6d6480'),
        (lambda h, s, l, y: (h > 315) & (s > .5), '#1c5f9a #3c8cc8 #7cc0ea')]), 'extra_b')
    put(recolor(load('meilin_anxious'), [
        (lambda h, s, l, y: (y > 30) & (h > 150) & (h < 200) & (s > .2), '#a0522a #d98a3c #f6c46c'),
        (lambda h, s, l, y: (y < 32) & (s < .28) & (l < 130), '#4a2a1c #7a4a2c #a87444')]), 'extra_c')
    put(recolor(load('jordan_skeptic'), [
        (lambda h, s, l, y: (y > 32) & (h > 80) & (h < 170) & (s > .15), '#5a2a52 #8a4a80 #c080b0')]), 'extra_d')


if __name__ == '__main__':
    for st in ('us', 'kr'):
        chair(st)
        for k in range(4):
            desk(st, k)
    teacher_desk(); floor_plant(); paper(); bubble(); leaf_tex()
    for k in range(6):
        backpack(k)
    for k in range(3):
        cushion(k)
    rug('teal', 'teal'); rug('plum', 'plum'); rug('gold', 'gold')
    extras()
