"""Resting faces for the real-classroom mode only; the shared seat sheets stay as they are.
At this size a face with heavy lids and no mouth looks tired, so every resting frame gets a small level
mouth, and Jordan, with the heaviest lids, gets a little more eye. Mei-Lin's clasped hands go down to
the desk like everyone else's.

    python tools/art/v3/realclass_faces.py      (after seated.py and realclass.py)
"""
import os
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..')), 'assets', 'v3')
INK = (34, 26, 44, 255)
# mouth: x from, x to, y in the resting frame; lips a little darker than the skin
MOUTH = {'priya_quiet': (18, 21, 30), 'jordan_skeptic': (18, 21, 29), 'marcus_volatile': (18, 21, 30), 'meilin_anxious': (18, 21, 28),
         'diego_ell': (18, 21, 30), 'deshawn_offtask': (18, 21, 30), 'noah_g5_fractions': (18, 21, 30), 'talia_dominator': (17, 20, 32)}
LIP = {'priya_quiet': (112, 52, 44), 'jordan_skeptic': (150, 88, 66), 'marcus_volatile': (140, 62, 34), 'meilin_anxious': (176, 88, 74),
       'diego_ell': (150, 62, 46), 'deshawn_offtask': (112, 56, 26), 'noah_g5_fractions': (170, 84, 60), 'talia_dominator': (170, 72, 62)}


def mouth(f, pid, dy=0):
    x0, x1, y = MOUTH[pid]
    y += dy
    for x in range(x0, x1 + 1):
        f[y, x] = (*LIP[pid], 255)
    for x in (x0 - 1, x1 + 1):                 # the corners, one up
        f[y - 1, x] = (*LIP[pid], 255)


def open_eyes(f, pid):
    if pid == 'jordan_skeptic':                # the lid over his eyes is drawn in two rows; one is enough
        for x0, x1 in ((14, 18), (22, 26)):
            for x in range(x0, x1):
                f[25, x] = f[26, x]
        f[23, 22:26] = f[22, 24]
    if pid == 'diego_ell':                     # a shadow under the nose that reads as a moustache
        f[28:30, 18:22] = f[27, 19]
    if pid == 'deshawn_offtask':
        f[29:31, 17:23] = f[27, 20]


def hands_down(f, side, top=34):
    teal, dark = f[37, 11].copy(), np.array((52, 122, 122, 255), np.uint8)
    if side == 0:
        shade = f[38, 11].copy()
        for y in range(33, 41):
            for x in range(14, 26):
                r, g, b, _ = [int(v) for v in f[y, x]]
                if y >= 35 or (r > g + 12 and r > 60) or (y == 34 and max(r, g, b) < 90):
                    f[y, x] = teal
            if y >= top:
                f[y, 19] = dark                # the cardigan's edge, and an arm either side
                f[y, 13] = f[y, 26] = dark
                f[y, 12] = f[y, 27] = shade
    else:
        xs = range(8, 15) if side == 1 else range(25, 32)
        teal = f[36, 19].copy()
        for y in range(32, 41):
            for x in xs:
                f[y, x] = 0
            edge, inner = (14, 15) if side == 1 else (25, 24)
            f[y, edge] = INK
            for x in ((inner, inner + 1, inner + 2) if side == 1 else (inner, inner - 1, inner - 2)):
                if f[y, x][3] == 0 or int(f[y, x][0]) > int(f[y, x][1]) or max(f[y, x][:3]) < 60:
                    f[y, x] = teal


def main():
    for pid in MOUTH:
        a = np.array(Image.open(os.path.join(OUT, 'cast', pid + '_seat.png')).convert('RGBA'))
        for i in range(10):
            f = a[:, i * 40:(i + 1) * 40]
            if i in (0, 4):
                open_eyes(f, pid)
            if i in (0, 4, 6):
                mouth(f, pid)
            if pid == 'meilin_anxious':
                hands_down(f, {2: 1, 3: 2}.get(i, 0))
        Image.fromarray(a).save(os.path.join(OUT, 'realclass', pid + '_seat.png'))
    p = os.path.join(OUT, 'realclass', 'meilin_anxious_down.png')
    a = np.array(Image.open(p).convert('RGBA'))
    for i in (0, 1):
        g = a[:, i * 40:(i + 1) * 40]
        hands_down(g, 0, 37)
        for y, x0, x1 in ((33, 16, 24), (34, 17, 23), (35, 18, 22)):       # her chin over a white collar
            g[y, x0:x1] = (244, 192, 140, 255) if y == 33 else (226, 232, 238, 255)
    Image.fromarray(a).save(p)


if __name__ == '__main__':
    main()
