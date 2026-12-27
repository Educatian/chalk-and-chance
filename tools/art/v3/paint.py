"""Small pixel painter used by the v3 stage art: flat ramps, one ink line, light from the upper
left, shadows to the lower right. Everything is drawn from code; no outside images."""
import os
import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))
OUT = os.path.join(ROOT, 'assets', 'v3')


def hx(s):
    s = s.lstrip('#')
    return np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)], np.float32)


INK = hx('#221a2c')
# dark -> light
RAMP = {k: [hx(c) for c in v.split()] for k, v in {
    'wood': '#5b3524 #7d4b2e #a4683a #c78a4e #e3b277 #f4d3a0',
    'oak': '#6d4a2c #94683d #bd8c55 #d9ad73 #eccb97 #f8e3bb',
    'cream': '#8d7a66 #b5a084 #d8c4a0 #ecdcbc #f7ecd3 #fffaeb',
    'sage': '#2f4f4a #44706a #5f9188 #83b0a3 #aacdbd #d2e6d8',
    'teal': '#123f4a #1c5f69 #2b8288 #46a5a4 #7cc8bf #b6e4d6',
    'navy': '#141a33 #202b50 #31437a #4b64a4 #7491c8 #a9c3e6',
    'coral': '#6b2230 #9b3540 #cf5550 #ec7c66 #f8a78a #fdd2b8',
    'gold': '#6e4316 #a06a1c #d3962c #f0bd4a #fbdc82 #fff1bd',
    'leaf': '#173a2c #24573a #377a45 #57a052 #8bc569 #c2e08f',
    'grass': '#2f6440 #3f7f49 #569a53 #74b35f #95c872 #b9dc8d',
    'metal': '#3d4256 #5c637a #838ba0 #a9b1c2 #ced5df #eef2f5',
    'plum': '#38204a #54326b #7a4c91 #a072b5 #c69dd3 #e6cdea',
    'paper': '#a8957a #cbb898 #e6d8bb #f5ecd6 #fdf8ea #ffffff',
    'stone': '#6a6470 #8d8791 #aea9ae #cbc6c6 #e2dedb #f4f1ec',
    'sky': '#3a6ea8 #5a94c9 #86bbe2 #b3daf0 #d9f0f8 #f6fdff',
    'brick': '#5c2f33 #7f4240 #a35a4d #c2795f #dba083 #efc6aa',
}.items()}


class C:
    """Canvas in design coordinates; (ox, oy) is where design (0, 0) sits on the image."""

    def __init__(self, w, h, ox=0, oy=0, clear=False):
        self.w, self.h, self.ox, self.oy = w, h, ox, oy
        self.a = np.zeros((h, w, 3), np.float32)
        self.al = np.zeros((h, w), np.float32) if clear else np.ones((h, w), np.float32)
        self.clear = clear

    def _s(self, x, y, w, h):
        x0, y0 = int(x) + self.ox, int(y) + self.oy
        x1, y1 = x0 + int(w), y0 + int(h)
        return slice(max(0, y0), max(0, min(self.h, y1))), slice(max(0, x0), max(0, min(self.w, x1)))

    def r(self, x, y, w, h, col):
        s = self._s(x, y, w, h)
        self.a[s] = col
        self.al[s] = 1

    def px(self, pts, col):
        for x, y in pts:
            self.r(x, y, 1, 1, col)

    def frame(self, x, y, w, h, col, t=1):
        self.r(x, y, w, t, col); self.r(x, y + h - t, w, t, col)
        self.r(x, y, t, h, col); self.r(x + w - t, y, t, h, col)

    def sh(self, x, y, w, h, k, tint=(0.86, 0.84, 1.0)):
        """multiply shadow (violet, never grey)"""
        s = self._s(x, y, w, h)
        self.a[s] *= 1 - (1 - np.array(tint, np.float32) * k) if False else (k + (1 - k) * np.array(tint, np.float32) * 0.55)

    def grad(self, x, y, w, h, k0, k1, vertical=True):
        """shadow whose strength runs k0 -> k1 (0 none, 1 full)"""
        n = int(h if vertical else w)
        for i in range(n):
            k = k0 + (k1 - k0) * i / max(1, n - 1)
            if vertical:
                self.sh(x, y + i, w, 1, 1 - k)
            else:
                self.sh(x + i, y, 1, h, 1 - k)

    def disc(self, cx, cy, rx, ry, col):
        for y in range(int(cy - ry), int(cy + ry) + 1):
            t = 1 - ((y - cy) / max(ry, .5)) ** 2
            if t <= 0:
                continue
            hw = int(round(rx * t ** .5))
            if hw:
                self.r(cx - hw, y, hw * 2, 1, col)

    def box(self, x, y, w, top, front, ramp, lip=1):
        """3/4-view block: light top face, darker front face, ink outline."""
        q = RAMP[ramp] if isinstance(ramp, str) else ramp
        self.r(x, y, w, top + front, INK)
        self.r(x + 1, y + 1, w - 2, top - 1, q[4])
        self.r(x + 1, y + 1, w - 2, 1, q[5])
        self.r(x + 1, y + 1, 1, top - 1, q[5])
        self.r(x + w - 2, y + 2, 1, top - 2, q[3])
        self.r(x + 1, y + top, w - 2, front - 1, q[2])
        self.r(x + 1, y + top, w - 2, lip, q[3])
        self.r(x + 1, y + top + front - 3, w - 2, 2, q[1])
        self.r(x + w - 2, y + top, 1, front - 1, q[1])

    def save(self, rel):
        p = os.path.join(OUT, rel)
        os.makedirs(os.path.dirname(p), exist_ok=True)
        a = self.a.clip(0, 255).round().astype(np.uint8)
        if self.clear:
            im = Image.fromarray(np.dstack([a, (self.al > .5).astype(np.uint8) * 255]), 'RGBA')
        else:
            im = Image.fromarray(a, 'RGB')
        im.save(p, optimize=True)
        return im


def rng(*v):
    h = 2166136261
    for n in v:
        h = ((h ^ (int(n) & 0xffffffff)) * 16777619) & 0xffffffff
    h ^= h >> 13
    h = (h * 0x5bd1e995) & 0xffffffff
    return (h ^ (h >> 15)) & 0xffffffff


def pick(seq, *v):
    return seq[rng(*v) % len(seq)]
