"""The first page's logo, die, buttons, icons and sign-in card. All letter shapes are drawn here as
polygons and strokes (no font), cut to hard pixels at the size of the scene's texels.
Writes assets/v3/title/. Shown x2, like the school (title_front.py).

    py -3 tools/art/v3/title_menu.py
"""
import math
import random
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parents[3] / "assets" / "v3" / "title"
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
    """The ampersand in one stroke, as on the brand mark."""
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


# --- the logo ------------------------------------------------------------------------

def die():
    """One turn of the die, twelve steps, 60x60 each. It turns about its own front, so the ampersand
    comes up straight in the first frame."""
    n, F, s = 12, 60, 30
    sheet = new(F * n, F)
    k = (s * 0.30, -s * 0.34)                              # towards the back
    for i in range(n):
        a = -math.tau * i / n - 0.17
        ux, uy = (s * math.cos(a), s * math.sin(a)), (-s * math.sin(a), s * math.cos(a))
        cx, cy = F / 2 - k[0] / 2, F / 2 - k[1] / 2
        P = lambda u, v, c=0: (cx + ux[0] * (u - .5) + uy[0] * (v - .5) + k[0] * c, cy + ux[1] * (u - .5) + uy[1] * (v - .5) + k[1] * c)
        size = (F, F)
        im = new(*size)
        front = cut_mask(size, [("+", [P(0, 0), P(1, 0), P(1, 1), P(0, 1)])])
        sides = []
        for m, (p, q, out) in enumerate((((0, 0), (1, 0), (-uy[0], -uy[1])), ((1, 0), (1, 1), ux), ((1, 1), (0, 1), uy), ((0, 1), (0, 0), (-ux[0], -ux[1])))):
            if out[0] * k[0] + out[1] * k[1] > 0:
                light = "#ff9b82" if out[1] < -abs(out[0]) else "#a8332f" if out[0] > 0 else "#d0554a"
                sides.append((cut_mask(size, [("+", [P(*p), P(*q), P(*q, 1), P(*p, 1)])]), light, p, q, m))
        whole = front
        for m in sides:
            whole = ImageChops.lighter(whole, m[0])
        fill(im, grow(whole, 2), INK)
        fill(im, whole, "#a8332f")
        for m, light, p, q, face in sides:
            fill(im, less(m, front), light)
            pips = Image.new("L", size, 0)
            d = ImageDraw.Draw(pips)
            for t in ((0.25, 0.5, 0.75), (0.28, 0.72), (0.5,), (0.2, 0.4, 0.6, 0.8))[face]:
                x, y = P(p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t, 0.5)
                d.rectangle([x - 1, y, x + 1, y], fill=255)
                d.rectangle([x, y - 1, x, y + 1], fill=255)
            fill(im, ImageChops.multiply(pips, less(m, front)), CREAM)
        fill(im, front, "#ec6a55")
        fill(im, stroke_mask(size, [P(u, v) for u, v in amp(0.17, 0.12, 0.70, 0.76)], s * 0.145), "#ffffff")
        sheet.paste(im, (i * F, 0))
    sheet.save(OUT / "die.png")


def logo():
    size = (216, 106)
    im = new(*size)
    chalk = word(size, "CHALK", 7, 9, 29, 38, 10, 6, 3, 10, [(1, -4), (-1, 2), (0, -2), (1, 0), (0, 3)])
    chance = word(size, "CHANCE", 7, 58, 30.5, 38, 10.5, 6, 3, 10, [(0, 2), (1, -2), (-1, 3), (1, -3), (0, 2), (0, -2)])
    solid(im, chance, [("#fff3b0", "#ffce3a", "#f5a436")] * 6, "#b0432f", 5, 3)
    solid(im, chalk, [("#ffffff", "#fffaf0", "#dfe6e6")] * 5, "#3f7f86", 5, 3, grain=0.02)
    specks(im)
    im.save(OUT / "logo.png")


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


def play(name, w, h, up, face, lit, low, side, ink, shade, shape=None, lh=20, lip=5, mark=True):
    size = (w + 7, h + lip + 6)
    for lang in ("en", "ko"):
        sheet = new(size[0] * 3, size[1])
        for i, look in enumerate(("normal", "hover", "pressed")):
            im, at = slab(size, w, h, look, face, lit, low, side, lip, 4, shape)
            _, full = play_words(lang, size, 0, 0, lh, ink, shade, 1)
            room = lh * 0.86 + 7 if mark else 0
            x = at[0] + (w - full - room) / 2 + room
            y = at[1] + (h - lh) / 2 - 0.5 - up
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


def quiet(name, w, h):
    """A thin plate on the leaves: no outline until it is chosen."""
    size = (w + 4, h + 4)
    sheet = new(size[0] * 3, size[1])
    for i, look in enumerate(("normal", "hover", "pressed")):
        im = new(*size)
        m = cut_mask(size, [("+", cut(0, 0, w, h, 3))], (2, 2))
        if look == "hover":
            fill(im, grow(m, 1), CREAM)
        elif look == "normal":
            fill(im, less(shift(m, 0, 1), m), "#12302a")
        fill(im, m, {"normal": "#24544a", "hover": "#2f6b5b", "pressed": "#1a4138"}[look])
        if look == "normal":
            fill(im, less(m, shift(m, 0, 1)), "#336a5c")
        sheet.paste(im, (i * size[0], 0))
    sheet.save(OUT / f"{name}.png")


