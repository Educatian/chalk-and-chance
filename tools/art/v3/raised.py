"""Students with a hand up, for the lecture's whole-class check. Each is the student's own neutral
portrait with the raised arm from their own `excited` portrait joined at the shoulder, the forearm
lengthened and the fist opened. Same calm face for everyone: a hand up says nothing about who is
right. Writes assets/v3/stage/raised_<id>.png (128 x 136, same place as the portraits)."""
import glob, os
import numpy as np
from PIL import Image

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '../../..'))
P = os.path.join(ROOT, 'assets/v3/portraits/')
INK = (34, 26, 44, 255)
# id: where the torso's side seam is, the forearm row to lengthen, and how many rows
ARM = {'deshawn_offtask': (40, 76, 26), 'diego_ell': (41, 74, 22), 'jordan_skeptic': (41, 80, 26), 'marcus_volatile': (42, 78, 24),
       'meilin_anxious': (38, 94, 38), 'noah_g5_fractions': (42, 80, 24), 'priya_quiet': (45, 86, 32), 'riley_avoidant': (45, 79, 28),
       'sam_withdrawn': (44, 85, 36), 'talia_dominator': (46, 75, 26)}


def load(pid, mood):
    return np.array(Image.open(P + '%s_%s.png' % (pid, mood)).convert('RGBA')).astype(int)


def offset(a, b):
    """How far b's torso sits from a's."""
    best = None
    for dy in range(-2, 14):
        for dx in range(-10, 11):
            u = a[86:114, 52:92]; v = b[86 + dy:114 + dy, 52 + dx:92 + dx]
            k = v.shape[0]
            e = np.abs(u[:k, :, :3] - v[:, :, :3]).mean() + 40 * (28 - k)
            if best is None or e < best[0]:
                best = (e, dx, dy)
    return best


def hand(skin, light, dark):
    m = np.zeros((28, 24), int)                      # 1 skin, 2 light, 3 shade
    for i, top in enumerate((6, 2, 1, 4)):
        m[top:15, 2 + i * 4:5 + i * 4] = 1; m[top, 2 + i * 4] = 2; m[top:15, 2 + i * 4] = 2
    m[14:25, 2:17] = 1; m[25:27, 4:16] = 1; m[14:25, 2] = 2; m[16:25, 15:17] = 3
    for k in range(8):                               # the thumb, towards the head
        m[20 - k:23 - k, 15 + k * 5 // 8:18 + k * 5 // 8] = 1
    m[18, 5:13] = 3; m[21, 7:14] = 3
    out = np.zeros(m.shape + (4,), int)
    for v, c in ((1, skin), (2, light), (3, dark)):
        out[m == v] = tuple(c) + (255,)
    s = m > 0; d = s.copy()
    d[1:] |= s[:-1]; d[:-1] |= s[1:]; d[:, 1:] |= s[:, :-1]; d[:, :-1] |= s[:, 1:]
    out[d & ~s] = INK
    return out


def make(pid):
    ex, ne = load(pid, 'excited'), load(pid, 'neutral')
    seam, cut, grow = ARM[pid]
    err, dx, dy = offset(ex, ne)
    arm = np.zeros((190, 128, 4), int)               # 54 rows of headroom while it is put together
    top = None
    for y in range(136):
        row = ex[y, :, 3] > 40
        xs = np.flatnonzero(row)
        if not len(xs) or xs[0] > 27:
            continue
        end = xs[0]
        while end < 128 and row[end]:
            end += 1
        if top is None:
            if end > 45:                             # hair, not the hand yet
                continue
            top = y
        arm[y + 54, xs[0]:min(end, seam)] = ex[y, xs[0]:min(end, seam)]
    long = arm.copy()
    long[:cut + 54 - grow] = arm[grow:cut + 54]      # lift everything above the cut
    for k in range(grow):                            # one bare stretch of forearm, repeated: a straight edge
        long[cut + 54 - grow + k] = arm[cut + 54]
    fist = top + 54 - grow
    body = long[fist + 6:fist + 14]                  # skin tones from the hand itself
    px = body[body[:, :, 3] > 0][:, :3]; px = px[np.argsort(px.sum(1))]
    skin, light, dark = px[len(px) * 6 // 10], px[len(px) * 9 // 10], px[len(px) * 35 // 100]
    wrist = fist + 23
    xs = np.flatnonzero(long[wrist + 1, :, 3] > 0); mid = (xs[0] + xs[-1]) // 2
    long[:wrist] = 0
    h = hand(skin, light, dark)
    y0, x0 = wrist - 27, max(0, mid - 10)
    m = h[:, :, 3] > 0
    long[y0:y0 + 28, x0:x0 + 24][m] = h[m]
    # Under it: the neutral portrait, moved to where the arm's own shoulder is, without that side's hanging arm.
    out = np.zeros((190, 128, 4), int)
    shoulder = cut_shoulder(ex, seam)
    low = [next((y for y in range(shoulder - 12, 136) if ex[y, x, 3] > 40 and x > 27), 0) + 3 for x in range(128)]    # the arm covers from here down
    for y in range(136):
        for x in range(128):
            sy, sx = y + dy, x + dx
            if 0 <= sy < 136 and 0 <= sx < 128 and ne[sy, sx, 3] and not (x < seam and (y > low[x] or x < seam - 9 and y > shoulder)):
                out[y + 54, x] = ne[sy, sx]
    m = long[:, :, 3] > 0
    out[m] = long[m]
    for x in range(seam - 14, seam + 2):             # close the join: no gaps in the shoulder, and an outline along it
        col = [y for y in range(shoulder + 44, shoulder + 70) if out[y, x, 3] > 40]
        if col:
            floor = next(y for y in range(shoulder + 66, 189) if out[y, x, 3] > 40)
            for y in range(col[0], floor if floor - col[0] <= 12 else col[0]):
                if y > col[0] and (out[y, x, 3] <= 40 or out[y, x, :3].sum() < 130 and y < floor):
                    out[y, x] = out[floor + 3, x]
    solid = out[:, :, 3] > 40
    for y in range(shoulder + 46, shoulder + 72):
        for x in range(seam - 16, seam + 3):
            if solid[y, x] and not (solid[y - 1, x] and solid[y, x - 1] and solid[y, x + 1]):
                out[y, x] = INK
    im = np.roll(out, (dy, dx), (0, 1))              # back to where the neutral portrait sits
    im = im[34:170]                                  # 20 rows of headroom above the portrait's own frame
    Image.fromarray(im.astype('uint8'), 'RGBA').save(os.path.join(ROOT, 'assets/v3/stage/raised_%s.png' % pid), optimize=True)
    print(pid, 'offset', dx, dy, round(float(err), 1), 'fist', top)


def cut_shoulder(ex, seam):
    """First row where the arm meets the torso."""
    for y in range(74, 136):
        if ex[y, seam - 4:seam + 5, 3].min() > 40 and ex[y, :26, 3].max() > 40:
            return y
    return 90


if __name__ == '__main__':
    for pid in ARM:
        make(pid)
