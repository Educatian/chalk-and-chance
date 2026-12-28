"""Neutral faces that carry no role. The neutral portrait opens every talk, and three of them
were drawn for the one role each child used to have: Marcus scowled, Sam's eyes were half shut,
Mei-Lin's mouth turned down. This repaints only those features, with strokes taken from the same
child's own calm portrait; the feeling now comes from the other eleven expressions. Jordan, Deshawn,
Riley and Sam still looked fed up at rest, so they get the open eyes of their friendly portrait.

    python tools/art/v3/calm_neutrals.py      (once, right after cast.py)
"""
import os
import sys
import numpy as np
from PIL import Image

P = os.path.join(os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..')), 'assets', 'v3', 'portraits')


def load(n):
    return np.array(Image.open(os.path.join(P, n + '.png')).convert('RGBA'))


def skin(a, box, src):
    """Fill box (x0, y0, x1, y1) with the skin texture found at src (its top-left corner)."""
    x0, y0, x1, y1 = box
    a[y0:y1, x0:x1] = a[src[1]:src[1] + y1 - y0, src[0]:src[0] + x1 - x0].copy()


def strokes(a, b, box, dx, dy, dark=230):
    """Copy the dark drawn strokes inside b's box onto a."""
    x0, y0, x1, y1 = box
    s = b[y0:y1, x0:x1]
    m = s[..., :3].astype(int).sum(2) < dark
    a[y0 + dy:y1 + dy, x0 + dx:x1 + dx][m] = s[m]


def marcus():
    a, b = load('marcus_volatile_neutral'), load('marcus_volatile_warming')
    skin(a, (41, 49, 53, 55), (53, 43))            # left brow
    skin(a, (50, 55, 54, 56), (53, 46))
    skin(a, (57, 50, 77, 55), (53, 44))            # crease and right brow
    skin(a, (57, 55, 63, 59), (54, 60))
    strokes(a, b, (36, 45, 46, 49), 5, 6)
    strokes(a, b, (55, 43, 69, 48), 6, 7)
    skin(a, (53, 75, 63, 78), (53, 71))            # the frown
    dark = b[68, 52].copy()
    a[76, 55:61] = dark
    a[75, [54, 61]] = (dark.astype(int) + a[72, 58]) // 2
    return a


def sam():
    a, b = load('sam_withdrawn_neutral'), load('sam_withdrawn_warming')
    a[67:76, 64:75] = b[57:66, 55:66]              # open eyes
    a[67:76, 46:54] = b[57:66, 38:46]
    skin(a, (57, 82, 64, 85), (57, 78))
    line = (b[72, 48].astype(int) + a[80, 60]) // 2
    a[83, 58:63] = b[72, 48]
    a[83, [57, 63]] = line
    return a


def meilin():
    a = load('meilin_anxious_neutral')
    dark = a[81, 62].copy() if a[81, 62, :3].sum() < 420 else np.array([134, 60, 20, 255], np.uint8)
    skin(a, (59, 80, 67, 84), (59, 76))
    a[81, 60:66] = dark
    a[81, [59, 66]] = (dark.astype(int) + a[78, 60]) // 2
    return a


def level(a, box):
    """The mouth inside box as one level line: the turned-down corners go, the length stays."""
    x0, y0, x1, y1 = box
    s = a[y0:y1, x0:x1, :3].astype(int).sum(2)
    m = s < np.median(s) - 70
    ys, xs = np.nonzero(m)
    line, y = a[y0:y1, x0:x1][m].min(0), y0 + int(round(np.median(ys)))
    left, right = x0 + xs.min(), x0 + xs.max()
    skin(a, (left - 1, y0 + ys.min(), right + 2, y0 + ys.max() + 1), (left - 1, y0 + ys.min() - (ys.max() - ys.min() + 2)))
    a[y, left:right + 1] = line


def eyes(n, by, box, mouth=None):
    """Heavy lids at rest: the open eyes and level brows of the same child's friendly portrait."""
    a, b = load(n + '_neutral'), load(n + '_warming')
    (dx, dy), (x0, y0, x1, y1) = by, box
    for y in range(y0, y1):
        for x in range(x0, x1):
            u, v = (2 * x - x0 - x1) / (x1 - x0), (2 * y - y0 - y1) / (y1 - y0)
            if u ** 4 + v ** 4 <= 1 and b[y - dy, x - dx, 3] > 0:
                a[y, x] = b[y - dy, x - dx]
    if mouth:
        level(a, mouth)
    return a


EYES = {'jordan_skeptic': ((9, 8), (46, 50, 81, 75), (57, 74, 71, 80)), 'deshawn_offtask': ((10, 6), (43, 47, 79, 72), (52, 73, 66, 79)),
        'riley_avoidant': ((8, 5), (45, 51, 79, 72), (56, 73, 68, 79)), 'sam_withdrawn': ((9, 9), (45, 58, 79, 74), None)}

if __name__ == '__main__':
    todo = [('marcus_volatile', marcus), ('sam_withdrawn', sam), ('meilin_anxious', meilin)]
    todo += [(n, lambda n=n: eyes(n, *EYES[n])) for n in EYES]
    if '--eyes' in sys.argv:                           # the first three are done already
        todo = todo[3:]
    for n, f in todo:
        out = f()
        Image.fromarray(out.astype(np.uint8), 'RGBA').save(os.path.join(P, n + '_neutral.png'), optimize=True)
        print('calm neutral:', n)