def icons():
    """Sound on, sound off, language, class card, classroom door, close: one family, 12x12."""
    im = new(12 * 6, 12)
    d = ImageDraw.Draw(im)
    for o in (0, 12):
        d.rectangle([o + 1, 4, o + 2, 7], fill=CREAM)
        d.polygon([(o + 3, 4), (o + 6, 1), (o + 6, 10), (o + 3, 7)], fill=CREAM)
    d.line([8, 4, 8, 7], fill=CREAM); d.point([(9, 3), (9, 8)], fill=CREAM)
    d.line([10, 4, 10, 7], fill=CREAM)
    for k in range(4):
        d.point([(12 + 8 + k, 4 + k), (12 + 11 - k, 4 + k)], fill="#ff9b82")
    o = 24
    d.ellipse([o + 0, 0, o + 11, 11], outline=CREAM)
    d.ellipse([o + 3, 0, o + 8, 11], outline=CREAM)
    d.line([o + 1, 4, o + 10, 4], fill=CREAM); d.line([o + 1, 7, o + 10, 7], fill=CREAM)
    o = 36
    d.rectangle([o + 0, 2, o + 11, 10], outline=CREAM); d.rectangle([o + 2, 4, o + 4, 6], fill=CREAM); d.rectangle([o + 2, 7, o + 4, 8], fill=CREAM)
    d.line([o + 6, 5, o + 9, 5], fill=CREAM); d.line([o + 6, 7, o + 9, 7], fill=CREAM); d.rectangle([o + 4, 0, o + 7, 1], fill=CREAM)
    o = 48
    d.rectangle([o + 1, 0, o + 9, 11], outline=CREAM); d.polygon([(o + 1, 0), (o + 6, 2), (o + 6, 11), (o + 1, 11)], fill=CREAM); d.point([o + 5, 7], fill=INK)
    o = 60
    for k in range(8):
        d.line([o + 2 + k, 2 + k, o + 3 + k, 2 + k], fill=CREAM); d.line([o + 9 - k, 2 + k, o + 10 - k, 2 + k], fill=CREAM)
    im.save(OUT / "icons.png")


def card():
    """The class card, stretched between its corners (12 texels each side, 28 at the top), and the
    line to write on: at rest and chosen."""
    W, H = 48, 64
    im = new(W, H)
    size = im.size
    m = cut_mask(size, [("+", cut(0, 0, W - 4, H - 8, 3))], (2, 2))
    all_m = ImageChops.lighter(m, ImageChops.lighter(shift(m, 0, 2), shift(m, 0, 4)))
    fill(im, grow(all_m, 2), INK)
    fill(im, all_m, "#c9b48a")
    fill(im, m, CREAM)
    head = Image.new("L", size, 0)
    ImageDraw.Draw(head).rectangle([0, 0, W, 25], fill=255)
    fill(im, ImageChops.multiply(m, head), "#26443c")
    fill(im, less(ImageChops.multiply(m, head), shift(m, 0, 1)), "#4b7a68")
    ImageDraw.Draw(im).rectangle([2, 26, W - 3, 27], fill="#ffce3a")
    im.save(OUT / "card.png")
    im = new(48, 24)
    d = ImageDraw.Draw(im)
    for o, edge, base in ((0, "#8a7355", "#ffffff"), (24, "#c23a31", "#fffdf4")):
        d.polygon(cut(o, 0, o + 23, 23, 2), fill=edge)
        d.rectangle([o + 1, 2, o + 22, 21], fill=base)
        d.rectangle([o + 2, 1, o + 21, 22], fill=base)
        d.line([o + 2, 2, o + 21, 2], fill="#e2d8c0")
        if o:
            d.rectangle([o + 2, 20, o + 21, 21], fill="#c23a31")
    im.save(OUT / "field.png")


if __name__ == "__main__":
    logo(); die(); icons(); card()
    bush("leaves.png", 300, 120, lambda x: 12 + 4 * math.sin(x / 29.0) + 2.5 * math.sin(x / 11.0 + 1) + (max(0, x - 186) / 66.0) ** 2 * 112, 11, 3)
    red = ("#c23a31", "#d0443a", ("#f08a72", "#a92f2c"), "#7d2229")
    play("play", 206, 44, 0, *red, "#ffffff", "#7d2229", lh=28)
    play("play_note", 206, 44, 6, *red, "#ffffff", "#7d2229", lh=24)      # a line about last time goes under the word
    slate = ("#26443c", "#2f5a4d", ("#4b7a68", "#1c352f"), "#14261f")
    plain("key", 24, 24, *slate)
    plain("go", 226, 29, *red)
    plain("go_slate", 226, 29, *slate)
    quiet("side", 180, 28)
    quiet("side_about", 180, 41)
    quiet("side_large", 206, 28)
    quiet("side_about_large", 206, 44)
    print({p.name: p.stat().st_size for p in sorted(OUT.glob("*.png"))})
