"""Story frames and mission pictures in the v3 look. Shot choice and direction (who is large, who
is ringed, which way the class looks) come unchanged from tools/art/cinematic_frames.py; this file
only repaints them. Writes assets/v3/cinematic/<mission>/<frame>[_kr].png and assets/v3/thumbs/.
Beats in cinematic_frames.RECAST go to <frame>_c2[_kr].png; `cinema.py recast` paints only those."""
import json, os, sys
from PIL import Image, ImageEnhance
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE); sys.path.insert(0, os.path.dirname(HERE))
import cinematic_frames as F           # noqa: E402
import closeup as CU                   # noqa: E402
from paint import C, RAMP as R, INK, hx   # noqa: E402

V3 = os.path.join(F.ROOT, 'assets', 'v3')
_c = {}


def im(rel):
    if rel not in _c:
        _c[rel] = Image.open(os.path.join(V3, rel)).convert('RGBA')
    return _c[rel]


def backdrop(style):
    k = 'bg' + style
    if k not in _c:
        c = C(480, 270, 0, 6)
        CU.W, CU.H, CU.OX, CU.OY = 480, 270, 0, 6
        CU.wall(c, style); CU.floor(c, style)
        CU.board(c, 140, 4, 200, 74, style)
        CU.poster(c, 60, 14, 34, 46, 1); CU.poster(c, 100, 18, 34, 46, 2); CU.poster(c, 352, 16, 34, 46, 3)
        CU.window(c, -24, 6, 74, 66); CU.window(c, 432, 6, 74, 66)
        CU.plant(c, 398, 74, 1)
        c.a = c.a * .97 + hx('#ffd9a0') * .03
        # clean board face for the lesson's own work
        face = R['paper'][5] if style == 'us' else hx('#33685a')
        c.r(146, 10, 188, 60, face)
        _c[k] = Image.fromarray(c.a.clip(0, 255).round().astype(np.uint8), 'RGB').convert('RGBA')
    return _c[k].copy()


def room(look):
    ink = ('ink', 'slate', 'blue') if look == 'us' else ('chalk', 'chalk_gy', 'yellow')
    return backdrop(look), (142, 15, 196, 62), ink


FR = {0: 0, 1: 1, 2: 2, 3: 3, 4: 4, 5: 5}


def spots(arr):
    """(x, y, scale); feet line = y + 64. Two rows, centre kept open under the board."""
    if arr.startswith('ushape'):
        s = [(136, 72), (304, 72), (62, 82), (378, 82), (6, 102), (434, 102), (220, 68), (100, 110), (340, 110)]
    elif arr.startswith('clusters'):
        s = [(56, 74), (104, 74), (336, 74), (384, 74), (34, 104), (82, 104), (358, 104), (406, 104)]
    else:
        s = [(36, 72), (96, 72), (344, 72), (404, 72), (220, 74), (8, 104), (68, 104), (372, 104), (432, 104)]
    return [(x, y, 4 if y > 100 else 3) for x, y in s]


def tint(i, amt):
    a = np.array(i, np.float32); a[..., :3] = a[..., :3] * (1 - amt) + hx('#2a2440') * amt
    return Image.fromarray(a.clip(0, 255).astype(np.uint8), 'RGBA')


def draw_student(img, pid, frame, x, y, k, look, darken=0.0):
    s = im('cast/%s_seat.png' % pid).crop((FR.get(frame, 0) * 40, 0, FR.get(frame, 0) * 40 + 40, 64))
    d = im('props/desk_%s_%d.png' % (look, (x + y) % 4))
    sh = Image.new('RGBA', (44, 8), (40, 26, 60, 70))
    img.alpha_composite(sh, (max(0, x - 2), y + 62))
    if darken:
        s, d = tint(s, darken), tint(d, darken)
    if x >= 0:
        img.alpha_composite(s, (x, y)); img.alpha_composite(d, (x + 2, y + 34))


def class_layer(look, cfg, focus=(), frames=None, darken_others=0.0, skip=(), empty=False, focus_frac=0.7):
    img = Image.new('RGBA', (480, 270), (0, 0, 0, 0))
    ids = [r['id'] for r in cfg.get('roster', [])]
    sp = spots(str(cfg.get('arrangement', 'rows')))[:max(len(ids), 1)]
    placed = {}
    for (x, y, k), (n, pid) in sorted(zip(sp, enumerate(ids)), key=lambda t: t[0][1]):
        if empty:
            img.alpha_composite(im('props/desk_%s_%d.png' % (look, (x + y) % 4)), (x + 2, y + 34)); continue
        if pid in skip:
            continue
        draw_student(img, pid, (frames or {}).get(pid, (n * 3) % 2), x, y, k, look, 0.0 if pid in focus else darken_others * .8)
        placed[pid] = (x, y)
    for pid in focus:
        if pid in placed:
            ring(img, placed[pid][0] + 20, placed[pid][1] + 18, 26, focus_frac)
    return img


