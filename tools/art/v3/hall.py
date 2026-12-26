"""The school hallway (hub): repeatable pieces drawn at 1 texel, shown x2. Wall meets floor at y=132."""
from paint import C, RAMP as R, INK, rng, pick, hx
from stage import pot, books, tree

F = 132
def ramp(style): return 'sage' if style == 'us' else 'oak'


def wall(c, x0, x1, style):
    top = hx('#efe2c6') if style == 'us' else hx('#f0e8d8')
    c.r(x0, 0, x1 - x0, F, top)
    for x in range(x0, x1):
        for y in range(20, 84, 1):
            if rng(x, y, 2) % 97 == 0: c.r(x, y, 1, 1, top * .965)
    # ceiling, beam, shade
    c.r(x0, 0, x1 - x0, 12, hx('#c9bda6')); c.r(x0, 11, x1 - x0, 1, INK); c.r(x0, 12, x1 - x0, 3, hx('#fbf3df'))
    c.grad(x0, 15, x1 - x0, 14, .30, 0)
    q = R[ramp(style)]
    c.r(x0, 88, x1 - x0, 40, q[3])
    c.r(x0, 85, x1 - x0, 4, INK); c.r(x0, 86, x1 - x0, 2, R['paper'][4]); c.r(x0, 89, x1 - x0, 1, q[2])
    for x in range(x0 - x0 % 13, x1, 13):
        if x0 <= x < x1: c.r(x, 90, 1, 36, q[2])
        if x0 <= x + 1 < x1: c.r(x + 1, 90, 1, 36, q[4])
    c.r(x0, 125, x1 - x0, 7, INK); c.r(x0, 126, x1 - x0, 5, R['stone'][3]); c.r(x0, 126, x1 - x0, 1, R['stone'][5])


