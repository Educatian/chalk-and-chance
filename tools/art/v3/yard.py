"""The title picture: the school front on a bright morning, 640x300 at 2 px per texel.
The left third stays quiet (lawn, trees, sky) for the sign and the menu."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint import C, RAMP as R, INK, hx, rng   # noqa: E402

W, H, OX = 640, 300, 80          # design x 0..480 is the 16:9 picture
GY = 186                          # where the building meets the ground


def cloud(c, x, y, s):
    for dx, dy, r in ((0, 0, 9), (10, -4, 12), (24, -1, 10), (34, 2, 7)):
        c.disc(x + dx * s, y + dy * s, r * s, r * s * .7, R['sky'][5])


def tree(c, x, y, s, seed=0):
    c.r(x - 3 * s, y - 26 * s, 6 * s, 26 * s, INK); c.r(x - 3 * s + 1, y - 26 * s, 6 * s - 2, 26 * s, R['wood'][2]); c.r(x - 3 * s + 1, y - 26 * s, 2, 26 * s, R['wood'][3])
    blobs = ((0, -48, 22), (-15, -36, 16), (15, -36, 16), (-6, -58, 15), (9, -56, 13))
    for col, d, sh in ((INK, 1.5, 0), (R['leaf'][2], 0, 0), (R['leaf'][3], -3, -2), (R['leaf'][4], -8, -5)):
        for bx, by, r in blobs:
            rr = r * s + d
            if rr > 2:
                c.disc(x + bx * s + sh, y + by * s + sh, rr, rr * .86, col)
    for i in range(26):
        a = rng(x, i, seed)
        c.r(x - 24 * s + a % int(46 * s), y - 66 * s + (a >> 8) % int(44 * s), 3, 1, R['leaf'][5 if i % 3 else 2]) if c.al.any() and (abs((a % int(46 * s)) - 23 * s) + abs(((a >> 8) % int(44 * s)) - 24 * s)) < 30 * s else None


def window(c, x, y, w, h, lit):
    c.r(x - 2, y - 2, w + 4, h + 5, INK); c.r(x - 1, y - 1, w + 2, h + 2, R['stone'][5]); c.r(x - 2, y + h + 1, w + 4, 2, R['stone'][3])
    g = R['gold'] if lit else R['sky']
    c.r(x, y, w, h, g[4] if lit else g[2]); c.r(x, y, w, h // 3, g[5] if lit else g[3])
    for i in range(h):
        if 0 <= i - 4 < h and i % 1 == 0:
            c.r(x + max(0, min(w - 3, h - i)), y + i, 3, 1, R['gold'][5] if lit else R['sky'][4])
    c.r(x + w // 2, y, 1, h, R['stone'][5]); c.r(x, y + h // 2, w, 1, R['stone'][5]); c.r(x, y, w, 1, R['stone'][1])


def bush(c, x, y, w):
    for i in range(0, w, 9):
        r = 8 + rng(x, i) % 3
        c.disc(x + i, y - 5, r + 1, r, INK)
    for i in range(0, w, 9):
        r = 8 + rng(x, i) % 3
        c.disc(x + i, y - 5, r, r - 1, R['leaf'][2]); c.disc(x + i - 1, y - 7, r - 3, r - 4, R['leaf'][3]); c.r(x + i - 4, y - 11, 4, 1, R['leaf'][4])
    c.r(x - 9, y, w + 12, 8, R['grass'][2])


def main():
    c = C(W, H, OX, 0)
    # sky: clean bands, warm at the horizon
    bands = ['#6fb4e2', '#86c2e8', '#9dd0ec', '#b6ddef', '#d2e8ea', '#f0ead2', '#f9e2b8']
    for i, b in enumerate(bands):
        c.r(-OX, i * 24, W, 26 if i < 6 else 60, hx(b))
        if i:
            for x in range(-OX, W, 4):
                c.r(x + (i % 2) * 2, i * 24 - 1, 2, 1, hx(b))
    cloud(c, 40, 38, 1); cloud(c, 214, 20, 1); cloud(c, 420, 34, 1); cloud(c, 120, 84, .7); cloud(c, -50, 70, .8)
    # far hills and town edge
    import math
    for x in range(-OX, W):
        h1 = 142 + 9 * math.sin(x / 43.) + 5 * math.sin(x / 17.); h2 = 158 + 7 * math.sin(x / 31. + 2) + 3 * math.sin(x / 9.)
        c.r(x, h1, 1, 100, hx('#9cc7a8')); c.r(x, h1, 1, 1, hx('#b9dabb'))
        c.r(x, h2, 1, 100, R['leaf'][3]); c.r(x, h2, 1, 2, R['leaf'][4])
    # lawn
    c.r(-OX, GY - 6, W, 200, R['grass'][3]); c.r(-OX, GY - 6, W, 1, R['grass'][4])
    for y in range(GY, H, 2):
        for x in range(-OX, W - OX, 6):
            k = rng(x, y) % 13
            if k == 0:
                c.r(x, y, 2, 1, R['grass'][4]); c.r(x + 1, y - 1, 1, 1, R['grass'][5])
            elif k == 1:
                c.r(x, y, 3, 1, R['grass'][2])
            elif k == 2 and rng(y, x) % 9 == 0:
                c.r(x, y - 1, 2, 2, R['paper'][5] if y % 4 else R['gold'][4]); c.r(x, y + 1, 1, 1, R['leaf'][2])
    # ---- the building
    b = R['brick']; st = R['stone']
    def wall(x, y, w, h):
        c.r(x - 1, y - 1, w + 2, h + 1, INK); c.r(x, y, w, h, b[3])
        for r in range(0, h, 4):
            c.r(x, y + r + 3, w, 1, b[2] * .55 + b[3] * .45)
            for q in range((r // 4 % 2) * 5, w, 10):
                c.r(x + q, y + r, 1, 3, b[2] * .55 + b[3] * .45)
                if rng(x + q, r) % 7 == 0:
                    c.r(x + q + 1, y + r, min(9, w - q - 1), 3, b[4] if rng(q, r) % 2 else b[2])
        c.grad(x + w - 14, y, 14, h, 0, .22, vertical=False)
        c.r(x, y + h - 9, w, 9, st[3]); c.r(x, y + h - 9, w, 1, st[5]); c.r(x, y + h - 10, w, 1, INK)
    wall(196, 92, 292, GY - 92)
    c.r(190, 84, 304, 10, INK); c.r(191, 85, 302, 4, st[5]); c.r(191, 89, 302, 4, st[3])
    for i, x in enumerate((206, 236, 266)):
        window(c, x, 104, 20, 24, i == 1); window(c, x, 144, 20, 24, i != 0)
    for i, x in enumerate((404, 434, 464)):
        window(c, x, 104, 20, 24, i == 2); window(c, x, 144, 20, 24, i == 0)
    # centre block with gable, clock, doors
    wall(302, 66, 88, GY - 66)
    for i in range(30):
        w = 100 - i * 3
        c.r(346 - w // 2 - 1, 66 - i, w + 2, 1, INK); c.r(346 - w // 2, 66 - i, w, 1, b[1] if i % 5 == 4 else (b[2] if i < 26 else b[1]))
    c.r(346 - 51, 65, 102, 4, INK); c.r(346 - 50, 65, 100, 2, st[5])
    c.disc(346, 84, 13, 13, INK); c.disc(346, 84, 12, 12, R['gold'][3]); c.disc(346, 84, 10, 10, R['paper'][5])
    for a in range(12):
        c.r(346 + 8 * math.sin(a * math.pi / 6) - .5, 84 - 8 * math.cos(a * math.pi / 6) - .5, 1, 1, INK)
    c.r(346, 78, 1, 7, INK)
    for i in range(5):
        c.r(346 - i, 84 + i // 2, 1, 1, R['coral'][2])
    # name band over the doors, as chalk strokes on slate
    c.r(310, 104, 72, 15, INK); c.r(311, 105, 70, 13, hx('#24443c')); c.r(311, 105, 70, 1, R['oak'][3]); c.r(311, 117, 70, 1, R['oak'][2])
    # a chalked half, quarters and the think ring: the school's sign, no lettering to misread
    for x, n in ((316, 2), (358, 4)):
        c.r(x, 108, 18, 7, R['paper'][4]); c.r(x + 1, 109, 16, 5, hx('#24443c')); c.r(x + 1, 109, 16 // n - 1, 5, R['gold'][4])
        for k in range(1, n):
            c.r(x + k * 18 // n - 1, 109, 1, 5, R['paper'][4])
    for i in range(12):
        c.r(345.5 + 4.6 * math.sin(i * math.pi / 6), 111 - 4.6 * math.cos(i * math.pi / 6), 1, 1, R['gold'][4] if i < 9 else R['stone'][1])
    # porch
    c.r(318, 126, 56, GY - 126, INK); c.r(320, 128, 52, GY - 128, R['gold'][4])
    c.grad(320, 128, 52, 20, .4, 0)
    for x in (321, 347):
        c.r(x, 132, 24, GY - 132, INK); c.r(x + 1, 133, 22, GY - 134, R['teal'][3]); c.r(x + 1, 133, 22, 1, R['teal'][4]); c.r(x + 4, 137, 16, 24, INK); c.r(x + 5, 138, 14, 22, R['gold'][5])
        for i in range(12):
            c.r(x + 5 + i, 158 - i, 2, 1, R['paper'][5])
    c.r(343, 162, 2, 8, R['gold'][3]); c.r(348, 162, 2, 8, R['gold'][3])
    c.r(312, 121, 68, 6, INK); c.r(313, 122, 66, 2, R['coral'][4]); c.r(313, 124, 66, 2, R['coral'][3])
    for x in (314, 374):
        c.r(x, 126, 6, GY - 126, INK); c.r(x + 1, 126, 4, GY - 127, st[5]); c.r(x + 4, 126, 1, GY - 127, st[3])
    for i in range(3):
        c.r(312 - i * 5, GY - 3 + i * 4, 68 + i * 10, 5, INK); c.r(313 - i * 5, GY - 3 + i * 4, 66 + i * 10, 3, st[5]); c.r(313 - i * 5, GY + i * 4, 66 + i * 10, 1, st[3])
    # path down to us, with the shade of the porch
    for y in range(GY + 10, H):
        t = (y - GY - 10) / 100.
        w = 72 + t * 150; x = 346 - w / 2 - t * 22
        c.r(x - 1, y, w + 2, 1, hx('#b59a72')); c.r(x, y, w, 1, hx('#ecd8ae')); c.r(x, y, 3, 1, hx('#f8e8c6')); c.r(x + w - 4, y, 4, 1, hx('#d6bd8e'))
        for i in range(int(w // 14)):
            if rng(i, y // 5) % 6 == 0 and y % 5 == 0:
                c.r(x + i * 14 + rng(y, i) % 9, y, 6, 1, hx('#d6bd8e'))
    bush(c, 206, GY + 4, 92); bush(c, 404, GY + 4, 84)
    # flag
    c.r(288, 40, 3, GY - 36, INK); c.r(289, 41, 1, GY - 38, st[4]); c.disc(289, 39, 2, 2, R['gold'][3])
    for i in range(26):
        y = 45 + round(1.6 * math.sin(i / 3.5))
        c.r(262 + i, y, 1, 17, INK); c.r(262 + i, y + 1, 1, 15, R['teal'][3] if i > 2 else R['teal'][4]); c.r(262 + i, y + 6, 1, 4, R['gold'][4])
    tree(c, 20, 206, 1.25, 1); tree(c, 172, 196, 1, 2); tree(c, 500, 206, 1.3, 3); tree(c, -54, 200, 1, 4)
    # morning light from the upper left
    a = c.a
    import numpy as np
    yy, xx = np.mgrid[0:H, 0:W]
    glow = np.clip(1 - np.hypot(xx - 60, (yy - 10) * 1.3) / 420., 0, 1)[..., None] ** 1.6
    c.a = a * (1 - glow * .22) + hx('#fff0c0') * glow * .22
    from PIL import Image
    os.makedirs(os.path.join(os.path.dirname(__file__), '..', '..', '..', 'assets', 'v3', 'title'), exist_ok=True)
    im = c.save('title/yard.png')
    im.quantize(220, dither=0).save(os.path.join(os.path.dirname(__file__), '..', '..', '..', 'assets', 'v3', 'title', 'yard.png'), optimize=True)
    return im


if __name__ == '__main__':
    main().crop((80, 0, 560, 270)).resize((1440, 810), 0).save(sys.argv[1]) if len(sys.argv) > 1 else main()
