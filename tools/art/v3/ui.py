"""Game interface frames (v3): a small chalkboard in an oak frame, a paper card, chunky buttons,
meter troughs and HUD icons. Nine-slice, drawn at 1 texel = 1 design px like the stage."""
from paint import C, RAMP as R, INK, hx, rng

SL = [hx(x) for x in '#14231f #1d342e #26443b #31574b #47705f #6e9682'.split()]
O, P = R['wood'], R['paper']


def rounded(c, x, y, w, h, col, r=3):
    c.r(x + r, y, w - 2 * r, h, col); c.r(x, y + r, w, h - 2 * r, col)
    if r > 1:
        c.r(x + 1, y + 1, w - 2, h - 2, col)
    if r > 2:
        c.r(x + 1, y + 1, 1, 1, col)


def board():
    n = 64
    c = C(n, n, clear=True)
    rounded(c, 0, 0, n, n, INK, 2)
    c.r(2, 1, n - 4, n - 3, O[2]); c.r(1, 2, n - 2, n - 4, O[2])
    c.r(2, 1, n - 4, 2, O[4]); c.r(1, 2, 2, n - 5, O[3]); c.r(2, n - 5, n - 4, 3, O[1]); c.r(n - 4, 3, 3, n - 6, O[1])
    c.r(6, 6, n - 12, n - 12, INK); c.r(7, 7, n - 14, n - 14, SL[2]); c.r(7, 7, n - 14, 2, SL[1]); c.r(7, 7, 2, n - 14, SL[1])
    for x, y in ((3, 3), (n - 5, 3), (3, n - 5), (n - 5, n - 5)):
        c.r(x, y, 2, 2, R['gold'][4]); c.r(x + 1, y + 1, 1, 1, R['gold'][1])
    c.save('ui/frame_board.png')


def paper():
    n = 48
    c = C(n, n, clear=True)
    rounded(c, 0, 0, n, n, INK, 2)
    rounded(c, 1, 1, n - 2, n - 4, P[4], 1); c.r(2, n - 5, n - 4, 3, P[1]); c.r(2, 1, n - 4, 1, P[5]); c.r(1, 2, 1, n - 7, P[5]); c.r(n - 2, 2, 1, n - 7, P[2])
    c.save('ui/frame_paper.png')


def plate():
    """slim HUD plate: dark slate, no wood, so the top band stays light"""
    n = 32
    c = C(n, n, clear=True)
    rounded(c, 0, 0, n, n, INK, 3); rounded(c, 1, 1, n - 2, n - 2, SL[3], 2); rounded(c, 2, 2, n - 4, n - 4, SL[1], 2); c.r(4, 1, n - 8, 1, SL[5]); c.r(4, n - 3, n - 8, 1, SL[2])
    c.save('ui/frame_plate.png')


def dialogue():
    """Speech frame: cream page, coral rule, ink line."""
    n = 64
    c = C(n, n, clear=True)
    rounded(c, 0, 0, n, n, INK, 4); rounded(c, 1, 1, n - 2, n - 2, R['teal'][2], 3); rounded(c, 2, 2, n - 4, n - 4, R['teal'][3], 3); rounded(c, 4, 4, n - 8, n - 8, INK, 2)
    rounded(c, 5, 5, n - 10, n - 10, P[4], 2); c.r(7, 5, n - 14, 1, P[5]); c.r(7, n - 7, n - 14, 2, P[2])
    c.r(4, 1, n - 8, 1, R['teal'][4]); c.r(4, n - 3, n - 8, 1, R['teal'][1])
    c.save('ui/frame_dialogue.png')


def btn(name, face, lip, top, dy=0, line=INK):
    n = 40
    c = C(n, n, clear=True)
    rounded(c, 0, dy, n, n - dy, line, 3)
    h = n - dy
    rounded(c, 1, dy + 1, n - 2, h - 2, lip, 2)
    rounded(c, 1, dy + 1, n - 2, h - (6 if dy == 0 else 4), face, 2)
    c.r(4, dy + 1, n - 8, 1, top); c.r(3, dy + 2, n - 6, 1, top)
    c.save('ui/%s.png' % name)


def focus():
    n = 40
    c = C(n, n, clear=True)
    g = R['gold']
    rounded(c, 0, 0, n, n, INK, 3); rounded(c, 1, 1, n - 2, n - 2, g[4], 2); rounded(c, 5, 5, n - 10, n - 10, INK, 1)
    c.r(4, 1, n - 8, 1, g[5])
    c.al[6:n - 6, 6:n - 6] = 0
    c.save('ui/button_focus.png')


def trough():
    c = C(24, 14, clear=True)
    rounded(c, 0, 0, 24, 14, INK, 2); c.r(2, 2, 20, 10, SL[0]); c.r(2, 2, 20, 2, hx('#0c1613'))
    c.save('ui/trough.png')


if __name__ == '__main__':
    board(); paper(); plate(); dialogue(); trough(); focus()
    G, T, K = R['gold'], R['teal'], R['coral']
    btn('button_normal', P[4], P[1], P[5]); btn('button_hover', G[5], G[2], hx('#fffbe6')); btn('button_pressed', G[4], G[1], G[5], 3)
    btn('button_disabled', hx('#b9b3aa'), hx('#8d8780'), hx('#c9c4bb'))
    btn('button_board_normal', SL[3], SL[0], SL[5]); btn('button_board_hover', T[2], T[0], T[4]); btn('button_board_pressed', SL[2], SL[0], SL[4], 3)
    btn('button_board_disabled', hx('#2a3835'), hx('#1a2422'), hx('#3a4a46'))
    btn('button_primary_normal', hx('#c23a31'), hx('#7d2229'), hx('#f08a72')); btn('button_primary_hover', hx('#d0443a'), hx('#8a2830'), hx('#ffb09a')); btn('button_primary_pressed', hx('#a92f2c'), hx('#5f1a20'), hx('#c23a31'), 3); btn('button_primary_disabled', hx('#a99a94'), hx('#7d706c'), hx('#bcaea8'))
