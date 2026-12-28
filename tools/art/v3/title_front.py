"""The school on the first page: the same building, reframed so what happens in class can be read
through the windows. Colours, clock, sign, doors and steps come from the earlier picture
(title_src/yard.png). Writes assets/v3/title/: school.png (holes where the glass is), rooms.png
(five classrooms), sky.png, clouds.png, flag.png, doors.png, bits.png, rain.png.

    py -3 tools/art/v3/title_front.py

Canvas is 640x300 texels, shown x2. Scene x = canvas x - 80, the origin SchoolFront.gd uses.
"""
import math
import random
from pathlib import Path
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
OUT = HERE.parents[2] / "assets" / "v3" / "title"
OLD = Image.open(HERE / "title_src" / "yard.png").convert("RGBA")
W, H, DX = 640, 300, 80
SIDE = 240                       # more lawn and sky on each side, for layouts that move the school across
INK, WHITE, GREY = "#2b2332", "#f4f1ea", "#cbc6c6"
BRICK, MORTAR, DARK, PALE = "#c37b60", "#b26a57", "#a45c4e", "#dba577"
GLASS = [(236, 78), (321, 74), (398, 78), (236, 138), (398, 138)]     # scene x, y of each hole
GW, GH, MID = 68, 42, 60                                              # the one over the door is narrower
rnd = random.Random(7)


def wide(i):
    return MID if i == 1 else GW


def bricks(d, x0, y0, x1, y1):
    d.rectangle([x0, y0, x1, y1], fill=MORTAR)
    for r, y in enumerate(range(y0, y1 + 1, 4)):
        for x in range(x0 - (5 if r % 2 else 0), x1 + 1, 10):
            k = rnd.random()
            c = DARK if k < 0.05 else PALE if k > 0.965 else BRICK
            a, b = max(x, x0), min(x + 8, x1)
            if a <= b:
                d.rectangle([a, y, b, min(y + 2, y1)], fill=c)


def sky():
    im = Image.new("RGBA", (W, 200))
    for x in range(0, W, 8):
        im.paste(OLD.crop((4, 0, 12, 118)), (x, 0))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 118, W, 200], fill="#f2ebd0")
    for x in range(W):
        far = 146 - int(9 * math.sin(x / 61.0) + 5 * math.sin(x / 23.0))
        near = 160 - int(7 * math.sin(x / 47.0 + 2) + 3 * math.sin(x / 17.0))
        d.line([x, far, x, 200], fill="#a5cdb0")
        d.line([x, near, x, 200], fill="#7fb57c")
    wide = Image.new("RGBA", (W + 2 * SIDE, 200))
    for x in range(-SIDE, W + SIDE):
        far = 146 - int(9 * math.sin(x / 61.0) + 5 * math.sin(x / 23.0))
        near = 160 - int(7 * math.sin(x / 47.0 + 2) + 3 * math.sin(x / 17.0))
        wide.paste(im.crop((x % 8, 0, x % 8 + 1, 118)), (x + SIDE, 0))
        for y, c in ((118, "#f2ebd0"), (far, "#a5cdb0"), (near, "#7fb57c")):
            ImageDraw.Draw(wide).line([x + SIDE, y, x + SIDE, 200], fill=c)
    wide.paste(im, (SIDE, 0))
    wide.save(OUT / "sky.png")
    boxes = [(108, 24, 163, 47), (283, 6, 337, 29), (488, 20, 543, 43), (191, 73, 230, 92)]
    strip = Image.new("RGBA", (4 * 56, 24))
    for i, b in enumerate(boxes):
        c = OLD.crop(b)
        px = c.load()
        for y in range(c.height):              # keep the whites, drop the sky round them
            for x in range(c.width):
                r, g, bl, _ = px[x, y]
                if min(r, g, bl) < 222 or r < 226:
                    px[x, y] = (0, 0, 0, 0)
        strip.paste(c, (i * 56, 0))
    strip.save(OUT / "clouds.png")


