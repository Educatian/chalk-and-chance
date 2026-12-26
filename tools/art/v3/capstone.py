"""The capstone's own stage: the afternoon the lesson went sideways. One long window wall in a
storm, the same wall after it clears, a dead projector screen, a chair on the floor and four
tables that all lean in to the middle. 640x300 texels at 2 px per texel, like closeup.py."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint import C, RAMP as R, INK, hx, rng   # noqa: E402
from closeup import W, H, OX, OY, floor        # noqa: E402
import numpy as np

WY, WH, FLOOR = -6, 84, 112      # window band (texels) and the floor line


def sky(c, clear):
    top, bot = (hx('#6fb0de'), hx('#ffe2ae')) if clear else (hx('#232743'), hx('#6a7192'))
    for y in range(WY, WY + WH):
        k = (y - WY) / WH
        c.r(-OX, y, W, 1, top * (1 - k) + bot * k)
    if clear:
        c.disc(240, 24, 17, 17, hx('#fff1bd')); c.disc(240, 24, 13, 13, hx('#fffbe6'))
        clouds = ((-30, 12, 22), (70, 22, 18), (150, 8, 16), (345, 12, 20), (430, 26, 22), (520, 10, 18))
        a, b = R['paper'][5], hx('#ffd9b0')
    else:
        clouds = tuple((-70 + i * 46, 2 + rng(i, 5) % 22, 26 + rng(i, 8) % 14) for i in range(14))
        a, b = hx('#3f4566'), hx('#2b2f4c')
    for (x, y, r) in clouds:
        for dx, dy, k in ((0, 0, 1), (-.7, 5, .7), (.75, 4, .75)):
            c.disc(x + dx * r, y + dy, r * k, r * k * .42, b)
            c.disc(x + dx * r - 2, y + dy - 2, r * k * .86, r * k * .30, a)
    far, near = (R['leaf'][3], R['leaf'][2]) if clear else (hx('#313b57'), hx('#20263f'))
    for i in range(-14, 84):
        h = 13 + rng(i, 3) % 12
        c.disc(i * 8, WY + WH + 2, 8, h, far)
        c.disc(i * 8 + 4, WY + WH + 5, 7, h - 3, near)


def wall(c, clear):
    base = hx('#f0dcb4')
    c.r(-OX, -OY, W, WY + OY - 4, base * .86); c.r(-OX, WY + WH + 4, W, FLOOR - WY - WH, base * .90)
    p = R['paper']
    c.r(-OX, WY - 4, W, 1, INK); c.r(-OX, WY - 3, W, 3, p[4]); c.r(-OX, WY - 1, W, 1, p[1])
    c.r(-OX, WY + WH, W, 1, INK); c.r(-OX, WY + WH + 1, W, 4, p[5]); c.r(-OX, WY + WH + 5, W, 1, p[1]); c.r(-OX, WY + WH + 6, W, 1, INK)
    for x in range(-60, W - OX, 50):                         # mullions
        c.r(x - 3, WY, 6, WH, INK); c.r(x - 2, WY, 4, WH, p[4]); c.r(x + 1, WY, 1, WH, p[1])
        c.r(x + 3, WY + 26, 44, 2, p[4]); c.r(x + 3, WY + 28, 44, 1, p[1])
    y = WY + WH + 8                                          # radiators and a low book ledge
    c.r(-OX, y, W, FLOOR - y, R['sage'][3]); c.r(-OX, y, W, 1, R['sage'][1])
    for x in range(-OX, W - OX, 5):
        c.r(x, y + 3, 1, FLOOR - y - 7, R['sage'][1]); c.r(x + 1, y + 3, 1, FLOOR - y - 7, R['sage'][5])
    c.r(-OX, FLOOR - 4, W, 4, p[2]); c.r(-OX, FLOOR - 4, W, 1, p[4]); c.r(-OX, FLOOR - 1, W, 1, INK)
    for x0 in (-14, 96, 372, 480):                           # books and a plant on the sill
        x = x0
        for i in range(7):
            w, h = 3 + rng(i, x0) % 3, 9 + rng(x0, i) % 6
            k = R[('coral', 'navy', 'gold', 'teal', 'plum', 'leaf')[rng(i, x0, 2) % 6]]
            c.r(x, WY + WH - h, w, h, INK); c.r(x, WY + WH - h + 1, w - 1, h - 1, k[3]); c.r(x, WY + WH - h + 3, w - 1, 1, k[5])
            x += w


def scene(style, clear):
    c = C(W, H, OX, OY)
    sky(c, clear); wall(c, clear)
    floor(c, style)
    if clear:
        for i in range(-3, 14):                              # the sun comes across the floor
            for y in range(FLOOR + 2, H):
                x = int(i * 50 - 40 + (y - FLOOR) * .9)
                s = c._s(x, y, 40, 1)
                c.a[s] = c.a[s] * .82 + hx('#fff0b8') * .18
        c.a = c.a * .92 + hx('#ffcf87') * .08
    else:
        s = c._s(-OX, WY + WH, W, H)
        c.a[s] = c.a[s] * np.array([.47, .46, .66], np.float32)
        s = c._s(-OX, -OY, W, WY + OY)
        c.a[s] = c.a[s] * np.array([.40, .38, .58], np.float32)
        for x in range(-60, W - OX, 50):                     # frames go dark, wet floor under the glass
            s = c._s(x - 2, WY, 4, WH); c.a[s] *= np.array([.55, .54, .74], np.float32)
            s = c._s(x + 3, WY + 26, 44, 3); c.a[s] *= np.array([.55, .54, .74], np.float32)
        for i in range(70):
            x, y = -OX + rng(i, 1) % W, FLOOR + 6 + rng(i, 2) % 150
            c.r(x, y, 10 + rng(i, 4) % 26, 1, c.a[min(H - 1, y + OY), min(W - 1, x + OX)] * 1.16)
    c.save('stage/crisis_%s_%s.png' % (style, 'clear' if clear else 'storm'))


def screen(on):
    c = C(104, 74, clear=True)
    m, p = R['metal'], R['paper']
    c.r(0, 0, 104, 7, INK); c.r(1, 1, 102, 5, m[2]); c.r(1, 1, 102, 1, m[4])
    c.r(3, 7, 98, 62, INK)
    c.r(4, 7, 96, 61, p[5] if on else hx('#77779a'))
    if on:
        c.r(4, 7, 96, 61, hx('#fffbe6')); c.r(4, 7, 96, 9, R['teal'][3]); c.r(9, 11, 40, 2, p[5])
        cx, cy = 52, 42
        c.disc(cx, cy, 21, 21, INK)
        for y in range(-20, 20):                             # four quarters, one for each of them
            w = int((400 - y * y) ** .5) if y * y < 400 else 0
            a, b = (R['coral'][3], R['gold'][3]) if y < 0 else (R['teal'][3], R['plum'][3])
            c.r(cx - w, cy + y, w, 1, a); c.r(cx, cy + y, w, 1, b)
        c.r(cx - 1, cy - 20, 2, 40, p[5]); c.r(cx - 20, cy - 1, 40, 2, p[5])
        for i in range(3):
            c.r(80, 32 + i * 8, 14 - i * 3, 2, R['navy'][4]); c.r(10, 32 + i * 8, 12 - i * 2, 2, R['navy'][4])
    else:
        for i in range(40):                                  # a dull sheet with a cold sheen
            c.r(8 + i, 60 - i, 9, 1, hx('#8c8cb0'))
        c.r(4, 60, 96, 8, hx('#5c5c7c'))
    c.r(2, 68, 100, 5, INK); c.r(3, 69, 98, 3, m[3]); c.r(50, 72, 4, 2, INK)
    c.save('stage/crisis_screen_%s.png' % ('on' if on else 'off'))


def chair(up):
    q, o = R['teal'], R['metal']
    if up:
        c = C(34, 46, clear=True)
        c.r(6, 0, 22, 16, INK); c.r(7, 1, 20, 14, q[3]); c.r(7, 1, 20, 2, q[5]); c.r(7, 12, 20, 3, q[1])
        c.r(8, 16, 3, 8, INK); c.r(23, 16, 3, 8, INK)
        c.r(3, 23, 28, 8, INK); c.r(4, 24, 26, 4, q[4]); c.r(4, 28, 26, 2, q[2])
        for x in (4, 27):
            c.r(x, 31, 3, 14, INK); c.r(x + 1, 31, 1, 13, o[4])
        c.save('stage/crisis_chair_up.png'); return
    c = C(58, 30, clear=True)
    c.r(0, 24, 56, 4, INK); c.al[24:28, :] = 0
    c.r(2, 6, 16, 20, INK); c.r(3, 7, 14, 18, q[3]); c.r(3, 7, 2, 18, q[5]); c.r(15, 7, 2, 18, q[1])   # back rest on the floor
    c.r(18, 12, 9, 3, INK); c.r(18, 20, 9, 3, INK)
    c.r(26, 3, 9, 24, INK); c.r(27, 4, 4, 22, q[4]); c.r(31, 4, 3, 22, q[2])
    for y in (5, 23):
        c.r(35, y, 20, 3, INK); c.r(35, y + 1, 19, 1, o[4])
    c.save('stage/crisis_chair_down.png')


def desk(style, k):
    """k 0,1 lean right into the middle, 2,3 lean left; each has out what its student has out"""
    w, top, front = 107, 17, 25
    c = C(w + 12, top + front, clear=True)
    q = R['oak'] if style == 'us' else [hx(x) for x in '#6b5238 #96754c #c4a06a #e2c28a #f4dcae #fff1d0'.split()]
    d = 1 if k < 2 else -1
    b = 0 if k < 2 else 12

    def at(y):
        ins = (top - y) * .30
        return int(b + ins + d * (top - y) * .62), int(w - 2 * ins)
    for y in range(top):
        x, ww = at(y)
        c.r(x, y, ww, 1, INK if y == 0 else q[5] if y == 1 else q[4]); c.r(x, y, 1, 1, INK); c.r(x + ww - 1, y, 1, 1, INK)
    c.r(b, top, w, front, INK); c.r(b + 1, top, w - 2, 2, q[5]); c.r(b + 1, top + 2, w - 2, front - 3, q[4] * .97)
    c.r(b + 1, top + front - 4, w - 2, 3, q[2]); c.r(b + w - 3, top + 2, 2, front - 3, q[3])
    p = R['paper']

    def sheet(x0, ww, y0, y1, col):
        for y in range(y0, y1):
            x = int(b + x0 + d * (top - y) * .62)
            c.r(x, y, ww, 1, INK if y in (y0, y1 - 1) else col); c.r(x, y, 1, 1, INK); c.r(x + ww - 1, y, 1, 1, INK)
    if k == 0:                                               # a worksheet with everything crossed out
        sheet(30, 34, 3, 15, p[5])
        for i in range(3):
            c.r(b + 42 - i * 2, 6 + i * 3, 18, 1, R['navy'][4]); c.r(b + 40 - i * 2, 6 + i * 3, 22, 1, R['coral'][3]) if i < 2 else None
    elif k == 1:                                             # a paper plane on an untouched page
        sheet(22, 26, 4, 15, p[4])
        for i in range(8):
            c.r(b + 64 + i, 11 - i // 2, 16 - i * 2, 1, p[5]); c.r(b + 64 + i, 12 - i // 2, 16 - i * 2, 1, INK) if i == 0 else None
    elif k == 2:                                             # pushed away: a crumpled ball and a pencil
        sheet(66, 28, 2, 8, p[4])
        c.disc(b + 36, 9, 7, 5, INK); c.disc(b + 36, 9, 6, 4, p[5]); c.r(b + 33, 8, 4, 1, p[1]); c.r(b + 37, 10, 3, 1, p[1])
        c.r(b + 52, 12, 14, 2, R['gold'][3]); c.r(b + 66, 12, 2, 2, INK)
    else:                                                    # a full page she has not shown anyone
        sheet(38, 36, 3, 15, p[5])
        for i in range(4):
            c.r(b + 42 - i * 1, 5 + i * 2, 26 - (i % 2) * 6, 1, R['navy'][3])
        c.r(b + 82, 8, 10, 2, R['gold'][3])
    c.save('stage/crisis_desk_%s_%d.png' % (style, k))


if __name__ == '__main__':
    for s in ('us', 'kr'):
        for clear in (False, True):
            scene(s, clear)
        for k in range(4):
            desk(s, k)
    screen(True); screen(False); chair(True); chair(False)
