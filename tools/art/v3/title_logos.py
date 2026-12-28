"""Three title-screen drafts: a logo, buttons and icons for each. All letter shapes are drawn here
as polygons and strokes (no font), cut to hard pixels at the size of the scene's texels.
Writes assets/v3/title/drafts/. Shown x2, like the school.

    py -3 tools/art/v3/title_logos.py
"""
import math
import random
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parents[3] / "assets" / "v3" / "title" / "drafts"
S = 8
INK, CREAM = "#2b2332", "#fff6dc"


# --- shapes -----------------------------------------------------------------------
# A shape is a list of ("+" or "-", polygon) in texels.

def bar(x0, y0, x1, y1):
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


def cut(x0, y0, x1, y1, c, which="abcd"):
    """A box with cut corners: a top left, b top right, c bottom right, d bottom left."""
    p = []
    p += [(x0, y0 + c), (x0 + c, y0)] if "a" in which else [(x0, y0)]
    p += [(x1 - c, y0), (x1, y0 + c)] if "b" in which else [(x1, y0)]
    p += [(x1, y1 - c), (x1 - c, y1)] if "c" in which else [(x1, y1)]
    p += [(x0 + c, y1), (x0, y1 - c)] if "d" in which else [(x0, y1)]
    return p


def letter(ch, w, h, t, c, v=None):
    """Heavy sign letters. t: upright weight, v: weight of the level strokes, c: corner cut."""
    v = v or t
    m = h * 0.5
    i = max(1.0, c * 0.45)
    if ch == "C":
        return [("+", cut(0, 0, w, h, c)), ("-", cut(t, v, w - t, h - v, i)), ("-", bar(w - t - 0.1, h * 0.36, w + 1, h * 0.64))]
    if ch == "H":
        return [("+", bar(0, 0, t, h)), ("+", bar(w - t, 0, w, h)), ("+", bar(0, m - v / 2, w, m + v / 2))]
    if ch == "A":
        return [("+", cut(0, 0, w, h, c * 1.5, "ab")), ("-", cut(t, v, w - t, h * 0.52, i, "ab")), ("-", bar(t, h * 0.52 + v, w - t, h + 1))]
    if ch == "L":
        return [("+", bar(0, 0, t, h)), ("+", bar(0, h - v, w, h))]
    if ch == "K":
        k = t * 1.18
        return [("+", bar(0, 0, t, h)), ("+", [(t - 1, m - k * 0.1), (w - k, 0), (w, 0), (w, v * 0.35), (t + k * 0.35, m + k * 0.55), (t - 1, m + k * 0.9)]),
                ("+", [(t + k * 0.05, m), (t + k * 0.95, m - k * 0.6), (w, h - v * 0.35), (w, h), (w - k, h)])]
    if ch == "N":
        return [("+", bar(0, 0, t, h)), ("+", bar(w - t, 0, w, h)), ("+", [(0, 0), (t, 0), (w, h), (w - t, h)])]
    if ch == "E":
        return [("+", bar(0, 0, t, h)), ("+", bar(0, 0, w, v)), ("+", bar(0, h - v, w, h)), ("+", bar(0, m - v / 2, w * 0.86, m + v / 2))]
    if ch == "P":
        return [("+", cut(0, 0, w, h * 0.62, c, "bc")), ("+", bar(0, 0, t, h)), ("-", cut(t, v, w - t, h * 0.62 - v, i, "bc"))]
    if ch == "Y":
        return [("+", [(0, 0), (t, 0), (w / 2, h * 0.36), (w - t, 0), (w, 0), (w, h * 0.12), (w / 2 + t / 2, h * 0.58), (w / 2 + t / 2, h), (w / 2 - t / 2, h), (w / 2 - t / 2, h * 0.58), (0, h * 0.12)])]
    raise KeyError(ch)