def floor(c, x0, x1, style):
    a, b = (hx('#e0d4be'), hx('#d3c5ab')) if style == 'us' else (hx('#d9ae78'), hx('#cfa26b'))
    y, i = F, 0
    for h in (12, 14, 17, 20, 24, 28, 32):                    # rows deepen toward the viewer
        for x in range(x0 - x0 % 26, x1, 26):
            k = (x // 26 + i) % 2
            col = a if k else b
            xa, xe = max(x, x0), min(x + 26, x1)
            c.r(xa, y, xe - xa, h, col); c.r(xa, y, xe - xa, 1, col * 1.05); c.r(xa, y + h - 1, xe - xa, 1, col * .93)
            for j in range(4):
                g = rng(x, i, j, 5)
                px = x + 2 + g % 22
                if xa <= px < xe - 1:
                    c.r(px, y + 2 + (g >> 7) % max(1, h - 4), 2 if g & 1 else 1, 1, pick([R['teal'][3], R['coral'][4], R['stone'][1], R['paper'][5]], g >> 3) if style == 'us' else col * .92)
        y += h; i += 1
    c.r(x0, F + 26, x1 - x0, 4, R['teal'][2]); c.r(x0, F + 26, x1 - x0, 1, R['teal'][4]); c.r(x0, F + 33, x1 - x0, 1, R['gold'][3])
    c.grad(x0, F, x1 - x0, 10, .42, 0)


def lamp(c, x):
    c.r(x, 8, 34, 7, INK); c.r(x + 1, 9, 32, 5, R['gold'][5]); c.r(x + 1, 9, 32, 1, R['paper'][5])


def lockers(c, x, n, seed):
    for i in range(n):
        q = R[pick(['teal', 'teal', 'navy', 'coral'], seed, i // 2)]
        X = x + i * 13
        c.r(X, 60, 14, 70, INK); c.r(X + 1, 61, 12, 68, q[3]); c.r(X + 1, 61, 12, 1, q[5]); c.r(X + 1, 61, 1, 68, q[4]); c.r(X + 12, 62, 1, 67, q[2])
        for k in range(3): c.r(X + 4, 66 + k * 3, 6, 1, q[1])
        c.r(X + 9, 90, 2, 5, R['metal'][5]); c.r(X + 9, 94, 2, 1, R['metal'][1])
        if rng(seed, i) % 3 == 0: c.r(X + 3, 78, 5, 5, pick([R['gold'][3], R['paper'][5], R['plum'][4]], seed, i, 1))
    c.r(x - 1, 57, n * 13 + 3, 4, INK); c.r(x, 58, n * 13 + 1, 2, R['stone'][4])
    c.sh(x, 130, n * 13 + 4, 5, .6)


def frame_pic(c, x, y, w, h, k):
    c.sh(x + 2, y + 3, w, h, .75)
    c.r(x, y, w, h, INK); c.r(x + 1, y + 1, w - 2, h - 2, R['paper'][4])
    q = R[['teal', 'coral', 'gold', 'plum', 'leaf'][k % 5]]
    if k % 4 == 0:
        c.disc(x + w // 2, y + h // 2, w * .3, w * .3, q[2]); c.disc(x + w // 2, y + h // 2, w * .18, w * .18, q[4])
    elif k % 4 == 1:
        for i in range(4): c.r(x + 4 + i * ((w - 8) // 4), y + h - 4 - (5 + i * 4) % (h - 8), (w - 8) // 4 - 1, (5 + i * 4) % (h - 8), q[1 + i])
    elif k % 4 == 2:
        c.r(x + 2, y + h // 2, w - 4, h // 2 - 2, R['leaf'][3]); c.r(x + 2, y + 2, w - 4, h // 2 - 2, R['sky'][3]); c.disc(x + w - 8, y + 7, 3, 3, R['gold'][3]); c.disc(x + 8, y + h // 2, 4, 5, R['leaf'][2])
    else:
        for i in range(3): c.r(x + 4, y + 5 + i * 5, w - 8 - i * 4, 2, q[2 + i % 2])


def bay(style, k):
    """104 texel stretch: a doorway goes in the middle; lockers or pictures fill the sides."""
    c = C(104, 288); wall(c, 0, 104, style); floor(c, 0, 104, style); lamp(c, 35)
    if k == 0: lockers(c, 1, 1, 3); lockers(c, 88, 1, 5)
    if k == 1: frame_pic(c, 2, 36, 17, 22, 0); frame_pic(c, 85, 40, 17, 20, 2)
    if k == 2: frame_pic(c, 1, 38, 18, 18, 1); frame_pic(c, 86, 34, 16, 24, 3)
    if k == 4: lockers(c, 0, 8, 11)
    c.save('hall/bay_%s_%d.png' % (style, k))


def door(style, state):
    c = C(56, 92, clear=True)                                  # stands with its foot at y=92 = floor line
    q = R['oak' if style == 'kr' else 'wood']
    c.r(0, 0, 56, 92, INK); c.r(1, 1, 54, 91, R['paper'][3]); c.r(1, 1, 54, 2, R['paper'][5]); c.r(5, 6, 46, 86, INK)
    glow = R['gold'][5]
    if state == 'open':
        c.r(6, 7, 44, 85, hx('#f7e3b0')); c.r(6, 7, 44, 52, hx('#fbeec8'))
        c.r(12, 20, 32, 20, INK); c.r(13, 21, 30, 18, R['leaf'][1] if style == 'kr' else R['navy'][2]); c.r(16, 25, 14, 2, R['paper'][5]); c.r(16, 30, 20, 2, R['teal'][4])
        c.r(6, 60, 44, 32, hx('#dcb67c')); c.r(16, 62, 24, 12, INK); c.r(17, 63, 22, 5, R['oak'][5]); c.r(17, 68, 22, 5, R['oak'][3])
        c.r(6, 7, 8, 85, INK); c.r(6, 7, 7, 85, q[2]); c.r(12, 7, 1, 85, q[4])
    elif style == 'us':
        dk = .62 if state == 'locked' else 1
        c.r(6, 7, 44, 85, q[3] * dk); c.r(6, 7, 44, 1, q[5] * dk); c.r(6, 7, 1, 85, q[4] * dk); c.r(49, 7, 1, 85, q[1])
        c.r(14, 14, 28, 34, INK)
        g = hx('#39415e') if state == 'locked' else hx('#fbe7ae')
        c.r(15, 15, 26, 32, g)
        if state != 'locked':
            c.r(18, 20, 20, 11, INK); c.r(19, 21, 18, 9, R['navy'][2]); c.r(21, 23, 9, 1, R['paper'][5]); c.r(15, 38, 26, 9, hx('#e4be82'))
            for i in range(3): c.disc(20 + i * 8, 39, 3, 3, R['wood'][1])
        for i in range(12): c.px([(16 + i, 34 - i), (17 + i, 34 - i)], (g * 1.12).clip(0, 255))
        c.r(13, 56, 30, 28, q[2] * dk); c.r(14, 57, 28, 26, q[3] * dk); c.r(14, 57, 28, 1, q[1] * dk)
        c.r(43, 52, 4, 6, INK); c.r(44, 53, 2, 4, R['gold'][3])
    else:
        dk = .62 if state == 'locked' else 1
        for k in range(2):
            X = 6 + k * 22
            c.r(X, 7, 22, 85, INK); c.r(X + (0 if k == 0 else 1), 8, 21, 84, q[4] * dk); c.r(X + 1, 8, 20, 1, q[5] * dk)
            g = hx('#39415e') if state == 'locked' else hx('#fbe7ae')
            c.r(X + 3, 14, 16, 30, INK); c.r(X + 4, 15, 14, 28, g); c.r(X + 10, 15, 1, 28, INK)
            c.r(X + 3, 52, 16, 34, q[3] * dk); c.r(X + 4, 53, 14, 32, q[4] * dk)
        c.r(24, 50, 2, 9, INK); c.r(31, 50, 2, 9, INK)
    if state == 'locked':
        c.r(22, 56, 12, 11, INK); c.r(23, 57, 10, 9, R['gold'][3]); c.r(23, 57, 10, 1, R['gold'][5]); c.r(27, 60, 2, 4, INK)
        c.frame(24, 50, 8, 8, INK, 2); c.r(25, 51, 1, 6, R['metal'][4]); c.r(30, 51, 1, 6, R['metal'][4])
    c.save('hall/door_%s_%s.png' % (style, state))


def cork(name='noticeboard', w=84, h=48):
    c = C(w, h, clear=True)
    c.r(0, 0, w, h, INK); c.r(1, 1, w - 2, h - 2, R['wood'][3]); c.r(1, 1, w - 2, 1, R['wood'][5]); c.r(4, 4, w - 8, h - 8, INK); c.r(5, 5, w - 10, h - 10, hx('#c99a62'))
    for i in range(170):
        g = rng(i, 77); c.r(5 + g % (w - 11), 5 + (g >> 9) % (h - 11), 1, 1, hx('#b5854f') if g & 1 else hx('#d9ad78'))
    items = [(9, 9, 16, 20, 'paper'), (29, 8, 20, 14, 'gold'), (53, 10, 14, 18, 'paper'), (30, 26, 16, 14, 'sky'), (50, 31, 22, 10, 'coral'), (10, 32, 15, 9, 'teal')]
    for i, (x, y, a, b, q) in enumerate(items):
        c.sh(x + 1, y + 2, a, b, .7); c.r(x, y, a, b, R[q][5 if q == 'paper' else 4])
        for j in range(3, b - 3, 3): c.r(x + 3, y + j, a - 6 - (j * i) % 5, 1, R['navy'][3] if q == 'paper' else R[q][2])
        c.r(x + a // 2, y - 1, 2, 3, R['coral'][2])
    c.save('hall/%s.png' % name)


def trophy():
    c = C(84, 96, clear=True)
    q = R['wood']
    c.r(0, 0, 84, 96, INK); c.r(1, 1, 82, 94, q[3]); c.r(1, 1, 82, 3, q[5]); c.r(5, 8, 74, 62, INK); c.r(6, 9, 72, 60, hx('#27405a')); c.r(6, 9, 72, 14, hx('#37587a'))
    for y in (38, 69): c.r(5, y, 74, 3, INK); c.r(6, y, 72, 1, q[4])
    for i in range(16): c.px([(60 + i, 30 - i), (61 + i, 30 - i), (14 + i, 64 - i)], hx('#7fa6c4'))
    c.r(5, 74, 35, 18, INK); c.r(6, 75, 33, 16, q[2]); c.r(44, 74, 35, 18, INK); c.r(45, 75, 33, 16, q[2]); c.r(36, 82, 3, 3, R['gold'][3]); c.r(45, 82, 3, 3, R['gold'][3])
    c.save('hall/trophy_case.png')


def closet():
    c = C(64, 92, clear=True)
    q = R['metal']
    c.r(0, 0, 64, 92, INK); c.r(1, 1, 62, 90, q[2]); c.r(1, 1, 62, 1, q[4]); c.r(3, 4, 58, 86, hx('#3a3346'))
    for s, y in enumerate((26, 48, 70, 88)):
        c.r(2, y, 60, 3, q[3]); c.r(2, y, 60, 1, q[5]); c.r(2, y + 3, 60, 1, INK)
        x = 6
        for i in range(4):
            g = rng(s, i, 31); a = 9 + g % 5; b = 9 + (g >> 6) % 8; p = R[pick(['teal', 'coral', 'gold', 'leaf', 'plum', 'navy'], g)]
            c.r(x, y - b, a, b, INK); c.r(x + 1, y - b + 1, a - 2, b - 1, p[3]); c.r(x + 1, y - b + 1, a - 2, 1, p[5]); c.r(x + 3, y - b // 2 - 1, a - 5, 2, R['paper'][5])
            x += a + 2
    c.save('hall/supplies.png')


def planning():
    c = C(84, 60, clear=True)
    c.r(8, 30, 5, 29, INK); c.r(71, 30, 5, 29, INK); c.r(9, 30, 3, 28, R['wood'][2]); c.r(72, 30, 3, 28, R['wood'][2])
    c.box(0, 18, 84, 14, 8, 'oak')
    c.r(26, 2, 26, 18, INK); c.r(27, 3, 24, 14, R['sky'][4]); c.r(30, 6, 12, 1, R['navy'][3]); c.r(30, 9, 17, 1, R['navy'][4]); c.r(30, 12, 9, 1, R['teal'][2]); c.r(23, 20, 32, 5, INK); c.r(24, 21, 30, 3, R['metal'][3])
    c.r(60, 20, 14, 9, R['paper'][5]); c.r(62, 22, 9, 1, R['navy'][4]); c.r(62, 25, 7, 1, R['navy'][4])
    c.r(8, 15, 7, 9, INK); c.r(9, 16, 5, 7, R['coral'][3]); c.r(9, 16, 5, 1, R['wood'][0])
    c.save('hall/planning_table.png')


def bench():
    c = C(64, 28, clear=True)
    c.r(5, 14, 4, 13, INK); c.r(55, 14, 4, 13, INK); c.box(0, 6, 64, 6, 5, 'wood'); c.r(1, 0, 62, 5, INK); c.r(2, 1, 60, 3, R['wood'][3])
    c.save('hall/bench.png')


def fountain():
    c = C(26, 46, clear=True)
    c.r(2, 10, 22, 26, INK); c.r(3, 11, 20, 24, R['metal'][4]); c.r(3, 11, 20, 2, R['metal'][5]); c.r(5, 14, 16, 5, R['metal'][2]); c.r(18, 8, 3, 5, INK); c.r(6, 24, 14, 1, R['metal'][3]); c.r(9, 36, 8, 10, INK); c.r(10, 36, 6, 9, R['metal'][2])
    c.save('hall/fountain.png')


def ends(style):
    c = C(420, 288, 260, 0); wall(c, -260, 160, style); floor(c, -260, 160, style)          # entrance: glass doors, daylight
    c.r(-260, 0, 262, 132, R['stone'][2]);  c.r(-260, 0, 262, 288, hx('#b9a48e'))
    for y in range(0, 288, 12):
        for x in range(-260, 2, 24):
            o = 12 if (y // 12) % 2 else 0; w = min(23, 2 - x - o)
            if w > 0: c.r(x + o, y, w, 11, R['brick'][3] * (1 + ((rng(x, y) % 5) - 2) * .02))
    c.r(0, 0, 3, 288, INK)
    c.r(18, 26, 118, 106, INK); c.r(20, 28, 114, 104, R['oak'][3])
    for i, x in enumerate((24, 79)):
        c.r(x, 32, 50, 100, INK); c.r(x + 1, 33, 48, 99, R['sky'][3]); c.r(x + 1, 33, 48, 34, R['sky'][2])
        c.r(x + 1, 96, 48, 36, R['grass'][3]); c.r(x + 14, 100, 22, 32, R['stone'][3])
        for j in range(5): c.disc(x + 6 + j * 10, 94, 7, 6 + rng(j, i) % 5, R['leaf'][2 + j % 2])
        c.disc(x + 16 + i * 12, 46, 9, 4, R['paper'][5]); c.disc(x + 24 + i * 12, 44, 7, 4, R['paper'][5])
        c.r(x + 1, 92, 48, 5, INK); c.r(x + 2, 93, 46, 2, R['metal'][4]); c.r(x + (44 if i == 0 else 3), 82, 3, 24, R['gold'][3])
        for j in range(14): c.px([(x + 8 + j, 76 - j), (x + 9 + j, 76 - j)], R['sky'][5])
    c.r(14, 132, 126, 9, INK); c.r(15, 133, 124, 7, hx('#6d5a52'))
    for x in range(17, 138, 3): c.r(x, 134, 1, 5, hx('#8a756a'))
    lamp(c, 60)
    for i in range(26): c.r(20 + i, 142 + i * 2, 112, 2, (c.a[142 + i * 2, 300] * 0 + hx('#f7e6bd')) if i < 0 else hx('#ece0c4'))
    c.save('hall/end_left_%s.png' % style)
    c = C(420, 288); wall(c, 0, 160, style); floor(c, 0, 160, style); lamp(c, 40)              # far end: tall window, plants
    c.r(20, 24, 92, 74, INK); c.r(22, 26, 88, 70, R['paper'][4]); c.r(25, 29, 82, 64, INK); c.r(26, 30, 80, 62, R['sky'][3]); c.r(26, 30, 80, 22, R['sky'][2])
    c.disc(48, 42, 10, 4, R['paper'][5]); c.disc(86, 50, 12, 4, R['paper'][5])
    for j in range(9): c.disc(28 + j * 10, 88, 9, 8 + rng(j, 4) % 8, R['leaf'][2 + j % 2])
    c.r(26, 90, 80, 2, R['leaf'][2]); c.r(64, 30, 3, 62, INK); c.r(65, 30, 1, 62, R['paper'][4]); c.r(26, 60, 80, 2, INK)
    c.r(16, 96, 100, 5, INK); c.r(17, 97, 98, 3, R['paper'][5])
    c.r(157, 0, 3, 288, INK); c.r(160, 0, 260, 288, hx('#b9a48e'))
    for y in range(0, 288, 12):
        for x in range(160, 420, 24):
            o = 12 if (y // 12) % 2 else 0; c.r(x + o, y, 23, 11, R['brick'][3] * (1 + ((rng(x, y) % 5) - 2) * .02))
    c.save('hall/end_right_%s.png' % style)


if __name__ == '__main__':
    for s in ('us', 'kr'):
        for k in range(5): bay(s, k)
        for st in ('closed', 'open', 'locked'): door(s, st)
        ends(s)
    cork(); trophy(); closet(); planning(); bench(); fountain()