def school():
    im = Image.new("RGBA", (W, H))
    d = ImageDraw.Draw(im)
    # lawn and path
    d.rectangle([0, 184, W, H], fill="#74b35f")
    for _ in range(900):
        x, y = rnd.randrange(W), rnd.randrange(202, H)
        d.line([x, y, x + rnd.choice([1, 2]), y], fill=rnd.choice(["#569a53", "#98c973", "#569a53"]))
    for _ in range(70):
        d.point([rnd.randrange(W), rnd.randrange(206, H)], fill=rnd.choice(["#ffffff", "#fbdc82"]))
    c = 351 + DX
    for y in range(198, H):
        half = 30 + int((y - 198) * 0.86)
        d.line([c - half, y, c + half, y], fill="#ecd8ae")
        d.line([c - half, y, c - half + 1, y], fill="#f8e6c0")
        d.line([c + half - 4, y, c + half, y], fill="#d6bd8e")
        d.point([c - half - 1, y], fill="#a5907d")
        d.point([c + half + 1, y], fill="#a5907d")
    for _ in range(60):
        y = rnd.randrange(204, H - 2)
        half = 22 + int((y - 198) * 0.8)
        x = c + rnd.randrange(-half, half)
        d.line([x, y, x + 5, y], fill="#d6bd8e")
    # wings
    x0, x1 = 229 + DX, 473 + DX
    d.rectangle([x0 - 1, 70, x1 + 1, 192], fill=INK)
    bricks(d, x0, 70, x1, 186)
    d.rectangle([x0, 187, x1, 192], fill=GREY)
    d.rectangle([x0 - 5, 61, x1 + 5, 71], fill=INK)
    d.rectangle([x0 - 4, 62, x1 + 4, 66], fill=WHITE)
    d.rectangle([x0 - 4, 67, x1 + 4, 70], fill=GREY)
    # tower
    tx0, tx1 = 312 + DX, 390 + DX
    d.rectangle([tx0 - 1, 32, tx1 + 1, 192], fill=INK)
    bricks(d, tx0, 32, tx1, 192)
    d.polygon([(tx0 - 5, 30), (340 + DX, 5), (362 + DX, 5), (tx1 + 5, 30)], fill=DARK, outline=INK)
    for y in range(10, 30, 5):
        e = (30 - y) * 33 / 25.0
        d.line([tx0 - 5 + e, y, tx1 + 5 - e, y], fill="#7a4247")
    d.rectangle([tx0 - 7, 29, tx1 + 7, 33], fill=INK)
    d.rectangle([tx0 - 6, 30, tx1 + 6, 32], fill=WHITE)
    face = OLD.crop((412, 71, 440, 99))                  # the clock face; its hands are drawn live
    fd = ImageDraw.Draw(face)
    fd.rectangle([8, 7, 20, 18], fill="#ffffff")
    m = Image.new("L", face.size)
    ImageDraw.Draw(m).ellipse([1, 1, 26, 26], fill=255)
    im.paste(face, (337 + DX, 36), m)
    # sign over the door, door frame, steps
    sign = OLD.crop((390, 104, 462, 119))
    im.paste(sign, (315 + DX, 121))
    d.rectangle([325 + DX, 137, 377 + DX, 192], fill=INK)
    d.rectangle([326 + DX, 138, 376 + DX, 141], fill="#cf785b")
    d.rectangle([327 + DX, 142, 330 + DX, 192], fill=WHITE)
    d.rectangle([372 + DX, 142, 375 + DX, 192], fill=GREY)
    for k, (a, y) in enumerate([(30, 189), (34, 193), (38, 197)]):
        d.rectangle([c - a - 1, y - 1, c + a + 1, y + 4], fill=INK)
        d.rectangle([c - a, y, c + a, y + 2], fill=WHITE)
        d.rectangle([c - a, y + 3, c + a, y + 3], fill=GREY)
    # hedges
    for a, b in [(230, 316), (386, 474)]:
        d.rectangle([a + DX, 190, b + DX, 199], fill="#3a7c47")
        for x in range(a, b - 8, 9):
            d.ellipse([x + DX, 184, x + 12 + DX, 197], fill="#5aa154", outline="#3a7c47")
            d.line([x + 4 + DX, 186, x + 8 + DX, 186], fill="#8fc76c")
    # windows: white frame, sill, and a hole
    for i, (x, y) in enumerate(GLASS):
        w = wide(i)
        x += DX
        d.rectangle([x - 4, y - 4, x + w + 3, y + GH + 5], fill=INK)
        d.rectangle([x - 3, y - 3, x + w + 2, y + GH + 2], fill=WHITE)
        d.rectangle([x - 5, y + GH + 2, x + w + 4, y + GH + 5], fill=GREY)
        d.line([x - 5, y + GH + 2, x + w + 4, y + GH + 2], fill=WHITE)
        im.paste((0, 0, 0, 0), (x, y, x + w, y + GH))
    # doorway: the door leaves are drawn live
    im.paste((0, 0, 0, 0), (331 + DX, 142, 372 + DX, 189))
    # flagpole (its own picture: layouts may move it) and trees
    pole = Image.new("RGBA", (5, 190))
    pd = ImageDraw.Draw(pole)
    pd.rectangle([1, 3, 3, 189], fill=INK)
    pd.line([2, 3, 2, 188], fill=WHITE)
    pd.rectangle([0, 0, 4, 3], fill="#f3bb4a", outline=INK)
    wide_pole = Image.new("RGBA", (21, 190))         # clear margins
    wide_pole.paste(pole, (8, 0))
    wide_pole.save(OUT / "pole.png")
    tree = OLD.crop((58, 113, 143, 207))
    # cut the tree from its background by its outline
    seen, todo, tp = set(), [(x, 0) for x in range(tree.width)] + [(x, y) for y in range(tree.height) for x in (0, tree.width - 1)], tree.load()
    while todo:
        q = todo.pop()
        if q in seen or not (0 <= q[0] < tree.width and 0 <= q[1] < tree.height) or sum(tp[q][:3]) < 170:
            continue
        seen.add(q)
        todo += [(q[0] + 1, q[1]), (q[0] - 1, q[1]), (q[0], q[1] + 1), (q[0], q[1] - 1)]
    g = Image.new("L", tree.size, 255)
    for q in seen:
        g.putpixel(q, 0)
    ImageDraw.Draw(g).rectangle([38, 58, 44, tree.height - 1], fill=255)      # the trunk is open at the foot of the crop
    more = Image.new("RGBA", (W + 2 * SIDE, H))
    md, r2 = ImageDraw.Draw(more), random.Random(8)
    md.rectangle([0, 184, more.width, H], fill="#74b35f")
    for _ in range(700):
        x, y = r2.randrange(more.width), r2.randrange(202, H)
        md.line([x, y, x + r2.choice([1, 2]), y], fill=r2.choice(["#569a53", "#98c973", "#569a53"]))
    for _ in range(55):
        md.point([r2.randrange(more.width), r2.randrange(206, H)], fill=r2.choice(["#ffffff", "#fbdc82"]))
    more.paste(im, (SIDE, 0))
    for x in (480, 604, 690, -125, -225):      # none in the menu's way
        more.paste(tree, (x + DX + SIDE, 108), g)
    more.save(OUT / "school.png")


