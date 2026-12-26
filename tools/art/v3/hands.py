"""Hands-on activity bits: the move-row icon, the stick of chalk and the talking piece. 2 px per texel."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint import C, RAMP as R, INK, hx   # noqa: E402


def icon():                                                     # 16 px, like the other move icons
    c = C(16, 16, clear=True); n = hx('#31437a')
    for x, y, w in ((1, 2, 13), (1, 8, 6), (8, 8, 6)):
        c.r(x, y, w, 5, n); c.r(x + 1, y + 1, w - 2, 3, hx('#fdf8ea'))
    c.r(2, 3, 5, 3, n)
    c.save('ui/move_pieces.png')


def chalk():
    c = C(26, 26, clear=True); w = R['paper']
    for i in range(15):                                          # a stick lying at a slant
        c.r(4 + i, 19 - i, 6, 6, INK)
    for i in range(15):
        c.r(5 + i, 20 - i, 4, 4, w[3] if i > 1 else w[1])
    for i in range(15):
        c.r(5 + i, 20 - i, 2, 1, w[5])
    c.save('ui/chalk.png')


def marker():                                                    # the same, for the US whiteboard
    c = C(26, 26, clear=True); w = R['paper']; n = [hx('#22305c'), hx('#31437a'), hx('#5f76b8')]
    for i in range(15):
        c.r(4 + i, 19 - i, 6, 6, INK)
    for i in range(15):
        c.r(5 + i, 20 - i, 4, 4, n[1] if i < 3 or i > 8 else w[4])
        c.r(5 + i, 20 - i, 2, 1, n[2] if i < 3 or i > 8 else w[5])
    c.save('ui/marker.png')


def eraser():                                                    # felt block, for both kinds of board
    c = C(26, 26, clear=True); o = R['oak']; w = R['paper']
    c.r(3, 7, 20, 13, INK); c.r(4, 8, 18, 5, o[3]); c.r(4, 8, 18, 1, o[4]); c.r(4, 13, 18, 6, w[3])
    for x in range(5, 22, 3):
        c.r(x, 14, 1, 5, w[1])
    c.save('ui/eraser.png')


def token():                                                     # a round wooden talking piece
    c = C(28, 28, clear=True); o = R['oak']
    for y in range(28):
        for x in range(28):
            d = ((x - 13.5) ** 2 + (y - 12.5) ** 2) ** .5
            if ((x - 13.5) ** 2 + (y - 15) ** 2) ** .5 < 12.6:
                c.r(x, y, 1, 1, INK)
            if ((x - 13.5) ** 2 + (y - 14.5) ** 2) ** .5 < 11.4:
                c.r(x, y, 1, 1, o[1])
            if d < 11.4:
                c.r(x, y, 1, 1, o[4] if d < 9.4 else o[3])
    c.r(7, 7, 14, 9, INK); c.r(8, 8, 12, 7, R['paper'][4]); c.r(10, 16, 4, 2, INK); c.r(10, 15, 3, 2, R['paper'][4])
    for x in (10, 13, 16):
        c.r(x, 11, 2, 2, INK)
    c.save('ui/talking_piece.png')


if __name__ == '__main__':
    icon(); chalk(); marker(); eraser(); token()