def cut_mask(size, shape, at=(0, 0), turn=0.0, about=None):
    im = Image.new("L", (size[0] * S, size[1] * S), 0)
    d = ImageDraw.Draw(im)
    a = math.radians(turn)
    cx, cy = about or (0, 0)
    for op, poly in shape:
        pts = []
        for x, y in poly:
            x, y = x - cx, y - cy
            pts.append(((x * math.cos(a) - y * math.sin(a) + cx + at[0]) * S, (x * math.sin(a) + y * math.cos(a) + cy + at[1]) * S))
        d.polygon(pts, fill=255 if op == "+" else 0)
    return im.resize(size, Image.BOX).point(lambda q: 255 if q >= 128 else 0)


def stroke_mask(size, pts, width, closed=False):
    """A brush line through the points (Catmull-Rom). width: number or list, one per point."""
    ws = width if isinstance(width, list) else [width] * len(pts)
    im = Image.new("L", (size[0] * S, size[1] * S), 0)
    d = ImageDraw.Draw(im)
    p = [pts[0]] + pts + [pts[-1]]
    q = [ws[0]] + ws + [ws[-1]]
    for i in range(1, len(p) - 2):
        for k in range(61):
            t = k / 60.0
            f = lambda a, b, c, e: 0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - e) * t * t + (3 * b - a - 3 * c + e) * t ** 3)
            x, y = (f(p[i - 1][j], p[i][j], p[i + 1][j], p[i + 2][j]) for j in (0, 1))
            r = (q[i] + (q[i + 1] - q[i]) * t) / 2
            d.ellipse([(x - r) * S, (y - r) * S, (x + r) * S, (y + r) * S], fill=255)
    return im.resize(size, Image.BOX).point(lambda v: 255 if v >= 128 else 0)


def amp(x, y, w, h):
    """The one-line ampersand every logo shares, so all three stay the same brand."""
    p = [(0.98, 0.98), (0.66, 0.66), (0.30, 0.28), (0.30, 0.09), (0.47, 0.01), (0.64, 0.12), (0.58, 0.32), (0.22, 0.56), (0.08, 0.78), (0.24, 0.97), (0.52, 0.93), (0.76, 0.74), (0.90, 0.50)]
    return [(x + a * w, y + b * h) for a, b in p]


# --- pixels -----------------------------------------------------------------------

def shift(m, dx, dy):
    o = Image.new("L", m.size, 0)
    o.paste(m, (dx, dy))
    return o


def grow(m, n):
    """Outline: n texels out, with round corners."""
    o = m
    for k in range(n):
        o = ImageChops.lighter(o, ImageChops.lighter(ImageChops.lighter(shift(o, 1, 0), shift(o, -1, 0)), ImageChops.lighter(shift(o, 0, 1), shift(o, 0, -1))))
        if k % 2 == 0 and n > 1:
            o = o.filter(ImageFilter.MaxFilter(3)) if k == 0 and n > 2 else o
    return o


def close(m, n=2):
    """Fill slits and pinholes too small to read as letter shapes."""
    o = Image.new("L", (m.width + 8 * n, m.height + 8 * n), 0)      # room, or the filter sticks to the edges
    o.paste(m, (4 * n, 4 * n))
    for _ in range(n):
        o = o.filter(ImageFilter.MaxFilter(3))
    for _ in range(n):
        o = o.filter(ImageFilter.MinFilter(3))
    return ImageChops.lighter(o.crop((4 * n, 4 * n, 4 * n + m.width, 4 * n + m.height)), m)


def fill(im, m, colour):
    im.paste(Image.new("RGBA", im.size, colour), (0, 0), m)


def less(a, b):
    return ImageChops.subtract(a, b)


def solid(im, masks, faces, side, depth, edge=2, ink=INK, grain=0, seed=3):
    """Letters with one weight of outline, a straight-down side and a lit face.
    faces: per mask (light, base, shade)."""
    body = Image.new("L", im.size, 0)
    for m in masks:
        body = ImageChops.lighter(body, m)
    side_m = body
    for k in range(1, depth + 1):
        side_m = ImageChops.lighter(side_m, shift(body, 0, k))
    fill(im, close(grow(side_m, edge)), ink)
    fill(im, less(side_m, body), side)
    r = random.Random(seed)
    for m, (hi, base, low) in zip(masks, faces):
        fill(im, m, base)
        x0, y0, x1, y1 = m.getbbox()
        band = Image.new("L", im.size, 0)
        ImageDraw.Draw(band).rectangle([0, y0 + int((y1 - y0) * 0.60), im.width, im.height], fill=255)
        fill(im, ImageChops.multiply(m, band), low)
        fill(im, less(m, shift(m, 0, 1)), hi)              # light catches every upper edge
        if grain:
            g = Image.new("L", im.size, 0)
            px = g.load()
            for _ in range(int((x1 - x0) * (y1 - y0) * grain)):
                x, y = r.randrange(x0, x1), r.randrange(y0, y1)
                px[x, y] = 255
                if x + 1 < x1:
                    px[x + 1, y] = 255
            fill(im, ImageChops.multiply(g, m), low)
    return im