def rooms():
    im = Image.new("RGBA", (GW * 5, GH))
    d = ImageDraw.Draw(im)
    walls = ["#f6e3b4", "#dbe8dc", "#f3dcc4", "#e4e0ee", "#fbe9ba"]
    for i in range(5):
        o = i * GW
        d.rectangle([o, 0, o + GW, GH], fill=walls[i])
        if i == 0:      # chalkboard with a fraction bar
            d.rectangle([o + 17, 2, o + 50, 17], fill="#26443c", outline="#8a5a36")
            for k in range(4):
                d.rectangle([o + 21 + k * 6, 7, o + 26 + k * 6, 12], fill="#fbdc82" if k == 0 else None, outline="#f2eedd")
        elif i == 1:    # shelf of books
            for k in range(18):
                d.rectangle([o + 4 + k * 3, 4 + k % 3, o + 5 + k * 3, 13], fill=["#c2453c", "#3c6fb4", "#e0a93a", "#3f8a54"][k * 7 % 4])
            d.rectangle([o, 14, o + GW, 15], fill="#8a5a36")
        elif i == 2:    # map
            d.rectangle([o + 16, 2, o + 52, 18], fill="#9acae1", outline="#8a5a36")
            d.ellipse([o + 20, 5, o + 30, 14], fill="#5aa154")
            d.ellipse([o + 35, 4, o + 48, 12], fill="#5aa154")
        elif i == 3:    # pupils' drawings on a line
            d.line([o, 4, o + GW, 4], fill="#8a5a36")
            for k in range(6):
                d.rectangle([o + 3 + k * 11, 5, o + 10 + k * 11, 13], fill="#ffffff")
                d.rectangle([o + 5 + k * 11, 7, o + 8 + k * 11, 10], fill=["#ec8a6e", "#6fa8e8", "#5fbf6a"][k % 3])
        else:           # number line and a plant
            d.line([o + 6, 9, o + 48, 9], fill="#4a5a72")
            for k in range(8):
                d.line([o + 6 + k * 6, 6, o + 6 + k * 6, 12], fill="#4a5a72")
            d.rectangle([o + 56, 14, o + 63, 22], fill="#cf785b")
            d.ellipse([o + 53, 3, o + 66, 15], fill="#5aa154", outline="#3a7c47")
        d.rectangle([o, 0, o + GW, 0], fill="#00000022")
    im.save(OUT / "rooms.png")


def flag():
    n, fw, fh = 6, 32, 24
    im = Image.new("RGBA", (fw * n, fh))
    d = ImageDraw.Draw(im)
    for f in range(n):
        for x in range(28):
            free = x / 27.0                             # still at the pole, loose at the far end
            y = 3 + round(2.6 * free * math.sin(x / 4.6 - f * math.tau / n))
            X = f * fw + 30 - x
            d.line([X, y, X, y + 16], fill="#46a5a4")
            d.line([X, y + 6, X, y + 9], fill="#fbdc82")
            d.point([(X, y), (X, y + 16)], fill=INK)
            if x == 27:
                d.line([X, y, X, y + 16], fill=INK)
    im.save(OUT / "flag.png")


