"""Seated idle frames built from each character's own front/side walk cells (nothing repainted
beyond eyes, mouth and the raised arm). 10 frames of 40x64: see cast.FRAMES."""
import numpy as np
from scipy import ndimage as nd

CW, CH, W = 32, 64, 40
INK = np.array([18, 14, 24, 255], np.uint8)
# (left eye box, right eye box, chin row, short sleeves) in the 32x64 front-stand cell; x1/y1 inclusive
FACE = {
    'deshawn_offtask': ((9, 24, 12, 26), (17, 24, 20, 26), 30, False),
    'diego_ell': ((10, 26, 12, 29), (18, 26, 20, 29), 33, True),
    'jordan_skeptic': ((10, 25, 13, 27), (17, 25, 21, 27), 32, False),
    'marcus_volatile': ((9, 25, 12, 28), (17, 25, 20, 28), 32, True),
    'meilin_anxious': ((10, 23, 13, 26), (18, 23, 21, 26), 30, False),
    'noah_g5_fractions': ((10, 24, 13, 28), (18, 24, 20, 28), 32, True),
    'priya_quiet': ((9, 26, 12, 28), (18, 26, 21, 28), 31, False),
    'riley_avoidant': ((10, 27, 12, 28), (17, 27, 20, 28), 31, False),
    'sam_withdrawn': ((10, 29, 13, 31), (18, 29, 21, 31), 34, False),
    'talia_dominator': ((10, 26, 12, 29), (18, 26, 20, 29), 34, False),
}

CLOTH = {'deshawn_offtask': (88, 150, 62), 'diego_ell': (226, 34, 24), 'jordan_skeptic': (62, 104, 62),
         'marcus_volatile': (250, 112, 8), 'meilin_anxious': (92, 172, 168), 'noah_g5_fractions': (236, 214, 190),
         'priya_quiet': (48, 54, 112), 'riley_avoidant': (118, 58, 142), 'sam_withdrawn': (138, 132, 134),
         'talia_dominator': (222, 48, 116)}


def cell(sheet, row, col=1):
    return sheet[row * CH:(row + 1) * CH, col * CW:(col + 1) * CW].copy()


def skin_of(a, box):
    x0, y0, x1, y1 = box
    r = a[y0 - 1:y1 + 3, 8:22].reshape(-1, 4)
    r = r[(r[:, 3] > 0) & (r[:, :3].sum(1) > 330) & (r[:, 0].astype(int) > r[:, 2].astype(int) + 25)]
    return np.append(np.median(r[:, :3], 0), 255).astype(np.uint8) if len(r) else np.array([217, 160, 122, 255], np.uint8)


def close_eyes(a, face, low=0):
    a = a.copy()
    for b in face[:2]:
        s = skin_of(a, b)
        x0, y0, x1, y1 = b
        a[y0:y1 + 1, x0:x1 + 1] = s
        a[min(y1 + low, 63), x0:x1 + 1] = (s * 0.32).astype(np.uint8) | np.array([0, 0, 0, 255], np.uint8)
    return a


def wide(a, dx=4):
    o = np.zeros((CH, W, 4), np.uint8)
    o[:, dx:dx + CW] = a
    return o


def sink(a, row=44, n=1):
    o = a.copy()
    o[n:row + n] = a[:row]
    o[:n] = 0
    return o


def head_shift(a, chin, dy, dx=0):
    o = a.copy()
    head = a[:chin + 1].copy()
    o[:chin - 2] = 0
    o[chin - 2:chin + 1][a[chin - 2:chin + 1, :, :3].sum(2) > 0] = INK
    t = np.zeros_like(a)
    t[dy:chin + 1 + dy] = head
    t = np.roll(t, dx, 1)
    m = t[..., 3] > 0
    o[m] = t[m]
    return o


def raise_hand(pid, a, face, wave=0):
    """Arm straight up beside the head, on the viewer's right."""
    o = wide(a)
    cloth = np.array(CLOTH[pid] + (255,), np.uint8)
    skin = skin_of(a, face[0])
    shade = lambda c, k: np.append((c[:3] * k).astype(np.uint8), 255).astype(np.uint8)
    o[39:, 30:] = 0                             # the lowered arm on that side
    arm = np.zeros((CH, W, 4), np.uint8)
    x = 32 + wave
    for y in range(14, 41):                      # shoulder leans out, forearm goes up
        cx = x if y < 30 else x - (y - 30) // 3
        c = cloth if (y >= (30 if face[3] else 22)) else skin
        arm[y, cx - 2:cx + 2] = c
        arm[y, cx + 1] = shade(c, 0.78)
    arm[13:19, x - 3:x + 3] = skin               # open palm with fingers
    arm[12, [x - 3, x - 1, x + 1]] = skin
    arm[13:19, x + 2] = shade(skin, 0.8)
    solid = arm[..., 3] > 0
    ring = nd.binary_dilation(solid) & ~solid
    arm[ring] = INK
    m = arm[..., 3] > 0
    behind = o[..., 3] > 0
    keep_head = np.zeros_like(m)
    keep_head[:face[2]] = behind[:face[2]]       # the arm passes behind the hair
    o[m & ~keep_head] = arm[m & ~keep_head]
    return o


def talk(a, face):
    a = a.copy()
    y = face[2] - 2
    cx = (face[0][0] + face[1][2] + 1) // 2
    a[y - 1:y + 1, cx - 1:cx + 2] = np.array([92, 34, 34, 255], np.uint8)
    a[y, cx] = np.array([190, 92, 84, 255], np.uint8)
    return a


def soften_marcus(sheet):
    """The source gives this student a permanent scowl on the map; his expression belongs to the
    encounter portraits, so the map sprite gets level brows."""
    for c in range(3):
        a = sheet[:CH, c * CW:(c + 1) * CW]
        top = np.where(a[..., 3].any(1))[0][0]
        d = top - 7
        skin = skin_of(a, (9, 25, 12, 28))
        reg = a[21 + d:25 + d, 9:22]
        reg[reg[..., :3].astype(int).sum(2) < 330] = skin
        brow = np.array([74, 44, 34, 255], np.uint8)
        a[23 + d, 9:13] = brow
        a[23 + d, 17:21] = brow


def build_all(sheets, save):
    soften_marcus(sheets['marcus_volatile'])
    save(sheets['marcus_volatile'], 'cast/marcus_volatile_walk.png')
    for pid, face in FACE.items():
        s = sheets[pid]
        a = cell(s, 0)
        chin = face[2]
        blink = close_eyes(a, face)
        fr = [wide(a), wide(sink(a)), wide(cell(s, 1)), wide(cell(s, 2)), raise_hand(pid, a, face),
              wide(head_shift(close_eyes(a, face), chin, 4)), wide(blink),
              wide(head_shift(close_eyes(a, face), chin, 2, 1)), wide(talk(a, face)), raise_hand(pid, sink(a), face, 1)]
        save(np.concatenate(fr, 1), 'cast/%s_seat.png' % pid)
