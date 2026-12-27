"""Close-up classroom sets for the one-to-one scenes. 640x300 texels shown at 2 px per texel
(the portraits' density); design (0, 0) sits at (80, 15). Two looks x two seats (window side,
board side) plus the student's desk as its own front layer."""
from paint import C, RAMP as R, INK, rng, pick, hx
import numpy as np

W, H, OX, OY = 640, 300, 80, 15
FLOOR = 112          # where the back wall meets the floor (texels)


def wall(c, style):
    top = hx('#f0dcb4') if style == 'us' else hx('#f3e6c8')
    for y in range(-OY, FLOOR):
        k = (y + OY) / (FLOOR + OY)
        c.r(-OX, y, W, 1, top * (0.80 + 0.20 * k))
    d = R['sage'] if style == 'us' else R['oak']
    c.r(-OX, 86, W, 26, d[3]); c.r(-OX, 84, W, 2, d[5]); c.r(-OX, 86, W, 1, d[1])
    for x in range(-OX, W, 14):
        c.r(x, 90, 1, 18, d[2]); c.r(x + 1, 90, 1, 18, d[4])
    c.r(-OX, 108, W, 4, R['paper'][2]); c.r(-OX, 108, W, 1, R['paper'][4]); c.r(-OX, 111, W, 1, INK)