def new(w, h):
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


def word(size, text, x, y, w, h, t, c, gap, v=None, moves=None):
    out = []
    for i, ch in enumerate(text):
        dy, turn = (moves[i] if moves else (0, 0))
        out.append(cut_mask(size, letter(ch, w, h, t, c, v), (x + i * (w + gap), y + dy), turn, (w / 2, h / 2)))
    return out


def coin(im, cx, cy, r, face=("#fff0a8", "#ffce3a", "#eda92c"), rim="#c47a1e", mark="#7a3d16", thick=3):
    d = ImageDraw.Draw(im)
    size = im.size
    disc = lambda rr, oy=0: cut_mask(size, [("+", [(cx + rr * math.cos(a * math.tau / 72), cy + oy + rr * math.sin(a * math.tau / 72)) for a in range(72)])])
    side = disc(r)
    for k in range(1, thick + 1):
        side = ImageChops.lighter(side, disc(r, k))
    fill(im, grow(side, 2), INK)
    fill(im, side, rim)
    fill(im, disc(r), face[1])
    fill(im, less(disc(r), shift(disc(r), 0, 1)), face[0])
    fill(im, less(disc(r - 2), disc(r - 3)), face[2])
    a = stroke_mask(size, amp(cx - r * 0.52, cy - r * 0.60, r * 1.08, r * 1.2), max(2.4, r * 0.25))
    fill(im, a, mark)


# --- A: the school wears its name ----------------------------------------------------

def logo_a():
    """Two halves for the two wings, with their frames; the coin sits on the tower."""
    h = 37
    for name, text, w in (("a_chalk", "CHALK", 18), ("a_chance", "CHANCE", 16)):
        gap = 3
        W = len(text) * (w + gap) - gap + (8 if text == "CHALK" else 20)
        size = (W, 60)
        im = new(*size)
        d = ImageDraw.Draw(im)
        for y in (28, 48):                                 # the rails the letters are bolted to
            d.rectangle([1, y, W - 2, y + 3], fill=INK)
            d.line([2, y + 1, W - 3, y + 1], fill="#a5907d")
        for k in range(len(text) + 1):
            x = min(W - 5, 3 + round(k * (W - 9) / len(text)))
            d.rectangle([x - 1, 34, x + 2, 59], fill=INK)
            d.line([x, 34, x, 59], fill="#a5907d")
        moves = [(0, 0)] * len(text)
        if text == "CHANCE":
            moves[5] = (6, 15)                              # one bolt has gone: nobody planned that
        faces = [("#ffffff", CREAM, "#ecd9b4")] * 5 if text == "CHALK" else [("#fff0a8", "#ffce3a", "#f3a83a")] * 6
        ms = word(size, text, 4, 5, w, h, 6, 4, gap, 7, moves)
        if text == "CHANCE":
            ms[5] = shift(ms[5], 5, 0)
        solid(im, ms, faces, "#a8433c", 4)
        im.save(OUT / (name + ".png"))
    im = new(40, 42)
    coin(im, 20, 16, 13)
    im.save(OUT / "a_coin.png")


# --- B: big sky ------------------------------------------------------------------------