def ring(img, cx, cy, r, frac=0.7):
    """The game's own think ring: chalk ticks."""
    c = C(480, 270, clear=True)
    n = 24 if r < 40 else 40
    for i in range(n):
        a = -np.pi / 2 + 2 * np.pi * (i + .5) / n
        x, y = cx + r * np.cos(a), cy + r * np.sin(a)
        c.disc(x, y, 3, 3, INK)
        c.disc(x, y, 2, 2, R['gold'][4] if i < n * frac else R['stone'][1])
    a = np.dstack([c.a, (c.al > .5) * 255]).astype(np.uint8)
    img.alpha_composite(Image.fromarray(a, 'RGBA'))


def portrait(pid, mood):
    for m in (mood, 'neutral'):
        if os.path.exists(os.path.join(V3, 'portraits', '%s_%s.png' % (pid, m))):
            return im('portraits/%s_%s.png' % (pid, m))


def bust(img, port, right=True, k=3, desk_look=None):
    x, y = 176, 38
    if not desk_look:                     # adults are drawn live by the game, so they can move
        return x, y
    ring(img, x + 64, y + 60, 72, 0.55)
    img.alpha_composite(port, (x, y))
    if desk_look:
        img.alpha_composite(im('stage/desk_%s.png' % desk_look), (90, 158))
    return x, y


def teacher(k, x, y, col=1):
    def go(img):
        t = im('cast/teacher_walk.png').crop((32 * col, 192, 32 * col + 32, 256))
        img.alpha_composite(t.resize((32 * k, 64 * k), Image.NEAREST), (x, y))
    return go


def main(recast_only=False):
    F.room, F.class_layer, F.portrait, F.foreground_bust = room, class_layer, portrait, bust
    F.ring = lambda *a, **k: None if a[3] == 70 else ring(*a, **k)
    F.DEAD = (146, 10, 188, 60)
    F.teacher_walking = teacher(1, 224, 116, 0)
    F.B.teacher_frame = lambda *a: Image.new('RGBA', (1, 1))
    ch = json.load(open(os.path.join(F.ROOT, 'data', 'narrative', 'chapters.json'), encoding='utf8'))['chapters']
    for sid, c in ch.items():
        cfg = json.load(open(os.path.join(F.ROOT, 'data', 'scenarios', sid + '.json'), encoding='utf8'))
        d = os.path.join(V3, 'cinematic', sid); os.makedirs(d, exist_ok=True)
        for look in ('us', 'kr'):
            shots = [('title', None, 'wide')] + [(str(i), b, None) for i, b in enumerate(c.get('intro', []))] + [('outro', {'speaker': 'vee', 'mood': 'warm', 'text': ''}, 'adult')]
            for name, beat, kind in shots:
                recast = name.isdigit() and int(name) in F.RECAST.get(sid, {})
                if recast_only and not recast:
                    continue
                f = F.frame_for(sid, cfg, beat, look, name, kind).convert('RGBA')
                if beat and beat.get('speaker') == 'you':
                    teacher(1, 224, 118, 1)(f)
                f.convert('RGB').quantize(160, dither=0).save(os.path.join(d, name + ('_c2' if recast else '') + ('_kr' if look == 'kr' else '') + '.png'), optimize=True)
        if not recast_only:
            thumb(sid, cfg)


SEATS = {'ushape6': [(7, 4), (7, 6), (10, 8), (13, 8), (16, 4), (16, 6)],
         'ushape': [(4, 3), (4, 5), (4, 7), (8, 9), (11, 9), (14, 9), (18, 3), (18, 5), (18, 7)],
         'clusters8': [(7, 5), (9, 5), (7, 7), (9, 7), (14, 5), (16, 5), (14, 7), (16, 7)],
         'rows8': [(6, 5), (8, 5), (15, 5), (17, 5), (6, 8), (8, 8), (15, 8), (17, 8)],
         'rows': [(x, y) for y in (3, 6, 9) for x in (4, 8, 12, 16, 20)]}


def thumb(sid, cfg):
    seats = SEATS[cfg.get('arrangement', 'rows')]
    for look in ('us', 'kr'):
        img = im('stage/room_%s.png' % look).copy()
        ox, oy = 200 + 96, 80 + 78
        for n, s in enumerate(sorted(range(len(seats)), key=lambda i: seats[i][1])):
            x, y = seats[s]
            px, py = ox + x * 32, oy + y * 32
            who = next((r['id'] for r in cfg.get('roster', []) if r.get('seat') == s), None)
            if who:
                img.alpha_composite(im('cast/%s_seat.png' % who).crop((0, 0, 40, 64)), (px - 4, py + 26 - 64))
            img.alpha_composite(im('props/desk_%s_%d.png' % (look, abs(x * 3 + y * 5) % 4)), (px - 2, py + 1))
        img.alpha_composite(im('cast/teacher_walk.png').crop((32, 0, 64, 64)), (ox + 11 * 32, oy + 3 * 32 - 64))
        w, h = 672, 378
        out = img.crop((ox + 32, oy - 8, ox + 32 + w, oy - 8 + h)).convert('RGB').resize((448, 252), Image.LANCZOS)
        os.makedirs(os.path.join(V3, 'thumbs'), exist_ok=True)
        out.quantize(200, dither=0).save(os.path.join(V3, 'thumbs', sid + ('_kr' if look == 'kr' else '') + '.png'), optimize=True)


if __name__ == '__main__':
    main('recast' in sys.argv[1:])
