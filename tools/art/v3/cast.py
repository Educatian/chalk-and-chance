"""Cast builder (v3): turns the project's own hi-res character sources into in-game sheets.

    python tools/art/v3/cast.py

Inputs (all already in this repo, made for this game):
  tmp/imagegen/<id>_walk_source.png     hi-res 3x4 walk sheets on a flat key colour (six students)
  assets/sprites/<id>_walk.png          finished 32x64-cell sheets (four students, teacher)
  assets/portraits/<id>_<emotion>.png   128 px portraits on a blue gradient
Outputs:
  assets/v3/cast/<id>_walk.png          3x4 cells of 32x64 (down, left, right, up / step, stand, step)
  assets/v3/cast/<id>_seat.png          10 seated frames of 40x64 (see FRAMES)
  assets/v3/portraits/<id>_<emotion>.png  128 px cut-outs, background removed, nothing redrawn
"""
import glob, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))
OUT = os.path.join(ROOT, 'assets', 'v3')
CW, CH = 32, 64
FIG_H = 55            # drawn student height in texels
HIRES = {'diego_ell': 'g', 'jordan_skeptic': 'm', 'marcus_volatile': 'g', 'priya_quiet': 'g',
         'riley_avoidant': 'g', 'sam_withdrawn': 'g'}
PAINTED = ['deshawn_offtask', 'meilin_anxious', 'noah_g5_fractions', 'talia_dominator', 'teacher']
FRAMES = ['neutral', 'breathe', 'look_l', 'look_r', 'hand', 'head_down', 'blink', 'write', 'talk', 'hand_wave']


def save(a, rel):
    p = os.path.join(OUT, rel)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    Image.fromarray(a.astype(np.uint8), 'RGBA').save(p, optimize=True)


# ---------------------------------------------------------------- walk sheets
def key_out(path, key):
    a = np.asarray(Image.open(path).convert('RGB')).astype(int)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    if key == 'g':
        bg = (g > 120) & (g > r * 1.6) & (g > b * 1.6)
        spill = (g > r + 24) & (g > b + 24)
    else:
        bg = (r > 150) & (b > 150) & (g < 110)
        spill = (r > g + 50) & (b > g + 50)
    # dark spill fringe touching the key colour goes too; interior greens (plaid) stay
    near = nd.binary_dilation(bg, iterations=4)
    fg = ~(bg | (spill & near))
    return a, fg


def sheet_from_source(pid, key):
    a, fg = key_out(os.path.join(ROOT, 'tmp/imagegen/%s_walk_source.png' % pid), key)
    fg = nd.binary_opening(fg, iterations=1)
    lab, n = nd.label(nd.binary_dilation(fg, iterations=3))
    boxes = [(s[0].start, s[1].start, s[0].stop, s[1].stop, i + 1) for i, s in enumerate(nd.find_objects(lab))]
    boxes = sorted([b for b in boxes if (b[2] - b[0]) * (b[3] - b[1]) > 9000])
    assert len(boxes) == 12, (pid, len(boxes))
    rows = [sorted(boxes[i * 3:i * 3 + 3], key=lambda b: b[1]) for i in range(4)]
    stand = rows[0][1]
    ys = np.where((fg & (lab == stand[4])).any(1))[0]
    sc = FIG_H / float(ys[-1] - ys[0] + 1)
    out = np.zeros((CH * 4, CW * 3, 4), np.uint8)
    for ri, row in enumerate(rows):
        for ci, b in enumerate(row):
            m = fg & (lab == b[4])
            yy, xx = np.where(m)
            y0, y1, x0, x1 = yy.min(), yy.max() + 1, xx.min(), xx.max() + 1
            rgb = a[y0:y1, x0:x1].astype(np.float32)
            mm = m[y0:y1, x0:x1].astype(np.float32)
            w, h = max(1, round((x1 - x0) * sc)), max(1, round((y1 - y0) * sc))
            pm = np.dstack([rgb * mm[..., None], mm * 255]).clip(0, 255)
            pil = [Image.fromarray(pm[..., i]).resize((w, h), Image.BOX) for i in range(4)]
            r = np.dstack([np.asarray(p) for p in pil])
            al = r[..., 3] / 255.0
            col = r[..., :3] / np.maximum(al[..., None], 1e-3)
            # gentle local contrast so the smaller figure keeps its drawn lines
            blur = np.dstack([nd.gaussian_filter(col[..., i], 0.8) for i in range(3)])
            col = (col + 0.35 * (col - blur)).clip(0, 255)
            cell = np.zeros((CH, CW, 4), np.float32)
            ox, oy = (CW - w) // 2, CH - 2 - h
            x_a, x_b = max(0, ox), min(CW, ox + w)
            cell[oy:oy + h, x_a:x_b, :3] = col[:, x_a - ox:x_b - ox]
            cell[oy:oy + h, x_a:x_b, 3] = np.where(al[:, x_a - ox:x_b - ox] > 0.45, 255, 0)
            out[ri * CH:(ri + 1) * CH, ci * CW:(ci + 1) * CW] = cell
    return quantize(ink(out), 30)