def die(im, x, y, s):
    """A die mid-tumble. The front has the ampersand, the other sides have pips."""
    size = im.size
    ux, uy = (s * 0.97, -s * 0.17), (s * 0.17, s * 0.97)      # front edges
    k = (s * 0.30, -s * 0.34)                                 # depth edge
    P = lambda a, b, c: (x + ux[0] * a + uy[0] * b + k[0] * c, y + ux[1] * a + uy[1] * b + k[1] * c)
    front = cut_mask(size, [("+", [P(0, 0, 0), P(1, 0, 0), P(1, 1, 0), P(0, 1, 0)])])
    top = cut_mask(size, [("+", [P(0, 0, 0), P(0, 0, 1), P(1, 0, 1), P(1, 0, 0)])])
    side = cut_mask(size, [("+", [P(1, 0, 0), P(1, 0, 1), P(1, 1, 1), P(1, 1, 0)])])
    whole = ImageChops.lighter(front, ImageChops.lighter(top, side))
    fill(im, grow(whole, 2), INK)
    fill(im, front, "#ec6a55")
    fill(im, side, "#a8332f")
    fill(im, top, "#ff9b82")
    pips = Image.new("L", size, 0)
    d = ImageDraw.Draw(pips)
    for a, c in ((0.25, 0.5), (0.5, 0.5), (0.75, 0.5)):
        q = P(a, 0, c)
        d.ellipse([q[0] - 2, q[1] - 1, q[0] + 1, q[1] + 1], fill=255)
    for b, c in ((0.28, 0.5), (0.72, 0.5)):
        q = P(1, b, c)
        d.ellipse([q[0] - 1, q[1] - 2, q[0] + 1, q[1] + 1], fill=255)
    fill(im, pips, CREAM)
    pts = [(P(u, v, 0)) for u, v in ((a, b) for a, b in amp(0.17, 0.12, 0.70, 0.76))]
    fill(im, stroke_mask(size, pts, s * 0.145), "#ffffff")


def logo_b():
    size = (216, 122)
    im = new(*size)
    chalk = word(size, "CHALK", 7, 9, 29, 38, 10, 6, 3, 10, [(1, -4), (-1, 2), (0, -2), (1, 0), (0, 3)])
    chance = word(size, "CHANCE", 7, 58, 30.5, 38, 10.5, 6, 3, 10, [(0, 2), (1, -2), (-1, 3), (1, -3), (0, 2), (0, -2)])
    solid(im, chance, [("#fff3b0", "#ffce3a", "#f5a436")] * 6, "#b0432f", 5, 3)
    solid(im, chalk, [("#ffffff", "#fffaf0", "#dfe6e6")] * 5, "#3f7f86", 5, 3, grain=0.02)
    specks(im)
    die(im, 170, 15, 30)
    tag = cut_mask(size, [("+", cut(8, 103, 186, 121, 3))])      # the tagline hangs from the logo's own outline
    fill(under := new(*size), tag, INK)
    under.alpha_composite(im)
    specks(under)
    under.save(OUT / "b_logo.png")


def specks(im, most=70):
    """Scraps of sky shut in between two words become outline."""
    px, seen = im.load(), set()
    for y in range(im.height):
        for x in range(im.width):
            if px[x, y][3] or (x, y) in seen:
                continue
            todo, got, edge = [(x, y)], [], False
            seen.add((x, y))
            while todo:
                a, b = todo.pop()
                got.append((a, b))
                for q in ((a + 1, b), (a - 1, b), (a, b + 1), (a, b - 1)):
                    if not (0 <= q[0] < im.width and 0 <= q[1] < im.height):
                        edge = True
                    elif not px[q][3] and q not in seen:
                        seen.add(q)
                        todo.append(q)
            if not edge and len(got) < most:
                for q in got:
                    px[q] = (43, 35, 50, 255)


