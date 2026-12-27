"""Desk fronts for the scenes that face a whole class (lecture 108 px at x1, capstone 107 at x2).
Top face, a plain front panel wide enough for a name, and what each student has out."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint import C, RAMP as R, INK, hx   # noqa: E402


def desk(style, k, w, top, front, name):
    c = C(w, top + front, clear=True)
    q = R['oak'] if style == 'us' else [hx(x) for x in '#6b5238 #96754c #c4a06a #e2c28a #f4dcae #fff1d0'.split()]
    for y in range(top):
        ins = int((top - y) * .4)
        c.r(ins, y, w - 2 * ins, 1, INK if y == 0 else q[5] if y == 1 else q[4])
        c.r(ins, y, 1, 1, INK); c.r(w - 1 - ins, y, 1, 1, INK)
    c.r(0, top, w, front, INK)
    c.r(1, top, w - 2, 2, q[5]); c.r(1, top + 2, w - 2, front - 3, q[4] * .97)
    c.r(1, top + front - 4, w - 2, 3, q[2]); c.r(w - 3, top + 2, 2, front - 3, q[3])
    p, m, h = R['paper'], w // 2, top - 4
    if k % 4 == 0:
        c.r(m - 18, 3, 26, h, INK); c.r(m - 17, 3, 24, h - 1, p[5])
        for i in range(2, h - 2, 3):
            c.r(m - 14, 3 + i, 12 + i, 1, R['navy'][4])
    elif k % 4 == 1:
        c.r(m - 16, 3, 32, h, INK); c.r(m - 15, 3, 15, h - 1, p[4]); c.r(m, 3, 15, h - 1, p[5]); c.r(m - 1, 3, 1, h, p[1])
        for i in range(2, h - 2, 3):
            c.r(m - 12, 3 + i, 9, 1, p[1]); c.r(m + 3, 3 + i, 9, 1, p[1])
    elif k % 4 == 2:
        c.r(m - 14, 3, 18, h, INK); c.r(m - 13, 3, 16, h - 1, R['teal'][3]); c.r(m - 13, 3, 3, h - 1, R['teal'][1]); c.r(m - 7, 5, 8, 2, p[5])
        c.r(m + 12, 5, 9, 4, R['coral'][4]); c.r(m + 12, 5, 3, 4, R['navy'][4])
    else:
        rows = max(1, h // 4)
        for i, (n, r_) in enumerate((((2, 'coral'), (4, 'gold'), (3, 'teal')))[:rows]):
            for j in range(n):
                c.r(m - 18 + j * 36 // n, 3 + i * 4, 36 // n - 1, 3, R[r_][4 if j == 0 else 3])
    c.r(m + 24, 4, 1, h - 1, R['gold'][3]); c.r(m + 24, 3, 1, 1, R['coral'][3])
    c.save('stage/%s_%s_%d.png' % (name, style, k))


for s in ('us', 'kr'):
    for k in range(4):
        desk(s, k, 108, 14, 30, 'rowdesk')
        desk(s, k, 107, 13, 25, 'poddesk')
