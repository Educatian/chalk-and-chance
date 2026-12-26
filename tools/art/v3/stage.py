"""Classroom stage backdrops (US and Korean look): one 1360x700 picture per style, with the
schoolyard outside the windows and the hallway past the door wall, so wide phones never see a
black gutter. The 24x13 walkable grid, walls and seats are untouched: this is only a picture
under them. Design (0, 0) sits at (200, 80)."""
from paint import C, RAMP as R, INK, rng, pick, hx
import numpy as np

T = 32
RX, RY = 96, 78                       # room origin in design space
X0, X1 = RX, RX + 24 * T              # 96 .. 864
Y0, Y1 = RY, RY + 13 * T              # 78 .. 494
W, H, OX, OY = 1360, 700, 200, 80


# ------------------------------------------------------------------ ground
def floor_us(c):
    a, b = hx('#e6cd9f'), hx('#dcc193')
    for ty in range(13):
        for tx in range(24):
            x, y = X0 + tx * T, Y0 + ty * T
            for q in range(4):                          # 16 px vinyl tiles, two warm tones
                qx, qy = x + (q % 2) * 16, y + (q // 2) * 16
                k = (tx * 2 + q % 2 + ty * 2 + q // 2) % 2
                base = (a if k else b) * (1 + ((rng(qx, qy) % 7) - 3) * 0.004)
                c.r(qx, qy, 16, 16, base)
                c.r(qx, qy, 16, 1, base * 1.045); c.r(qx, qy, 1, 16, base * 1.045)
                c.r(qx, qy + 15, 16, 1, base * 0.93); c.r(qx + 15, qy, 1, 16, base * 0.93)
                for i in range(3):
                    h = rng(qx, qy, i)
                    c.r(qx + 2 + h % 12, qy + 2 + (h >> 8) % 12, 1 + (h >> 16) % 2, 1, base * (0.95 if h & 1 else 1.05))


def floor_kr(c):
    tones = [hx('#d9a566'), hx('#cf9859'), hx('#e0b074'), hx('#d49f60')]
    for row in range(13 * 4):
        y = Y0 + row * 8
        x = X0 - (rng(row) % 96)
        k = 0
        while x < X1:
            w = 72 + rng(row, k) % 56
            q = tones[rng(row, k, 7) % 4]
            xa = max(x, X0)
            ww = min(x + w, X1) - xa
            if ww > 0:
                c.r(xa, y, ww, 8, q)
                c.r(xa, y, ww, 1, q * 1.07)
                c.r(xa, y + 7, ww, 1, q * 0.84)
                c.r(xa + ww - 1, y, 1, 8, q * 0.80)
                for i in range(2):
                    h = rng(row, k, i, 3)
                    gx = xa + 4 + h % max(1, ww - 24)
                    c.r(gx, y + 2 + (h >> 9) % 4, 8 + (h >> 14) % 12, 1, q * 0.94)
            x += w; k += 1


# ------------------------------------------------------------------ front wall
WT, WB = -80, Y0 + T                  # wall picture runs from above the frame to the floor line (110)


def wall_front(c, style):
    up = R['cream'][4] if style == 'us' else hx('#f3efe2')
    dado = R['sage'] if style == 'us' else R['cream']
    c.r(X0, WT, X1 - X0, WB - WT, up)
    for x in range(X0, X1, 64):                       # faint panel seams
        c.r(x, WT, 1, WB - WT, up * 0.965)
    c.grad(X0, WT, X1 - X0, 126, 0.30, 0.0)
    c.r(X0, 88, X1 - X0, 22, dado[3])                 # wainscot
    c.r(X0, 86, X1 - X0, 2, dado[5]); c.r(X0, 88, X1 - X0, 1, dado[1])
    for x in range(X0 + 4, X1, 16):
        c.r(x, 91, 1, 13, dado[2]); c.r(x + 1, 91, 1, 13, dado[4])
    c.r(X0, 104, X1 - X0, 5, R['stone'][4]); c.r(X0, 104, X1 - X0, 1, R['stone'][5])
    c.r(X0, 109, X1 - X0, 1, INK)


def shadow_on_wall(c, x, y, w, h):
    c.sh(x + 2, y + h, w, 3, 0.55); c.sh(x + w, y + 2, 3, h - 2 + 3 - 3, 0.55)


def poster(c, x, y, kind, w=24, h=30):
    shadow_on_wall(c, x, y, w, h)
    c.r(x, y, w, h, INK); c.r(x + 1, y + 1, w - 2, h - 2, R['paper'][4])
    col = R[['coral', 'teal', 'gold', 'plum', 'navy', 'leaf'][kind % 6]]
    c.r(x + 1, y + 1, w - 2, 6, col[3]); c.r(x + 1, y + 6, w - 2, 1, col[1])
    c.r(x + 4, y + 3, w - 8, 2, R['paper'][5])
    k = kind % 6
    if k == 0:                                        # number line
        c.r(x + 4, y + 14, w - 8, 1, INK)
        for i in range(5):
            c.r(x + 4 + i * (w - 9) // 4, y + 12, 1, 5, INK)
        c.r(x + 6, y + 20, w - 12, 5, col[4]); c.r(x + 6, y + 20, (w - 12) // 2, 5, col[2])
    elif k == 1:                                      # plant cycle
        c.disc(x + w // 2, y + 17, 7, 7, R['leaf'][4]); c.r(x + w // 2 - 1, y + 13, 2, 11, R['leaf'][1])
        c.r(x + w // 2 - 5, y + 14, 4, 2, R['leaf'][2]); c.r(x + w // 2 + 1, y + 17, 4, 2, R['leaf'][2])
    elif k == 2:                                      # sun + lines
        c.disc(x + 8, y + 14, 4, 4, R['gold'][3])
        for i in range(3):
            c.r(x + 14, y + 11 + i * 3, w - 18, 1, R['paper'][1])
        c.r(x + 4, y + 22, w - 8, 3, R['grass'][3])
    elif k == 3:                                      # speech bubbles
        c.r(x + 4, y + 10, 10, 6, col[4]); c.r(x + 6, y + 16, 2, 2, col[4])
        c.r(x + 9, y + 19, 11, 6, R['teal'][4]); c.r(x + 15, y + 25, 2, 1, R['teal'][4])
    elif k == 4:                                      # planets
        c.r(x + 2, y + 8, w - 4, h - 10, R['navy'][1])
        c.disc(x + 8, y + 16, 4, 4, R['gold'][3]); c.disc(x + 16, y + 21, 3, 3, R['coral'][3])
        c.px([(x + 15, y + 11), (x + 19, y + 14), (x + 5, y + 24)], R['paper'][5])
    else:                                             # book stack
        for i, q in enumerate(('coral', 'gold', 'teal')):
            c.r(x + 5 + i % 2, y + 13 + i * 4, w - 11, 4, R[q][2]); c.r(x + 5 + i % 2, y + 13 + i * 4, w - 11, 1, R[q][4])


def door(c, x, y, h, ramp='oak'):
    q = R[ramp]
    c.r(x, y, 32, h, INK); c.r(x + 1, y + 1, 30, h - 1, R['stone'][3])
    c.r(x + 3, y + 3, 26, h - 3, INK); c.r(x + 4, y + 4, 24, h - 4, q[3])
    c.r(x + 4, y + 4, 24, 1, q[5]); c.r(x + 4, y + 4, 1, h - 4, q[4]); c.r(x + 27, y + 4, 1, h - 4, q[2])
    c.r(x + 8, y + 8, 16, 18, INK); c.r(x + 9, y + 9, 14, 16, R['sky'][2])
    c.px([(x + 10 + i, y + 20 - i) for i in range(10)] + [(x + 11 + i, y + 20 - i) for i in range(10)], R['sky'][4])
    c.r(x + 8, y + 32, 16, h - 38, q[2]); c.r(x + 9, y + 33, 14, h - 40, q[3])
    c.r(x + 23, y + 29, 3, 3, R['gold'][3]); c.r(x + 23, y + 31, 3, 1, R['gold'][1])


def clock(c, cx, cy):
    c.disc(cx + 1, cy + 2, 9, 9, R['cream'][2]); c.disc(cx, cy, 9, 9, INK); c.disc(cx, cy, 8, 8, R['coral'][2]); c.disc(cx, cy, 6, 6, R['paper'][5])
    c.r(cx, cy - 4, 1, 5, INK); c.r(cx, cy, 4, 1, INK); c.px([(cx, cy)], R['coral'][2])


def board_us(c):
    x, y, w, h = X0 + 9 * T - 6, 40, 6 * T + 12, 56
    shadow_on_wall(c, x, y, w, h)
    c.r(x, y, w, h, INK); c.r(x + 1, y + 1, w - 2, h - 2, R['metal'][3]); c.r(x + 1, y + 1, w - 2, 1, R['metal'][5])
    c.r(x + 4, y + 4, w - 8, h - 10, R['paper'][5])
    for i in range(46):                               # soft reflection band
        c.r(x + 14 + i, y + 4 + i, 16 if i < 46 else 0, 1, hx('#f1f6f7'))
    c.r(x + 2, y + h - 5, w - 4, 3, R['metal'][4]); c.r(x + 2, y + h - 2, w - 4, 1, R['metal'][1])
    for i, q in enumerate(('coral', 'navy', 'leaf')):
        c.r(x + 20 + i * 9, y + h - 6, 7, 2, R[q][2])
    c.r(x + w - 34, y + h - 7, 12, 3, INK); c.r(x + w - 33, y + h - 7, 10, 2, R['navy'][3])
    b, g, k = R['navy'][3], R['leaf'][2], R['coral'][2]
    # marker drawings left and right of the panel: fraction circle, bar, notes
    c.disc(x + 26, y + 22, 9, 9, b); c.disc(x + 26, y + 22, 8, 8, R['paper'][5])
    c.r(x + 26, y + 14, 1, 17, b); c.r(x + 18, y + 22, 17, 1, b)
    for yy in range(y + 15, y + 22):
        c.r(x + 27, yy, int((64 - (y + 22 - yy) ** 2) ** .5) - 1, 1, R['navy'][5])
    c.r(x + 14, y + 37, 26, 1, k); c.r(x + 14, y + 40, 18, 1, k)
    for i, l in enumerate((24, 17, 21)):
        c.r(x + w - 44, y + 13 + i * 7, l, 1, [g, b, k][i]); c.r(x + w - 48, y + 12 + i * 7, 2, 2, [g, b, k][i])
    c.r(x + w - 46, y + 36, 30, 5, R['gold'][4]); c.r(x + w - 46, y + 36, 15, 5, R['gold'][2]); c.frame(x + w - 46, y + 36, 30, 5, R['gold'][0])
    # interactive panel
    px, pw = x + 54, w - 108
    c.sh(px + 2, y + 2, pw + 2, 46, 0.6)
    c.r(px, y - 2, pw, 46, INK); c.r(px + 2, y, pw - 4, 41, hx('#16304a'))
    c.r(px + 2, y, pw - 4, 8, hx('#21496a')); c.r(px + 6, y + 3, 34, 2, R['paper'][5])
    for i in range(4):
        c.r(px + 8 + i * 13, y + 13, 12, 10, R['gold'][3] if i < 3 else hx('#2c5f80')); c.r(px + 8 + i * 13, y + 13, 12, 1, R['gold'][5] if i < 3 else hx('#4a84a4'))
    c.r(px + 66, y + 14, 22, 2, R['sky'][3]); c.r(px + 66, y + 19, 16, 2, R['sky'][1])
    for i in range(4):
        c.r(px + 8 + i * 13, y + 28, 12, 6, R['teal'][3] if i < 2 else hx('#2c5f80'))
    c.r(px + 66, y + 30, 18, 2, R['sky'][1])


def board_kr(c):
    x, y, w, h = X0 + 8 * T, 44, 8 * T, 52
    shadow_on_wall(c, x, y, w, h)
    c.r(x, y, w, h, INK); c.r(x + 1, y + 1, w - 2, h - 2, R['metal'][4])
    g = hx('#2f6b55')
    c.r(x + 4, y + 4, w - 8, h - 10, g)
    for i in range(40):
        h1 = rng(i, 77)
        c.r(x + 8 + h1 % (w - 40), y + 6 + (h1 >> 9) % (h - 18), 6 + (h1 >> 15) % 18, 1, g * 1.07)
    c.r(x + w // 2 - 1, y + 4, 2, h - 10, R['metal'][3]); c.r(x + 4, y + 4, w - 8, 1, g * 0.7)
    ch, ye = hx('#eef3e4'), R['gold'][4]
    c.disc(x + 28, y + 22, 9, 9, ch); c.disc(x + 28, y + 22, 8, 8, g); c.r(x + 28, y + 14, 1, 17, ch); c.r(x + 20, y + 22, 17, 1, ch)
    for i, l in enumerate((44, 30, 38)):
        c.r(x + 48, y + 14 + i * 7, l, 1, ch if i != 1 else ye)
    c.frame(x + 146, y + 13, 72, 10, ch)
    for i in range(1, 4):
        c.r(x + 146 + i * 18, y + 13, 1, 10, ch)
    c.r(x + 147, y + 14, 53, 8, g * 1.5)
    c.r(x + 150, y + 30, 40, 1, ye); c.r(x + 150, y + 35, 28, 1, ch)
    c.r(x + 2, y + h - 5, w - 4, 3, R['oak'][3]); c.r(x + 2, y + h - 5, w - 4, 1, R['oak'][5])
    c.r(x + 40, y + h - 7, 12, 3, R['navy'][2]); c.r(x + 60, y + h - 6, 6, 1, ch); c.r(x + 70, y + h - 6, 6, 1, ye)
    # TV on a swing arm, right of the board
    tx = x + w + 8
    shadow_on_wall(c, tx, 48, 50, 32)
    c.r(tx, 48, 50, 32, INK); c.r(tx + 2, 50, 46, 27, hx('#16304a')); c.r(tx + 6, 54, 24, 2, R['paper'][5])
    for i in range(3):
        c.r(tx + 6 + i * 11, 60, 10, 8, R['gold'][3] if i < 2 else hx('#2c5f80'))
    # flag frame and class motto above the board sit under the HUD band; keep small frames at the sides
    c.r(x - 40, 52, 30, 22, INK); c.r(x - 39, 53, 28, 20, R['oak'][3]); c.r(x - 37, 55, 24, 16, R['paper'][5])
    c.disc(x - 25, 63, 4, 4, R['coral'][2]); c.r(x - 29, 63, 8, 3, R['navy'][3])


# ------------------------------------------------------------------ side walls
def windows_left(c, style):
    c.r(X0, Y0 + T - 0, T, Y1 - Y0 - T, R['stone'][3])
    c.r(X0 - 6, WT, 12, Y1 - WT + 12, INK); c.r(X0 - 5, WT, 10, Y1 - WT + 11, R['cream'][3]); c.r(X0 - 5, WT, 2, Y1 - WT + 11, R['cream'][5])
    for y0, n in ((Y0 + 2 * T, 4), (Y0 + 7 * T, 4)):
        h = n * T
        c.r(X0 - 7, y0, 14, h, INK); c.r(X0 - 6, y0 + 1, 12, h - 2, R['sky'][3])
        c.r(X0 - 5, y0 + 1, 3, h - 2, R['sky'][5]); c.r(X0 + 3, y0 + 1, 2, h - 2, R['sky'][2])
        for i in range(1, n):
            c.r(X0 - 6, y0 + i * T - 2, 12, 4, R['stone'][4]); c.r(X0 - 6, y0 + i * T + 1, 12, 1, R['stone'][1])
    # deep sill / radiator run along the wall
    for ty in range(1, 12):
        y = Y0 + ty * T
        c.r(X0 + 6, y, 18, T, R['oak'][4] if style == 'us' else R['stone'][4])
    q = R['oak'] if style == 'us' else R['stone']
    c.r(X0 + 6, Y0 + T, 1, 11 * T, q[5]); c.r(X0 + 22, Y0 + T, 2, 11 * T, q[2]); c.r(X0 + 24, Y0 + T, 1, 11 * T, INK)
    c.r(X0 + 25, Y0 + T, 7, 11 * T, None if False else q[1]); 
    for y in range(Y0 + T, Y1 - T, 4):
        c.r(X0 + 25, y, 6, 2, q[2])
    c.r(X0 + 31, Y0 + T, 1, 11 * T, INK)
    # things that live on a window sill
    pot(c, X0 + 9, Y0 + 2 * T + 8, 0); pot(c, X0 + 9, Y0 + 3 * T + 16, 1); pot(c, X0 + 9, Y0 + 5 * T + 6, 2)
    books(c, X0 + 8, Y0 + 6 * T + 10, 5); tank(c, X0 + 6, Y0 + 7 * T + 14); pot(c, X0 + 9, Y0 + 9 * T, 1)
    jar(c, X0 + 10, Y0 + 10 * T + 2); pot(c, X0 + 9, Y0 + 10 * T + 22, 0)
    if style == 'kr':                                  # tied curtains
        for y in (Y0 + 2 * T - 4, Y0 + 6 * T - 8, Y0 + 7 * T - 4, Y0 + 11 * T - 10):
            c.r(X0 + 5, y, 8, 14, INK); c.r(X0 + 6, y + 1, 6, 12, R['teal'][4]); c.r(X0 + 8, y + 1, 1, 12, R['teal'][3]); c.r(X0 + 10, y + 1, 1, 12, R['teal'][2])


def pot(c, x, y, k):
    c.sh(x + 2, y + 11, 13, 4, 0.6)
    q = R[['coral', 'gold', 'navy'][k % 3]]
    c.r(x + 2, y + 6, 10, 9, INK); c.r(x + 3, y + 7, 8, 7, q[2]); c.r(x + 3, y + 7, 8, 2, q[4])
    g = R['leaf']
    c.disc(x + 7, y + 2, 7, 6, INK); c.disc(x + 7, y + 2, 6, 5, g[2])
    c.px([(x + 4, y), (x + 5, y - 1), (x + 8, y - 2), (x + 9, y), (x + 6, y + 2), (x + 3, y + 3), (x + 10, y + 3)], g[4])
    c.px([(x + 5, y), (x + 9, y - 1), (x + 7, y + 1)], g[3])
    if k == 1:
        c.px([(x + 4, y - 1), (x + 10, y + 1), (x + 7, y + 3)], R['coral'][4])


def books(c, x, y, n):
    c.sh(x + 2, y + 1, 14, n * 3 + 2, 0.7)
    for i in range(n):
        q = R[pick(['coral', 'navy', 'gold', 'teal', 'plum'], x, y, i)]
        c.r(x + rng(i, x) % 2, y + i * 3, 13, 4, INK); c.r(x + 1 + rng(i, x) % 2, y + i * 3 + 1, 11, 2, q[3]); c.r(x + 1 + rng(i, x) % 2, y + i * 3 + 1, 2, 2, q[5])


def jar(c, x, y):
    c.r(x, y, 11, 13, INK); c.r(x + 1, y + 4, 9, 8, R['sky'][3]); c.r(x + 1, y + 4, 2, 8, R['sky'][5])
    for i, q in enumerate(('coral', 'gold', 'leaf', 'navy')):
        c.r(x + 1 + i * 2 + i // 2, y - 3 + i % 2, 2, 9, R[q][3])


def tank(c, x, y):
    c.r(x, y, 18, 30, INK); c.r(x + 1, y + 1, 16, 28, R['sky'][2]); c.r(x + 1, y + 1, 16, 2, R['metal'][3])
    c.r(x + 2, y + 4, 14, 24, hx('#58b4c9')); c.r(x + 2, y + 4, 2, 24, hx('#8fdbe2')); c.r(x + 2, y + 24, 14, 4, R['gold'][4])
    c.px([(x + 12, y + 23), (x + 12, y + 22), (x + 13, y + 21), (x + 12, y + 20), (x + 5, y + 23), (x + 5, y + 22)], R['leaf'][3])
    c.r(x + 7, y + 11, 4, 3, R['coral'][3]); c.r(x + 11, y + 12, 2, 1, R['coral'][2]); c.r(x + 6, y + 17, 3, 2, R['gold'][3])


def bookcase(c, x, y, h):
    """low shelf against the right wall, seen from above with its shelves facing the room"""
    c.sh(x - 5, y + 3, 5, h, 0.62)
    c.r(x, y, 22, h, INK); q = R['oak']
    c.r(x + 1, y + 1, 20, h - 2, q[3]); c.r(x + 13, y + 1, 8, h - 2, q[4]); c.r(x + 13, y + 1, 1, h - 2, q[5]); c.r(x + 1, y + 1, 12, h - 2, q[1])
    yy = y + 3
    i = 0
    while yy < y + h - 5:
        b = 3 + rng(yy, x) % 3
        k = R[pick(['coral', 'navy', 'gold', 'teal', 'plum', 'leaf', 'paper'], yy, i)]
        c.r(x + 3, yy, 9, b, k[2]); c.r(x + 3, yy, 9, 1, k[4]); c.r(x + 9, yy, 2, b, k[3])
        yy += b
        i += 1
        if i % 6 == 0:
            c.r(x + 1, yy, 12, 2, q[3]); yy += 2


def globe(c, x, y):
    c.sh(x - 3, y + 14, 16, 4, 0.6)
    c.disc(x + 7, y + 7, 8, 8, INK); c.disc(x + 7, y + 7, 7, 7, R['navy'][3]); c.disc(x + 5, y + 5, 4, 3, R['leaf'][3])
    c.r(x + 8, y + 8, 4, 3, R['leaf'][3]); c.px([(x + 3, y + 3), (x + 4, y + 2)], R['sky'][4]); c.r(x + 4, y + 15, 7, 3, R['wood'][2]); c.r(x + 4, y + 17, 7, 1, INK)


def right_wall(c, style):
    c.r(X1 - T, Y0 + T, T, Y1 - Y0 - T, 0)
    # floor continues under the furniture
    (floor_us if style == 'us' else floor_kr)(c) if False else None
    c.r(X1 - 8, WT, 14, Y1 - WT + 12, INK); c.r(X1 - 7, WT, 12, Y1 - WT + 11, R['cream'][3]); c.r(X1 - 7, WT, 2, Y1 - WT + 11, R['cream'][5]); c.r(X1 + 3, WT, 2, Y1 - WT + 11, R['cream'][2])
    x = X1 - 30
    # cork boards hung on the wall edge
    for k, y in enumerate((Y0 + 2 * T, Y0 + 3 * T + 6)):
        c.sh(X1 - 22, y + 3, 16, 34, 0.7)
        c.r(X1 - 18, y, 12, 34, INK); c.r(X1 - 17, y + 1, 10, 32, hx('#c8965e')); 
        for i in range(4):
            q = R[pick(['coral', 'gold', 'teal', 'paper', 'plum'], y, i)]
            c.r(X1 - 16 + (i % 2) * 4, y + 3 + i * 7, 5, 6, q[4]); c.px([(X1 - 14 + (i % 2) * 4, y + 3 + i * 7)], R['coral'][1])
    # open doorway to the hall, rows 5-6
    dy = Y0 + 5 * T
    c.r(X1 - 9, dy, 16, 2 * T, INK); c.r(X1 - 8, dy + 3, 14, 2 * T - 6, hx('#cdbd9f'))
    c.r(X1 - 8, dy + 3, 14, 4, R['cream'][1])
    c.r(X1 - 30, dy + 2, 23, 6, INK); c.r(X1 - 29, dy + 3, 21, 4, R['oak'][3]); c.r(X1 - 29, dy + 3, 21, 1, R['oak'][5])   # door swung in
    c.r(X1 - 28, dy + 8, 20, 3, INK * 0 + hx('#b08a56'))
    # mat
    c.r(X1 - 28, dy + 18, 19, 34, INK); c.r(X1 - 27, dy + 19, 17, 32, R['coral'][1]); c.frame(X1 - 26, dy + 20, 15, 30, R['coral'][3])
    pot(c, x + 6, Y0 + 7 * T + 14, 0)
    bookcase(c, x, Y0 + 8 * T + 6, 3 * T - 10)
    globe(c, x + 9, Y0 + 8 * T - 12)


def back_wall(c, style):
    y = Y1 - T
    c.r(X0 + 6, y, X1 - X0 - 14, T, R['stone'][2])
    q = R['oak'] if style == 'us' else R['stone']
    x = X0 + 6
    n = 0
    end = X1 - 8
    c.r(x, y, end - x, T, INK)
    while x < end:
        w = min(40, end - x)
        c.r(x + 1, y + 1, w - 1, T - 2, q[4]); c.r(x + 1, y + 1, w - 1, 2, q[5]); c.r(x + 1, y + 24, w - 1, 6, q[2]); c.r(x + 1, y + 24, w - 1, 1, q[1])
        c.r(x + w - 1, y + 1, 1, T - 2, q[2])
        k = [0, 1, 6, 2, 7, 3, 4, 8, 1, 6, 0, 9, 7, 3, 9, 4, 5, 9, 0][n % 19]      # one sink, one class pet
        cx = x + 5
        if w >= 36:
            if k in (0, 4, 7):                        # bin pair
                for j in range(2):
                    b = R[pick(['coral', 'teal', 'gold', 'navy', 'plum', 'leaf'], n, j)]
                    bx = x + 4 + j * 17
                    c.sh(bx + 2, y + 20, 14, 3, .6)
                    c.r(bx, y + 4, 15, 17, INK); c.r(bx + 1, y + 5, 13, 15, b[2]); c.r(bx + 1, y + 5, 13, 1, b[4]); c.r(bx + 2, y + 7, 11, 8, b[0])
                    for i in range(4):
                        c.r(bx + 3 + i * 2 + i // 2, y + 6 + (rng(n, j, i) % 3), 2, 8, R[pick(['paper', 'gold', 'coral', 'sky'], n, i, j)][4])
            elif k == 1:
                books(c, x + 4, y + 5, 4); pot(c, x + 22, y + 6, n)
            elif k == 2:                              # class pet: hamster house
                c.r(x + 5, y + 3, 30, 19, INK); c.r(x + 6, y + 4, 28, 17, hx('#f0dfae')); c.r(x + 6, y + 4, 28, 2, R['coral'][3])
                for i in range(7):
                    c.r(x + 8 + i * 4, y + 6, 1, 15, R['metal'][3])
                c.r(x + 11, y + 14, 7, 5, hx('#d9985a')); c.r(x + 16, y + 13, 3, 3, hx('#f3c691')); c.px([(x + 18, y + 14)], INK)
                c.disc(x + 27, y + 14, 4, 4, R['teal'][3]); c.disc(x + 27, y + 14, 2, 2, hx('#f0dfae'))
            elif k == 3:
                globe(c, x + 5, y + 3); jar(c, x + 25, y + 7)
            elif k == 5:                              # sink
                c.r(x + 4, y + 4, 30, 17, INK); c.r(x + 5, y + 5, 28, 15, R['metal'][4]); c.r(x + 8, y + 8, 22, 10, R['metal'][2]); c.r(x + 9, y + 9, 20, 8, R['sky'][3]); c.r(x + 17, y + 3, 3, 8, R['metal'][5]); c.r(x + 17, y + 10, 3, 1, INK)
            elif k == 6:                              # paper trays
                for i in range(3):
                    c.r(x + 6 + i, y + 5 + i * 5, 26, 7, INK); c.r(x + 7 + i, y + 6 + i * 5, 24, 5, R['paper'][4 + i % 2]); c.r(x + 9 + i, y + 8 + i * 5, 14, 1, R['paper'][1])
            elif k == 8:                              # blocks model
                for i, b in enumerate(('coral', 'gold', 'teal', 'navy')):
                    c.box(x + 5 + i * 7, y + 9 - i * 2, 9, 5, 8 + i * 2, b)
        x += w
        n += 1
    c.r(X0 - 6, Y1, X1 - X0 + 12, 10, INK); c.r(X0 - 5, Y1 + 1, X1 - X0 + 10, 7, R['cream'][3]); c.r(X0 - 5, Y1 + 1, X1 - X0 + 10, 2, R['cream'][5])


# ------------------------------------------------------------------ outside
def tree(c, cx, cy, r, k=0):
    for yy in range(-9, 10):                          # soft oval shade on the grass
        hw = int(r * 1.05 * (1 - (yy / 9.5) ** 2) ** .5)
        c.sh(cx + 9 - hw, cy + r + 6 + yy, hw * 2, 1, 0.5)
    c.r(cx - 4, cy + r - 8, 9, 16, INK); c.r(cx - 3, cy + r - 8, 7, 15, R['wood'][2]); c.r(cx - 3, cy + r - 8, 2, 15, R['wood'][3])
    q = R['leaf']
    blobs = [(0, 0, 1.0), (-.55, .2, .6), (.55, .25, .6), (-.3, -.45, .6), (.35, -.4, .55)]
    for bx, by, s in blobs:
        c.disc(cx + bx * r, cy + by * r, r * s + 1, r * s * .9 + 1, INK)
    for bx, by, s in blobs:
        c.disc(cx + bx * r, cy + by * r, r * s, r * s * .9, q[2])
    for bx, by, s in blobs:
        c.disc(cx + bx * r - r * .1, cy + by * r - r * .14, r * s * .78, r * s * .66, q[3])
    for i in range(int(r * 3.2)):
        h = rng(cx, cy, i)
        a = (h % 628) / 100.0
        d = ((h >> 10) % 100) / 100.0 * r * .92
        x, y = cx + np.cos(a) * d, cy + np.sin(a) * d * .85
        lite = (x - cx) + (y - cy) * 1.3 < 0
        c.r(x, y, 3, 2, q[4] if lite else q[1]); c.r(x + 1, y - 1, 1, 1, q[5] if lite and h & 64 else (q[3] if lite else q[1]))


def grass(c, x0, y0, x1, y1):
    q = R['grass']
    c.r(x0, y0, x1 - x0, y1 - y0, q[2])
    for i in range((x1 - x0) * (y1 - y0) // 90):
        h = rng(i, x0, 5)
        x, y = x0 + h % (x1 - x0), y0 + (h >> 11) % (y1 - y0)
        k = (h >> 24) % 5
        if k < 3:
            c.px([(x, y), (x + 2, y), (x + 1, y + 1)], q[3])
        elif k == 3:
            c.px([(x, y), (x + 1, y - 1), (x + 2, y)], q[4])
        else:
            c.px([(x, y)], q[1])


def yard(c):
    grass(c, -OX, -OY, X0 - 6, H - OY)
    # paved path along the building and a play court
    p = R['stone']
    c.r(-60, -OY, 40, H, p[3])
    for y in range(-OY, H - OY, 20):
        c.r(-60, y, 40, 1, p[2]); c.r(-60 + (y // 20 % 2) * 20, y, 1, 20, p[2])
    c.r(-61, -OY, 1, H, R['grass'][0]); c.r(-20, -OY, 1, H, R['grass'][0])
    c.r(-200, 150, 118, 190, hx('#c8705c')); c.frame(-200, 150, 118, 190, R['paper'][5], 2); c.frame(-200, 196, 80, 98, R['paper'][5], 2)
    for y in (14, 124, 230, 338, 452, 560):           # hedge line under the windows
        c.disc(78, y + 8, 13, 15, INK); c.disc(78, y + 8, 12, 14, R['leaf'][2]); c.disc(75, y + 4, 8, 8, R['leaf'][3])
        c.px([(72, y), (76, y - 2), (74, y + 5), (80, y + 2)], R['leaf'][5])
    for i in range(26):
        h = rng(i, 91)
        x, y = 4 + h % 56, (h >> 9) % 560
        k = R[['coral', 'gold', 'plum'][i % 3]][4]
        c.px([(x, y), (x + 2, y), (x + 1, y - 1), (x + 1, y + 1)], k); c.px([(x + 1, y)], R['gold'][5])
    tree(c, 26, 92, 34); tree(c, 14, 300, 30); tree(c, 34, 420, 36); tree(c, -110, 60, 38); tree(c, -100, 430, 40); tree(c, -170, 560, 34); tree(c, 20, 590, 32)
    # bench
    c.sh(6, 214, 40, 8, .55)
    c.box(2, 196, 42, 9, 6, 'wood'); c.r(5, 211, 3, 6, INK); c.r(38, 211, 3, 6, INK)


def hall(c, style):
    x0 = X1 + 6
    c.r(x0, -OY, W - OX - x0, H, hx('#d6cdbd'))
    for y in range(-OY, H - OY, 32):
        for x in range(x0, W - OX, 32):
            k = ((x - x0) // 32 + y // 32) % 2
            q = hx('#dcd3c2') if k else hx('#cfc5b3')
            c.r(x, y, 32, 32, q); c.r(x, y, 32, 1, q * 1.04); c.r(x, y + 31, 32, 1, q * .95)
            for i in range(4):
                h = rng(x, y, i, 9)
                c.r(x + h % 31, y + (h >> 8) % 31, 1, 1, pick([R['teal'][3], R['coral'][3], R['stone'][1], R['paper'][5]], h))
    s = R['teal']
    c.r(x0 + 14, -OY, 6, H, s[2]); c.r(x0 + 14, -OY, 1, H, s[3]); c.r(x0 + 24, -OY, 2, H, R['gold'][3])
    # locker bank on the far side
    lx = x0 + 104
    c.sh(lx - 8, -OY, 8, H, .7)
    for i, y in enumerate(range(-OY, H - OY, 24)):
        q = R['teal'] if (i // 5) % 2 == 0 else R['navy']
        c.r(lx, y, 34, 24, INK); c.r(lx + 1, y + 1, 32, 22, q[3]); c.r(lx + 1, y + 1, 10, 22, q[2]); c.r(lx + 1, y + 1, 32, 1, q[4]); c.r(lx + 3, y + 9, 4, 5, q[1]); c.r(lx + 4, y + 10, 2, 2, R['metal'][5])
    c.r(lx + 34, -OY, W, H, hx('#2b2740'))
    for y in range(-OY, H - OY, 16):
        c.r(lx + 34, y, W, 1, hx('#332e4b'))


def beyond(c):
    """roof mass above the front wall is part of the wall picture; below the room: planter + paving"""
    y = Y1 + 10
    xe = X1 + 6
    for yy in range(y, H - OY, 14):
        for x in range(X0 - 6, X1 + 6, 28):
            o = 14 if ((yy - y) // 14) % 2 else 0
            q = R['stone'][2] * (1 + ((rng(x, yy) % 5) - 2) * .012)
            xa, w = max(X0 - 6, x + o - 28), 0
            w = min(xe, x + o) - xa if x < X1 - 22 else xe - xa
            c.r(xa, yy, w, 14, q); c.r(xa, yy, w, 1, q * 1.06); c.r(xa, yy + 13, w, 1, q * .88); c.r(xa + w - 1, yy, 1, 14, q * .88)
    c.grad(X0 - 6, y, X1 - X0 + 12, 26, .75, .15)


def stage(style):
    c = C(W, H, OX, OY)
    yard(c); hall(c, style); beyond(c)
    (floor_us if style == 'us' else floor_kr)(c)
    wall_front(c, style)
    base = c.a.copy()
    windows_left(c, style)
    s = c._s(X1 - T, Y0 + T, T, Y1 - Y0 - 2 * T)
    right_wall_floor = base[s].copy()
    keep = c.a.copy()
    right_wall_draw(c, style, s, right_wall_floor)
    back_wall(c, style)
    if style == 'us':
        door(c, X0 + T, 38, 71)
        for i, (x, k) in enumerate(((3, 0), (4, 3), (6, 1), (7, 5), (16, 2), (17, 4), (18, 1))):
            poster(c, X0 + x * T + 4, 52 + (i % 2) * 2, k)
        board_us(c)
    else:
        door(c, X0 + T, 38, 71, 'sage')
        for i, (x, k) in enumerate(((3, 1), (4, 3), (18, 5), (19, 0))):
            poster(c, X0 + x * T + 4, 52, k)
        board_kr(c)
    clock(c, X0 + 20 * T + 16, 62)
    # coat hooks between clock and corner
    c.r(X0 + 21 * T + 2, 66, 56, 4, INK); c.r(X0 + 21 * T + 3, 67, 54, 2, R['oak'][3])
    for i, q in enumerate(('coral', 'navy', 'gold')):
        x = X0 + 21 * T + 6 + i * 17
        c.r(x, 70, 13, 26, INK); c.r(x + 1, 71, 11, 24, R[q][2]); c.r(x + 1, 71, 4, 24, R[q][3]); c.r(x + 6, 74, 1, 21, R[q][1])
    # ambient occlusion where walls meet the floor
    c.grad(X0 + T, Y0 + T, X1 - X0 - 2 * T, 16, .42, 0)
    c.grad(X0 + T, Y0 + T, 10, Y1 - Y0 - 2 * T, .30, 0, False)
    c.grad(X1 - T - 10, Y0 + T, 10, Y1 - Y0 - 2 * T, 0, .22, False)
    c.grad(X0 + T, Y1 - T - 9, X1 - X0 - 2 * T, 9, 0, .28)
    c.grad(X1 + 6, -OY, 12, H, .4, 0, False)
    c.save('stage/room_%s.png' % style)


def right_wall_draw(c, style, s, floor):
    right_wall(c, style)
    m = (c.a[s] == 0).all(-1)
    c.a[s][m] = 0
    a = c.a[s]
    a[m] = floor[m]
    c.a[s] = a


if __name__ == '__main__':
    stage('us'); stage('kr')