def floor(c, style):
    a, b = (hx('#d8b98a'), hx('#cba979')) if style == 'us' else (hx('#d09a5c'), hx('#c48d50'))
    y = FLOOR
    row = 0
    while y < H:
        h = 7 + row * 3
        for x in range(-OX - 40, W, 34 + row * 7):
            k = ((x // (34 + row * 7)) + row) % 2
            q = (a if k else b)
            c.r(x, y, 34 + row * 7, h, q); c.r(x, y, 34 + row * 7, 1, q * 1.05); c.r(x, y + h - 1, 34 + row * 7, 1, q * .90); c.r(x, y, 1, h, q * .93)
        y += h
        row += 1
    c.grad(-OX, FLOOR, W, 14, .45, 0)


def window(c, x, y, w, h):
    c.sh(x + 3, y + h + 5, w, 3, .6)
    c.r(x - 4, y - 4, w + 8, h + 8, INK); c.r(x - 3, y - 3, w + 6, h + 6, R['paper'][4]); c.r(x - 1, y - 1, w + 2, h + 2, R['paper'][1])
    for i in range(h):                                # sky
        k = i / h
        c.r(x, y + i, w, 1, R['sky'][2] * (1 - k) + R['sky'][4] * k)
    for (cx, cy, r) in ((x + w * .28, y + 14, 9), (x + w * .28 + 10, y + 16, 7), (x + w * .75, y + 24, 7), (x + w * .75 - 8, y + 26, 5)):
        c.disc(cx, cy, r, r * .55, R['paper'][5])
    q = R['leaf']                                     # tree line
    s = c._s(x, y, w, h)
    keep = c.a.copy()
    for i in range(int(w / 7) + 2):
        hh = 12 + rng(i, x) % 10
        c.disc(x + i * 7, y + h - hh * .4, 8, hh, q[2]); c.disc(x + i * 7 - 2, y + h - hh * .4 - 4, 5, hh * .7, q[3])
        c.r(x + i * 7 - 3, y + h - hh - 1 + rng(i) % 5, 2, 1, q[5])
    new = c.a[s].copy(); c.a[:] = keep; c.a[s] = new
    c.r(x + w // 2 - 1, y, 3, h, R['paper'][4]); c.r(x + w // 2 + 1, y, 1, h, R['paper'][1]); c.r(x, y + h // 2 - 8, w, 2, R['paper'][4]); c.r(x, y + h // 2 - 6, w, 1, R['paper'][1])
    for i in range(10):                               # glass glint
        c.r(x + 6 + i, y + 26 - i * 2, 2, 2, R['sky'][5])
    c.r(x - 7, y + h + 3, w + 14, 5, INK); c.r(x - 6, y + h + 3, w + 12, 3, R['paper'][5]); c.r(x - 6, y + h + 6, w + 12, 1, R['paper'][1])


def curtain(c, x, y, w, h, ramp, flip=False):
    q = R[ramp]
    c.r(x, y, w, h, INK)
    for i in range(1, w - 1):
        k = [3, 4, 4, 3, 2, 2, 3][(i if not flip else w - i) % 7]
        c.r(x + i, y + 1, 1, h - 2 - (i % 7 == 4), q[k])
    c.r(x, y + h * 0.62, w, 3, q[1]); c.r(x + 1, y + h * 0.62, w - 2, 1, R['gold'][3])


def plant(c, x, y, k=0):
    q = R[['coral', 'gold', 'navy'][k]]
    for dx, dy, r in ((-6, -4, 6), (6, -5, 6), (0, -10, 7), (-3, 0, 6), (5, 0, 5)):
        c.disc(x + dx, y + dy, r + 1, r + 1, INK)
    for dx, dy, r in ((-6, -4, 6), (6, -5, 6), (0, -10, 7), (-3, 0, 6), (5, 0, 5)):
        c.disc(x + dx, y + dy, r, r, R['leaf'][2]); c.disc(x + dx - 1, y + dy - 2, r * .6, r * .6, R['leaf'][3]); c.r(x + dx - 2, y + dy - 3, 2, 1, R['leaf'][5])
    c.r(x - 7, y + 4, 15, 13, INK); c.r(x - 6, y + 5, 13, 11, q[2]); c.r(x - 6, y + 5, 13, 3, q[4]); c.r(x - 6, y + 8, 3, 8, q[3])


def poster(c, x, y, w, h, k):
    c.sh(x + 2, y + h, w, 2, .6); c.sh(x + w, y + 2, 2, h, .6)
    q = R[['coral', 'teal', 'gold', 'plum'][k % 4]]
    c.r(x, y, w, h, INK); c.r(x + 1, y + 1, w - 2, h - 2, R['paper'][4]); c.r(x + 1, y + 1, w - 2, 8, q[3]); c.r(x + 1, y + 8, w - 2, 1, q[1]); c.r(x + 5, y + 4, w - 10, 2, R['paper'][5])
    if k % 4 == 0:
        for i, n in enumerate((2, 3, 4)):
            for j in range(n):
                c.r(x + 5 + j * (w - 10) // n, y + 14 + i * 9, (w - 10) // n - 1, 6, q[4 if j == 0 else 2] if j == 0 else R['paper'][2])
    elif k % 4 == 1:
        c.disc(x + w // 2, y + 24, 9, 9, R['leaf'][3]); c.r(x + w // 2, y + 18, 1, 18, R['leaf'][1])
    elif k % 4 == 2:
        c.disc(x + w // 2, y + 22, 8, 8, R['gold'][3]); 
        for i in range(3):
            c.r(x + 6, y + 33 + i * 3, w - 12, 1, R['paper'][1])
    else:
        c.r(x + 5, y + 13, 14, 8, q[4]); c.r(x + 8, y + 21, 3, 3, q[4]); c.r(x + w - 19, y + 26, 14, 8, R['teal'][4]); c.r(x + w - 10, y + 34, 3, 2, R['teal'][4])
    c.r(x + w // 2 - 1, y - 1, 3, 3, R['coral'][2])


def board(c, x, y, w, h, style):
    c.sh(x + 3, y + h, w, 4, .55); c.sh(x + w, y + 3, 4, h, .55)
    c.r(x, y, w, h, INK)
    fr = R['oak'] if style == 'kr' else R['metal']
    c.r(x + 1, y + 1, w - 2, h - 2, fr[3]); c.r(x + 1, y + 1, w - 2, 1, fr[5])
    face = hx('#2f6b55') if style == 'kr' else R['paper'][5]
    c.r(x + 5, y + 5, w - 10, h - 13, face)
    a, b, d = (hx('#eef3e4'), R['gold'][4], R['coral'][4]) if style == 'kr' else (R['navy'][3], R['leaf'][2], R['coral'][2])
    for i in range(26):
        g = rng(i, 3)
        c.r(x + 8 + g % (w - 40), y + 8 + (g >> 9) % (h - 24), 8 + (g >> 15) % 16, 1, face * (1.08 if style == 'kr' else .975))
    cx, cy = x + 30, y + 30                           # circle in quarters
    c.disc(cx, cy, 15, 15, a); c.disc(cx, cy, 14, 14, face)
    for yy in range(cy - 13, cy):
        ww = int((196 - (cy - yy) ** 2) ** .5)
        c.r(cx, yy, ww, 1, R['gold'][4] if style == 'kr' else R['sky'][3])
    c.r(cx, cy - 15, 1, 30, a); c.r(cx - 15, cy, 30, 1, a)
    c.frame(x + 58, y + 18, 60, 11, a)
    for i in range(1, 4):
        c.r(x + 58 + i * 15, y + 18, 1, 11, a)
    c.r(x + 59, y + 19, 14, 9, R['gold'][3] if style == 'kr' else R['gold'][4])
    c.frame(x + 58, y + 36, 60, 11, a); c.r(x + 88, y + 36, 1, 11, a); c.r(x + 59, y + 37, 29, 9, d)
    for i, l in enumerate((40, 28, 34)):
        c.r(x + 130, y + 20 + i * 9, l, 1, [a, b, d][i])
    c.r(x + 2, y + h - 7, w - 4, 4, fr[4]); c.r(x + 2, y + h - 3, w - 4, 1, fr[1])
    for i, q in enumerate(('coral', 'navy', 'leaf')):
        c.r(x + 60 + i * 13, y + h - 9, 9, 3, INK); c.r(x + 61 + i * 13, y + h - 9, 7, 2, R[q][3])


def lesson_board(c, x, y, w, h, style):
    """an empty board; the lecture writes on it as the lesson goes (scenes/encounter/LessonBoard.gd)"""
    c.sh(x + 2, y + h, w, 3, .55); c.sh(x + w, y + 2, 3, h, .55)
    fr = R['oak'] if style == 'kr' else R['metal']
    c.r(x, y, w, h, INK); c.r(x + 1, y + 1, w - 2, h - 2, fr[3]); c.r(x + 1, y + 1, w - 2, 1, fr[5])
    c.r(x + 3, y + 3, w - 6, h - 8, hx('#2f6b55') if style == 'kr' else R['paper'][5])
    c.r(x + 1, y + h - 4, w - 2, 2, fr[4])
    for i, q in enumerate(('coral', 'navy', 'leaf')):
        c.r(x + 8 + i * 9, y + h - 5, 6, 2, R[q][3])


def clock(c, x, y):
    c.disc(x + 1, y + 2, 11, 11, INK); c.disc(x, y, 11, 11, INK); c.disc(x, y, 10, 10, R['coral'][3]); c.disc(x, y, 8, 8, R['paper'][5])
    for dx, dy in ((0, -7), (6, 0), (0, 6), (-7, 0)):
        c.r(x + dx, y + dy, 1, 1, INK)


def shelf(c, x, y, w):
    q = R['oak']
    c.r(x, y, w, FLOOR + 12 - y, INK); c.r(x + 1, y + 1, w - 2, FLOOR + 10 - y, q[1])
    c.r(x + 1, y + 1, w - 2, 3, q[4]); c.r(x + 1, y + 1, w - 2, 1, q[5]); c.r(x + 1, y + 1, 3, FLOOR + 10 - y, q[3]); c.r(x + w - 4, y + 1, 3, FLOOR + 10 - y, q[2])
    yy = y + 4
    n = 0
    while yy < FLOOR:
        bx = x + 5
        while bx < x + w - 8:
            bw = 3 + rng(bx, yy) % 4; bh = 13 + rng(yy, bx) % 5
            k = R[pick(['coral', 'navy', 'gold', 'teal', 'plum', 'leaf', 'paper'], bx, yy)]
            c.r(bx, yy + 19 - bh, bw, bh, INK); c.r(bx, yy + 20 - bh, bw - 1, bh - 1, k[3]); c.r(bx, yy + 23 - bh, bw - 1, 1, k[5]); c.r(bx, yy + 20 - bh, 1, bh - 1, k[4])
            bx += bw
        c.r(x + 4, yy + 19, w - 8, 3, q[3]); c.r(x + 4, yy + 19, w - 8, 1, q[4])
        yy += 22; n += 1


def far_desk(c, x, y, style):
    q = R['oak']
    c.sh(x - 2, y + 24, 58, 6, .6)
    for dx in (4, 46):
        c.r(x + dx, y + 12, 4, 17, INK); c.r(x + dx + 1, y + 12, 2, 16, R['metal'][3] if style == 'us' else R['leaf'][2])
    c.box(x, y, 54, 9, 7, q)
    c.r(x + 12, y + 2, 14, 5, R['paper'][5]); c.r(x + 14, y + 4, 8, 1, R['navy'][4])
    c.r(x + 34, y + 3, 9, 3, R[pick(['coral', 'teal', 'plum'], x)][3])


def desk_front(style):
    """the student's own desk, 480 wide, drawn in front of them"""
    c = C(300, 74, clear=True)
    q = R['oak'] if style == 'us' else [hx(x) for x in '#6b5238 #96754c #c4a06a #e2c28a #f4dcae #fff1d0'.split()]
    for y in range(0, 34):                            # top in perspective
        ins = int((34 - y) * .55)
        c.r(ins, y, 300 - 2 * ins, 1, INK if y == 0 else q[4])
        c.r(ins, y, 1, 1, INK); c.r(299 - ins, y, 1, 1, INK)
        if y in (1, 2):
            c.r(ins + 1, y, 298 - 2 * ins, 1, q[5])
        if y in (12, 23):
            c.r(ins + 1, y, 298 - 2 * ins, 1, q[4] * .965)
    c.r(0, 34, 300, 40, INK); c.r(1, 34, 298, 3, q[5]); c.r(1, 37, 298, 12, q[3]); c.r(1, 49, 298, 24, q[2]); c.r(1, 49, 298, 1, q[1])
    P = R['paper']
    # worksheet (left), fraction strips (right), pencil, eraser
    for y in range(8, 28):
        s = int((28 - y) * .3)
        c.r(52 + s, y, 66, 1, P[5] if y > 8 else INK); c.r(51 + s, y, 1, 1, INK); c.r(118 + s, y, 1, 1, INK)
    c.r(52, 28, 66, 1, INK)
    for i, (l, k) in enumerate(((34, 'navy'), (44, 'paper'), (28, 'paper'), (38, 'paper'))):
        c.r(62 - i, 12 + i * 4, l, 1, R[k][3] if k == 'navy' else P[1])
    for i, (n, k) in enumerate(((2, 'coral'), (4, 'gold'), (8, 'teal'))):
        for j in range(n):
            w = 64 // n
            c.r(182 + j * w + i, 8 + i * 7, w - 1, 6, INK); c.r(182 + j * w + i, 8 + i * 7, w - 2, 5, R[k][4 if j == 0 else 3]); c.r(182 + j * w + i, 8 + i * 7, w - 2, 1, R[k][5])
    for i in range(26):
        c.r(134 + i, 25 - i // 3, 2, 2, R['gold'][3]); c.r(134 + i, 27 - i // 3, 2, 1, INK)
    c.r(132, 25, 3, 3, INK); c.r(159, 16, 3, 3, R['coral'][4])
    c.r(258, 18, 12, 7, INK); c.r(259, 18, 10, 5, R['coral'][4]); c.r(259, 18, 4, 5, R['navy'][4])
    c.save('stage/desk_%s.png' % style)


def scene(style, view):
    c = C(W, H, OX, OY)
    wall(c, style); floor(c, style)
    if view in ('window', 'lesson'):
        for x in (22, 330):
            window(c, x, 6, 112, 66)
        window(c, -74, 6, 70, 66)
        for x in (4, 140, 312, 448):
            curtain(c, x, -2, 16, 78, 'teal' if style == 'us' else 'paper', x in (140, 448))
        c.r(-OX, -4, W, 3, INK); c.r(-OX, -3, W, 1, R['gold'][3])
        plant(c, 44, 68, 0); plant(c, 432, 68, 2); plant(c, 360, 70, 1)
        if view == 'window':                              # 'lesson' keeps this wall free for its board
            poster(c, 168, 16, 34, 46, 0); poster(c, 272, 18, 34, 44, 3)
        else:
            lesson_board(c, 158, 27, 124, 36, style); clock(c, 296, 42)
        shelf(c, 480, 40, 74)
    else:
        board(c, 150, -4, 190, 72, style)
        poster(c, 22, 10, 34, 46, 1); poster(c, 66, 16, 34, 46, 2); poster(c, 108, 10, 34, 46, 3)
        shelf(c, 366, 34, 78); plant(c, 384, 18, 1); plant(c, 426, 18, 0)
        window(c, 466, 6, 70, 66); window(c, -66, 6, 70, 66)
    for i, (x, y) in enumerate(((-52, 122), (24, 132), (86, 118), (352, 118), (404, 134), (486, 124))):
        far_desk(c, x, y, style)
    c.a = c.a * .97 + hx('#ffd9a0') * .03
    c.save('stage/close_%s_%s.png' % (style, view))


if __name__ == '__main__':
    for s in ('us', 'kr'):
        desk_front(s)
        for v in ('window', 'board', 'lesson'):
            scene(s, v)