def bush(name, W, H, top, seed, deep=4):
    """Dark leaves close to the viewer: rows of leaves, lit at the crown and quiet lower down."""
    r = random.Random(seed)
    im = new(W, H)
    body = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(body)
    for x in range(-4, W + 6, 5):
        y = top(x) + r.randrange(0, 4)
        q = r.choice([6, 7, 8])
        if y < H + 8:
            d.ellipse([x - q, y - 2, x + q, y + 2 * q], fill=255)
            d.rectangle([x - 5, min(y + q, H), x + 5, H], fill=255)
    fill(im, grow(body, 2), INK)
    fill(im, body, "#1b3f35")
    d = ImageDraw.Draw(im)
    bp = body.load()
    rows = [(1, "#4f9560", "#76b567"), (6, "#3a7c52", "#4f9560"), (12, "#2c6047", "#3a7c52"), (19, "#234f3f", "#2c6047")]
    for depth, leaf, lit in reversed(rows[:deep]):
        for x in range(-2, W + 4, 6):
            X = x + r.randrange(-1, 2) + (depth % 2) * 3
            y = int(top(X)) + depth + r.randrange(0, 4)
            lean = r.choice([-1, 1])
            m = Image.new("L", (W, H), 0)
            ImageDraw.Draw(m).polygon([(X - 4, y + 3), (X + lean, y - 1), (X + 4, y + 3), (X - lean, y + 7)], fill=255)
            m = ImageChops.multiply(m, body)
            fill(im, less(shift(m, 0, 1), m), "#173630")
            fill(im, m, leaf)
            fill(im, less(m, shift(m, 0, 2)), lit)
    for _ in range(W // 5):                                # a few leaves deep in the shade
        x, y = r.randrange(0, W - 3), r.randrange(0, H - 2)
        if bp[x, y] and y > top(x) + 32:
            d.line([x, y, x + 2, y], fill="#204a3d")
    im.save(OUT / name)


def leaves():
    bush("b_leaves.png", 300, 120, lambda x: 12 + 4 * math.sin(x / 29.0) + 2.5 * math.sin(x / 11.0 + 1) + (max(0, x - 196) / 62.0) ** 2 * 112, 11, 3)
    bush("a_leaves.png", 660, 34, lambda x: 8 + 2.5 * math.sin(x / 21.0) + 1.5 * math.sin(x / 9.0), 4, 1)


# --- C: the school says it ----------------------------------------------------------------

def chalk_line(im, m, colour, dust, seed):
    """A chalk stroke: a little broken at the edge, never blurred."""
    r = random.Random(seed)
    edge = less(m, ImageChops.darker(ImageChops.darker(shift(m, 1, 0), shift(m, -1, 0)), ImageChops.darker(shift(m, 0, 1), shift(m, 0, -1))))
    ep, bite = edge.load(), Image.new("L", im.size, 0)
    bp = bite.load()
    for y in range(im.height):
        for x in range(im.width):
            if ep[x, y] and r.random() < 0.10:
                bp[x, y] = 255
    fill(im, m, colour)
    fill(im, bite, dust)


def logo_c():
    size = (206, 126)
    im = new(*size)
    x0, y0, x1, y1 = 16, 3, 201, 119
    R = 24
    ring = []
    for cx, cy, a in ((x1 - R, y0 + R, -90), (x1 - R, y1 - R, 0), (x0 + R, y1 - R, 90), (x0 + R, y0 + R, 180)):
        ring += [(cx + R * math.cos(math.radians(a + k * 5)), cy + R * math.sin(math.radians(a + k * 5))) for k in range(19)]
    body = cut_mask(size, [("+", ring), ("+", [(x0 + 1, 66), (1, 100), (x0 + 6, 96)])])
    side = ImageChops.lighter(body, ImageChops.lighter(shift(body, 0, 1), ImageChops.lighter(shift(body, 0, 2), shift(body, 0, 3))))
    fill(im, grow(side, 2), INK)
    fill(im, side, "#8a5a36")
    fill(im, body, "#d79a5b")
    fill(im, less(body, shift(body, 0, 1)), "#f3c98a")
    slate = body
    for _ in range(4):
        slate = ImageChops.darker(ImageChops.darker(shift(slate, 1, 0), shift(slate, -1, 0)), ImageChops.darker(shift(slate, 0, 1), shift(slate, 0, -1)))
    fill(im, slate, "#1e4038")
    inner = slate
    for _ in range(1):
        inner = ImageChops.darker(ImageChops.darker(shift(inner, 1, 0), shift(inner, -1, 0)), ImageChops.darker(shift(inner, 0, 1), shift(inner, 0, -1)))
    fill(im, less(slate, inner), "#14302a")
    d = ImageDraw.Draw(im)
    r = random.Random(5)
    for _ in range(26):                                    # wiped chalk
        x, y = r.randrange(x0 + 12, x1 - 24), r.randrange(y0 + 10, y1 - 8)
        d.line([x, y, x + r.randrange(4, 14), y], fill="#28503f")
    # words
    chalk = word(size, "CHALK", 36, 11, 25, 30, 8, 5, 5, 7.5)
    chance = word(size, "CHANCE", 27, 65, 23, 30, 7.5, 5, 5, 7.5)
    for i, m in enumerate(chalk):
        fill(im, shift(m, 2, 2), "#14302a")
        chalk_line(im, m, "#fffaf0", "#b9c8bd", i)
    for i, m in enumerate(chance):
        fill(im, shift(m, 2, 2), "#14302a")
        chalk_line(im, m, "#ffd34e", "#c79c3e", 20 + i)
    # one chalk line: out of the chalk, round the ampersand, then up in the air as a coin
    cx = 95
    a = stroke_mask(size, amp(cx, 43, 25, 21), 4)
    left = stroke_mask(size, [(50, 54), (66, 56), (82, 53), (cx - 3, 55)], [2, 3, 3, 2])
    fill(im, shift(a, 1, 2), "#14302a")
    for m, k in ((left, 40), (a, 41)):
        chalk_line(im, m, "#ff9b82", "#c8644f", k)
    st = cut_mask(size, [("+", cut(0, 0, 17, 7, 1.5))], (33, 49), -14, (8, 3))
    fill(im, grow(st, 1), "#14302a")
    fill(im, st, "#ffffff")
    fill(im, less(st, shift(st, 0, -2)), "#c9d2cc")
    for k in range(6):                                     # the toss
        t = k / 5.0
        x, y = 128 + t * 25, 56 - math.sin(t * math.pi * 0.62) * 9
        d.rectangle([round(x), round(y), round(x) + 1, round(y) + 1], fill="#ff9b82")
    co = new(*size)
    disc = lambda rr: cut_mask(size, [("+", [(166 + rr * math.cos(q * math.tau / 60), 49 + rr * math.sin(q * math.tau / 60)) for q in range(60)])])
    fill(co, grow(disc(6.5), 1), "#14302a")
    fill(co, disc(6.5), "#ffce3a")
    fill(co, less(disc(6.5), shift(disc(6.5), -1, -1)), "#eda92c")
    fill(co, less(disc(4.5), disc(3.5)), "#c47a1e")
    im.alpha_composite(co)
    im.save(OUT / "c_logo.png")


# --- buttons ----------------------------------------------------------------------------
# Three looks side by side: normal, chosen, pressed. All drawn at full size.

def slab(size, w, h, look, face, lit, low, side, lip=4, corner=3, shape=None):
    """A thick key. Pressed: the face sinks into its side."""
    im = new(*size)
    down = {"normal": 0, "hover": 0, "pressed": lip - 1}[look]
    base = shape(0) if shape else [("+", cut(0, 0, w, h, corner))]
    at = (3, 3)
    face_m = cut_mask(size, base, (at[0], at[1] + down))
    all_m = face_m
    for k in range(down, lip + 1):
        all_m = ImageChops.lighter(all_m, cut_mask(size, base, (at[0], at[1] + k)))
    fill(im, grow(all_m, 2), INK)
    if look == "hover":
        fill(im, less(grow(all_m, 2), grow(all_m, 1)), CREAM)
        fill(im, less(grow(all_m, 1), all_m), INK)
    fill(im, all_m, side)
    fill(im, face_m, lit if look == "hover" else face)
    fill(im, less(face_m, shift(face_m, 0, 1)), low[0])
    fill(im, less(face_m, shift(face_m, 0, -2)), low[1])
    return im, (at[0], at[1] + down)


def play_words(lang, size, x, y, h, colour, shade, drop):
    """PLAY, or its Korean word, in the logo's own letter shapes; returns the picture and width."""
    if lang == "en":
        w, t, gap = h * 0.72, h * 0.27, max(2, round(h * 0.13))
        ms = word(size, "PLAY", x, y, w, h, t, h * 0.18, gap, h * 0.24)
        full = 4 * w + 3 * gap
    else:
        t = h * 0.20
        q = h * 1.02
        parts = [
            [[(x + q * .36, y + h * .10), (x + q * .30, y + h * .45), (x + q * .06, y + h * .86)], [(x + q * .34, y + h * .40), (x + q * .62, y + h * .84)]],
            [[(x + q * .92, y + h * .06), (x + q * .92, y + h * .96)]],
            [[(x + q * 1.36, y + h * .10), (x + q * 1.92, y + h * .10)], [(x + q * 1.64, y + h * .12), (x + q * 1.56, y + h * .34), (x + q * 1.34, y + h * .54)], [(x + q * 1.68, y + h * .30), (x + q * 1.94, y + h * .54)]],
            [[(x + q * 2.20, y + h * .06), (x + q * 2.20, y + h * .58)], [(x + q * 2.22, y + h * .32), (x + q * 2.42, y + h * .32)]],
            [[(x + q * 1.46, y + h * .72), (x + q * 2.20, y + h * .72), (x + q * 2.20, y + h * .72), (x + q * 2.20, y + h * .98)]],
        ]
        ms = []
        for p in parts:
            m = Image.new("L", size, 0)
            for s in p:
                m = ImageChops.lighter(m, stroke_mask(size, s, t))
            ms.append(m)
        full = q * 2.46
    im = new(*size)
    for m in ms:
        fill(im, shift(m, 0, drop), shade)
    for m in ms:
        fill(im, m, colour)
    return im, full


def tri(size, x, y, h):
    return cut_mask(size, [("+", [(0, 0), (h * 0.86, h / 2), (0, h)])], (x, y))


def play(name, w, h, face, lit, low, side, ink, shade, shape=None, lh=20, lip=5, mark=True):
    size = (w + 7, h + lip + 6)
    for lang in ("en", "ko"):
        sheet = new(size[0] * 3, size[1])
        for i, look in enumerate(("normal", "hover", "pressed")):
            im, at = slab(size, w, h, look, face, lit, low, side, lip, 4, shape)
            _, full = play_words(lang, size, 0, 0, lh, ink, shade, 1)
            room = lh * 0.86 + 7 if mark else 0
            x = at[0] + (w - full - room) / 2 + room
            y = at[1] + (h - lh) / 2 - 0.5
            x, y = round(x), round(y)
            if mark:
                t = tri(size, x - room, y + 1, lh - 2)
                fill(im, shift(t, 0, 1), shade)
                fill(im, t, ink)
            im.alpha_composite(play_words(lang, size, x, y, lh, ink, shade, 1)[0])
            sheet.paste(im, (i * size[0], 0))
        sheet.save(OUT / f"{name}_{lang}.png")


def plain(name, w, h, face, lit, low, side, lip=3, shape=None, extra=None):
    size = (w + 7, h + lip + 6)
    sheet = new(size[0] * 3, size[1])
    for i, look in enumerate(("normal", "hover", "pressed")):
        im, at = slab(size, w, h, look, face, lit, low, side, lip, 3, shape)
        if extra:
            extra(im, at, look)
        sheet.paste(im, (i * size[0], 0))
    sheet.save(OUT / f"{name}.png")


def icons():
    """Sound on, sound off, language: one family, 12x12, on the same small key."""
    im = new(12 * 5, 12)
    d = ImageDraw.Draw(im)
    for o in (0, 12):
        d.rectangle([o + 1, 4, o + 2, 7], fill=CREAM)
        d.polygon([(o + 3, 4), (o + 6, 1), (o + 6, 10), (o + 3, 7)], fill=CREAM)
    d.line([8, 4, 8, 7], fill=CREAM); d.point([(9, 3), (9, 8)], fill=CREAM)
    d.line([10, 4, 10, 7], fill=CREAM)
    for k in range(4):
        d.point([(12 + 8 + k, 4 + k), (12 + 11 - k, 4 + k)], fill="#ff9b82")
    o = 24                                                 # a globe
    d.ellipse([o + 0, 0, o + 11, 11], outline=CREAM)
    d.ellipse([o + 3, 0, o + 8, 11], outline=CREAM)
    d.line([o + 1, 4, o + 10, 4], fill=CREAM); d.line([o + 1, 7, o + 10, 7], fill=CREAM)
    o = 36                                                 # a class: an ID card
    d.rectangle([o + 0, 2, o + 11, 10], outline=CREAM); d.rectangle([o + 2, 4, o + 4, 6], fill=CREAM); d.rectangle([o + 2, 7, o + 4, 8], fill=CREAM)
    d.line([o + 6, 5, o + 9, 5], fill=CREAM); d.line([o + 6, 7, o + 9, 7], fill=CREAM); d.rectangle([o + 4, 0, o + 7, 1], fill=CREAM)
    o = 48                                                 # a classroom door, ajar
    d.rectangle([o + 1, 0, o + 9, 11], outline=CREAM); d.polygon([(o + 1, 0), (o + 6, 2), (o + 6, 11), (o + 1, 11)], fill=CREAM); d.point([o + 5, 7], fill=INK)
    im.save(OUT / "icons.png")


def arrow(w, h, tip):
    return lambda _: [("+", [(0, h / 2), (tip, 0), (w, 0), (w - 3, h * 0.25), (w, h * 0.5), (w - 2, h * 0.75), (w, h), (tip, h)])]


def wood(im, at, look):
    px = im.load()
    r = random.Random(im.width)
    d = ImageDraw.Draw(im)
    for _ in range(im.width // 7):
        x, y = r.randrange(16, im.width - 24), at[1] + r.randrange(3, im.height - 14)
        if px[x, y][3] and px[x, y] == px[x + 12, y]:
            d.line([x, y, x + r.randrange(5, 12), y], fill="#e2b06f" if look != "hover" else "#f3cd8e")
    for x in (im.width - 10,):
        d.rectangle([x, at[1] + 5, x + 1, at[1] + 6], fill="#6b4126")


def post():
    im = new(18, 170)
    d = ImageDraw.Draw(im)
    d.rectangle([2, 0, 15, 169], fill=INK)
    d.rectangle([4, 0, 13, 169], fill="#8a5a36")
    d.rectangle([4, 0, 6, 169], fill="#b07a48")
    d.rectangle([11, 0, 13, 169], fill="#6b4126")
    for y in range(9, 170, 23):
        d.line([7, y, 9, y + 3], fill="#6b4126")
    im.save(OUT / "c_post.png")
    im = new(54, 16)                                       # grass at its foot
    d = ImageDraw.Draw(im)
    for x in range(2, 50, 4):
        hgt = 5 + (x * 7 % 6)
        d.polygon([(x, 15), (x + 2, 15 - hgt), (x + 5, 15)], fill="#3a7c47")
        d.line([x + 2, 15 - hgt + 2, x + 2, 15], fill="#5aa154")
    im.save(OUT / "c_grass.png")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    logo_a(); logo_b(); leaves(); logo_c(); icons(); post()
    red = ("#c23a31", "#d0443a", ("#f08a72", "#a92f2c"), "#7d2229")
    play("a_play", 146, 40, *red, "#ffffff", "#7d2229", lh=25)
    play("b_play", 160, 40, *red, "#ffffff", "#7d2229", lh=25)
    play("c_play", 172, 37, *red, "#ffffff", "#7d2229", shape=arrow(172, 38, 19), lh=23, mark=False)
    slate = ("#26443c", "#2f5a4d", ("#4b7a68", "#1c352f"), "#14261f")
    plain("a_side", 118, 39, *slate)
    leaf = ("#26594a", "#30705a", ("#3f8067", "#1f4a3d"), "#122b25")
    plain("b_class", 210, 25, *leaf, lip=2)
    plain("b_real", 210, 37, *leaf, lip=2)
    plain("key", 24, 24, *slate)
    oak = ("#d79a5b", "#ecb673", ("#f3c98a", "#b87a42"), "#8a5a36")
    plain("c_sign", 168, 30, *oak, shape=arrow(168, 30, 15), extra=wood)
    plain("c_real", 186, 41, *oak, shape=arrow(186, 44, 20), extra=wood)
    print(sorted(p.name for p in OUT.glob("*.png")))