def doors():
    """Two frames, 41x47: shut and open."""
    im = Image.new("RGBA", (82, 47))
    d = ImageDraw.Draw(im)
    for f in (0, 1):
        o = f * 41
        d.rectangle([o, 0, o + 40, 46], fill="#fbdc82")
        d.rectangle([o, 0, o + 40, 3], fill="#d1b46b")
        d.rectangle([o + 8, 30, o + 32, 46], fill="#e9c98e")            # hall floor
        d.rectangle([o + 14, 14, o + 26, 29], fill="#fff1bd")
        for s in (0, 1):
            if f == 0:
                a = o + 1 + s * 20
                d.rectangle([a, 3, a + 18, 46], fill="#46a5a4", outline="#221a2c")
                d.rectangle([a + 3, 8, a + 15, 25], fill="#fff1bd", outline="#221a2c")
                d.line([a + 6, 21, a + 12, 13], fill="#ffffff")
                h = a + (15 if s == 0 else 2)
                d.rectangle([h, 28, h + 1, 34], fill="#f3bb4a")
            else:
                a = o + (0 if s == 0 else 34)
                d.rectangle([a, 3, a + 6, 46], fill="#2f7f80", outline="#221a2c")
                d.rectangle([a + 2, 9, a + 4, 24], fill="#d8c98a")
    im.save(OUT / "doors.png")


def bits():
    """Small things in the windows, 16x16 cells: note, (free), pencil, bird, bird, page, pencil on its end; then a 20x16 open book."""
    im = Image.new("RGBA", (16 * 7 + 20, 16))
    d = ImageDraw.Draw(im)
    d.rectangle([2, 4, 13, 12], fill="#ffffff", outline=INK)              # folded note
    d.line([3, 5, 7, 9], fill="#8fa3c0"); d.line([12, 5, 8, 9], fill="#8fa3c0")
    o = 112
    d.polygon([(o, 6), (o + 9, 4), (o + 9, 13), (o, 14)], fill="#ffffff", outline=INK)
    d.polygon([(o + 19, 6), (o + 10, 4), (o + 10, 13), (o + 19, 14)], fill="#f6ecd2", outline=INK)
    for y in (8, 10):
        d.line([o + 2, y, o + 7, y], fill="#6fa8e8"); d.line([o + 12, y, o + 17, y], fill="#ec8a6e")
    o = 32
    d.rectangle([o + 1, 6, o + 14, 10], fill=INK)
    d.rectangle([o + 2, 7, o + 4, 9], fill="#e58aa8")
    d.rectangle([o + 5, 7, o + 10, 9], fill="#ffce3a")
    d.rectangle([o + 11, 7, o + 12, 9], fill="#f6ecd2")
    for f in (0, 1):
        o = 48 + f * 16
        y = 3 + f
        d.ellipse([o + 3, y + 3, o + 12, y + 10], fill="#3c6fb4", outline=INK)
        d.ellipse([o + 1, y, o + 7, y + 6], fill="#3c6fb4", outline=INK)
        d.polygon([(o + 11, y + 5), (o + 15, y + 3), (o + 12, y + 8)], fill=INK)
        d.point([o + 3, y + 2], fill="#ffffff"); d.point([o + 4, y + 2], fill=INK)
        d.line([o, y + 4, o + 1, y + 4], fill="#f3bb4a")
        d.rectangle([o + 5, y + 7, o + 9, y + 9], fill="#f2c08a")
        d.line([o + 6, y + 10, o + 6, 14], fill=INK); d.line([o + 9, y + 10, o + 9, 14], fill=INK)
    o = 80
    d.polygon([(o + 3, 6), (o + 13, 6), (o + 15, 13), (o + 1, 13)], fill="#ffffff", outline=INK)
    d.line([o + 5, 8, o + 11, 8], fill="#9aa0aa"); d.line([o + 4, 10, o + 11, 10], fill="#9aa0aa")
    im.paste(im.crop((32, 0, 48, 16)).rotate(90), (96, 0))
    im.save(OUT / "bits.png")


def rain():
    """A 64x64 tile that joins up on every side."""
    im = Image.new("RGBA", (64, 64))
    px = im.load()
    for _ in range(20):
        x, y = rnd.randrange(64), rnd.randrange(64)
        for k in range(rnd.randrange(5, 9)):
            px[(x - k // 4) % 64, (y + k) % 64] = (222, 236, 246, 120)
    im.save(OUT / "rain.png")


if __name__ == "__main__":
    sky(); school(); rooms(); flag(); doors(); bits(); rain()
    print({p.name: p.stat().st_size for p in sorted(OUT.glob("*.png"))})