def sheet_painted(pid):
    a = np.asarray(Image.open(os.path.join(ROOT, 'assets/sprites/%s_walk.png' % pid)).convert('RGBA')).copy()
    a[a[..., 3] < 128] = 0
    a[a[..., 3] >= 128, 3] = 255
    # every cell stands on the same ground line, two texels above the cell bottom
    for r in range(4):
        for c in range(3):
            cell = a[r * CH:(r + 1) * CH, c * CW:(c + 1) * CW]
            ys = np.where(cell[..., 3].any(1))[0]
            d = (CH - 3) - ys[-1]
            if d:
                a[r * CH:(r + 1) * CH, c * CW:(c + 1) * CW] = np.roll(cell, d, 0)
    # The source crop cut the top off the back-view heads: rebuild it from the front view's hair.
    for c in range(3):
        f, u = a[:CH, c * CW:(c + 1) * CW], a[3 * CH:, c * CW:(c + 1) * CW]
        tf, tu = np.where(f[..., 3].any(1))[0][0], np.where(u[..., 3].any(1))[0][0]
        if tu - tf > 1:
            u[tf:tu + 1] = f[tf:tu + 1]
            # hide the seam: the row under the join takes the hair colour of the row below it
            solid = u[tu + 1, :, 3] > 0
            dark = u[tu + 1, :, :3].sum(1) < 150
            fix = solid & dark
            fix[np.where(solid)[0][[0, -1]]] = False
            u[tu + 1, fix] = u[tu + 3, fix]
    return a


def ink(a):
    """Darken the silhouette edge so all eleven sheets share one outline weight."""
    al = a[..., 3] > 0
    edge = np.zeros_like(al)
    for r in range(4):
        for c in range(3):
            s = np.s_[r * CH:(r + 1) * CH, c * CW:(c + 1) * CW]
            edge[s] = al[s] & ~nd.binary_erosion(al[s])
    a = a.copy()
    a[edge, :3] = (a[edge, :3] * 0.32 + np.array([18, 14, 24]) * 0.68).astype(np.uint8)
    return a


def quantize(a, n):
    al = a[..., 3] > 0
    px = Image.fromarray(a[al][None, :, :3])
    q = np.asarray(px.quantize(n, method=Image.MEDIANCUT, dither=0).convert('RGB'))[0]
    a = a.copy()
    a[al, :3] = q
    return a


# ---------------------------------------------------------------- portraits
STAFF = ('coach_vee', 'mr_hollis', 'principal_reyes')


def cut_portrait(path):
    staff = os.path.basename(path).startswith(STAFF)
    a = np.asarray(Image.open(path).convert('RGB')).astype(np.float32)
    h, w = a.shape[:2]
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    # The backdrop is a smooth dark-blue radial gradient: r is near 0, b dominates, and it is
    # LOCALLY FLAT. Clothing in navy or purple is not (it has r, texture and an ink outline).
    blue = (r < 26) & (b > r + 4) & (g < 0.62 * b + 8)
    if staff:   # brighter, grainier backdrop; none of the three wears navy
        blue = (b > r + 20) & (b > g + 22) & (r < 74) & (g < 78)
    tot = a.sum(2)
    gx = np.abs(np.diff(tot, axis=1, prepend=tot[:, :1]))
    gy = np.abs(np.diff(tot, axis=0, prepend=tot[:1]))
    cand = blue & (np.maximum(gx, gy) < (90 if staff else 46))
    seed = np.zeros((h, w), bool)
    seed[0] = seed[:, 0] = seed[:, -1] = True
    bg = nd.binary_propagation(seed & cand, mask=cand)
    lab, n = nd.label(cand)
    # enclosed pockets of backdrop (under an arm) are large and flat too
    for i in range(1, n + 1):
        m = lab == i
        if m.sum() > 22 and not (m & bg).any() and ((staff and np.where(m)[0].max() < 84) or (not staff and r[m].mean() < 14)):
            bg |= nd.binary_dilation(m, iterations=1) & (r < 34) & (b > r)
    fg = ~bg
    fg = nd.binary_opening(fg, structure=np.ones((2, 2)))
    lab, n = nd.label(fg, structure=np.ones((3, 3)))
    if n > 1:
        size = nd.sum(fg, lab, range(1, n + 1))
        k = int(np.argmax(size)) + 1
        keep = lab == k
        for i in range(1, n + 1):      # keep a sweat drop near the head; drop sheet slivers at the top edge
            if i == k:
                continue
            yy, xx = np.where(lab == i)
            if yy.min() > 6 and 4 < size[i - 1] < 80 and xx.min() > 24 and xx.max() < 108 and yy.max() < 70:
                keep |= lab == i
        fg = keep
    fg = nd.binary_fill_holes(fg) & ~(bg & nd.binary_erosion(bg))
    return a, fg


def runs(row):
    d = np.diff(np.concatenate([[0], row.astype(int), [0]]))
    return list(zip(np.where(d == 1)[0], np.where(d == -1)[0]))


def portrait(path, rel):
    a, fg = cut_portrait(path)
    # Heads cut flat by the 128 px frame get a small rounded crown (8 extra rows on top).
    a = np.concatenate([np.zeros((8,) + a.shape[1:], a.dtype), a])
    fg = np.concatenate([np.zeros((8, fg.shape[1]), bool), fg])
    for x0, x1 in runs(fg[9]):
        if x1 - x0 < 10:
            continue
        for k in range(1, 7):
            ins = int(round(1.2 + 0.42 * k * k + 0.4 * k))
            if x1 - x0 - 2 * ins < 6:
                break
            fg[8 - k + 1, x0 + ins:x1 - ins] = True
            a[8 - k + 1, x0 + ins:x1 - ins] = a[9 + k, x0 + ins:x1 - ins]
    out = np.zeros(a.shape[:2] + (4,), np.uint8)
    rgb = a.copy()
    # blue light bleeding into the ink outline: neutralise the rim
    rim = fg & ~nd.binary_erosion(fg, iterations=1)
    lum = rgb.mean(2, keepdims=True)
    dark = rim & (lum[..., 0] < 70)
    rgb[dark] = np.array([24, 18, 28])
    out[..., :3] = rgb
    out[..., 3] = fg * 255
    out[~fg] = 0
    save(out, rel)
    return out


if __name__ == '__main__':
    sheets = {}
    for pid, k in HIRES.items():
        sheets[pid] = sheet_from_source(pid, k)
    for pid in PAINTED:
        sheets[pid] = sheet_painted(pid)
    for pid, s in sheets.items():
        save(s, 'cast/%s_walk.png' % pid)
    from seated import build_all
    build_all(sheets, save)
    for f in sorted(glob.glob(os.path.join(ROOT, 'assets/portraits/*.png'))):
        portrait(f, 'portraits/' + os.path.basename(f))
