"""The real-classroom mode: the room seen from the board, one plain desk, and the things on your tray.
Room at 2 px per texel; desks at 2.5 like the people. Design (0, 0) of the 480-wide page is at x 120."""
import os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint import C, RAMP as R, INK, hx, rng, OUT   # noqa: E402

F = 62                                                     # back wall meets floor
P = R['paper']


def window(c, x, y, w, h):
    c.r(x - 2, y - 2, w + 4, h + 5, INK); c.r(x - 1, y - 1, w + 2, h + 2, R['cream'][4])
    c.r(x, y, w, h, INK); c.r(x + 1, y + 1, w - 2, h - 2, R['sky'][4])
    c.r(x + 1, y + h - 13, w - 2, 12, R['leaf'][3])
    for i in range(0, w - 2, 5):
        c.r(x + 1 + i, y + h - 15 - rng(x, i) % 4, 4, 5, R['leaf'][3 + rng(i, x) % 2])
    c.r(x + 7, y + 6, 14, 3, R['sky'][5]); c.r(x + 10, y + 4, 8, 3, R['sky'][5])
    c.r(x + w // 2 - 1, y, 2, h, INK); c.r(x + w // 2 - 1, y + 1, 1, h - 2, R['cream'][4])
    c.r(x - 3, y + h + 1, w + 6, 3, INK); c.r(x - 2, y + h + 1, w + 4, 2, R['cream'][5])


def room(style):
    c = C(720, 215, ox=120)
    us = style == 'us'
    c.r(-120, 0, 720, F, hx('#efe2c6') if us else hx('#eee6d6'))
    q = R['sage' if us else 'oak']
    c.r(-120, F - 17, 720, 12, q[3]); c.r(-120, F - 19, 720, 3, INK); c.r(-120, F - 18, 720, 1, P[4])
    for x in range(-120, 600, 13):
        c.r(x, F - 15, 1, 10, q[2]); c.r(x + 1, F - 15, 1, 10, q[4])
    c.r(-120, F - 5, 720, 5, INK); c.r(-120, F - 4, 720, 3, R['stone'][3])
    for x in (-96, -12, 72, 288, 372, 456, 540):
        window(c, x, 6, 56, 33)
    # the back board with the class's work on it
    c.r(143, 18, 128, 27, INK); c.r(144, 19, 126, 25, R['wood'][3]); c.r(146, 21, 122, 21, hx('#c79a62'))
    for i, k in enumerate(('coral', 'gold', 'teal', 'plum', 'leaf', 'sky')):
        x = 150 + i * 20
        c.r(x, 23 + i % 2, 15, 16, P[3]); c.r(x, 23 + i % 2, 15, 15, P[5])
        if i % 3 == 0:
            for j in range(4): c.r(x + 2, 26 + j * 3, 3 + 2 * j, 2, R[k][3])
        elif i % 3 == 1:
            c.r(x + 3, 26, 9, 9, R[k][3]); c.r(x + 7, 26, 5, 9, R[k][5])
        else:
            c.r(x + 2, 27, 11, 3, R[k][3]); c.r(x + 2, 32, 5, 3, R[k][4])
        c.r(x + 7, 22 + i % 2, 2, 2, R['coral'][3])
    a, b = (hx('#e0d4be'), hx('#d6c9b0')) if us else (hx('#dcb27d'), hx('#d3a870'))
    y, i = F, 0
    for h in (13, 15, 17, 20, 23, 27, 31, 36):
        for x in range(-120, 600, 30):
            col = a if (x // 30 + i) % 2 else b
            c.r(x, y, 30, h, col); c.r(x, y, 30, 1, col * 1.04); c.r(x, y + h - 1, 30, 1, col * .95)
            for j in range(3):
                g = rng(x, i, j, 9)
                c.r(x + 2 + g % 25, y + 2 + (g >> 6) % (h - 4), 2, 1, col * (.93 if g & 1 else 1.05))
        y += h; i += 1
    yy, xx = np.mgrid[0:215, 0:720]                         # morning light through the windows
    for x in (-96, -12, 72, 288, 372, 456):
        x0 = x + 120 + (yy - F) * .55
        m = (yy > F + 4) & (yy < F + 74) & (xx > x0) & (xx < x0 + 50)
        c.a[m] = np.minimum(255, c.a[m] * 1.06 + 5)
    c.grad(-120, F, 720, 8, .30, 0)
    c.save('stage/realclass_%s.png' % style)


def plain_desk(style):
    im = np.array(Image.open(os.path.join(OUT, 'props', 'desk_%s_0.png' % style)).convert('RGBA'))
    top = im[8, 4].copy()
    im[4:14, 6:29] = top
    Image.fromarray(im).save(os.path.join(OUT, 'props', 'desk_%s_plain.png' % style))


def tools():
    w, g = R['wood'], R['gold']
    c = C(30, 24, clear=True)                               # a worksheet, first step on top
    c.r(4, 1, 21, 22, INK); c.r(5, 2, 19, 20, P[4]); c.r(7, 5, 15, 5, INK)
    for i in range(4): c.r(8 + i * 3 + (i > 1), 6, 3, 3, R['teal'][3] if i == 0 else P[5])
    for y in (13, 16, 19): c.r(7, y, 14 - (y % 5), 1, P[1])
    c.save('ui/rc_paper.png')
    c = C(30, 24, clear=True)                               # a desk on the move
    c.r(3, 6, 20, 11, INK); c.r(4, 7, 18, 6, w[4]); c.r(4, 7, 18, 1, w[5]); c.r(4, 13, 18, 3, w[2])
    c.r(5, 17, 3, 5, INK); c.r(18, 17, 3, 5, INK)
    c.r(21, 2, 6, 2, R['coral'][3]); c.r(25, 0, 2, 6, R['coral'][3]); c.r(27, 1, 2, 4, R['coral'][3]); c.r(28, 2, 2, 2, R['coral'][3])
    c.save('ui/rc_seat.png')
    c = C(30, 24, clear=True)                               # a stack of sheets to hand out
    for i in range(5):
        c.r(4 + i % 2, 16 - i * 3, 21, 6, INK); c.r(5 + i % 2, 17 - i * 3, 19, 4, P[4 if i % 2 else 3])
    c.r(8, 6, 12, 1, P[1]); c.r(8, 8, 8, 1, P[1])
    c.save('ui/rc_job.png')
    c = C(30, 24, clear=True)                               # what you say: a speech bubble
    c.r(3, 3, 24, 14, INK); c.r(4, 4, 22, 12, P[4]); c.r(8, 17, 6, 3, INK); c.r(9, 16, 4, 3, P[4]); c.r(8, 20, 2, 2, INK)
    c.r(7, 7, 15, 2, R['navy'][2]); c.r(7, 11, 10, 2, R['navy'][2])
    c.save('ui/rc_say.png')
    c = C(30, 24, clear=True)                               # a good moment, spotted: an eye and a small spark
    c.r(4, 9, 18, 9, INK); c.r(6, 8, 14, 11, INK); c.r(5, 10, 16, 7, P[5]); c.r(7, 9, 12, 9, P[5])
    c.r(10, 10, 6, 7, R['teal'][2]); c.r(12, 12, 3, 3, INK); c.r(11, 11, 1, 1, P[5])
    for x, y, a, b in ((24, 1, 2, 8), (21, 4, 8, 2)): c.r(x, y, a, b, g[3])
    c.save('ui/rc_name.png')


def opening():
    w, g = R['wood'], R['gold']
    c = C(30, 24, clear=True)                               # an open door, and a card held out
    c.r(3, 1, 16, 22, INK); c.r(4, 2, 14, 20, w[3]); c.r(7, 4, 11, 18, INK); c.r(8, 5, 9, 17, R['sky'][4])
    c.r(16, 11, 12, 9, INK); c.r(17, 12, 10, 7, P[5]); c.r(18, 14, 6, 1, R['navy'][2]); c.r(18, 16, 4, 1, R['navy'][2])
    c.save('ui/rc_door.png')
    c = C(30, 24, clear=True)                               # a raised hand
    skin, sh = hx('#f0c39a'), hx('#d99a6c')
    for x, y, h in ((9, 4, 11), (12, 2, 13), (15, 3, 12), (18, 6, 9)):
        c.r(x - 1, y - 1, 5, h + 2, INK)
    c.r(8, 11, 14, 9, INK); c.r(5, 10, 5, 6, INK)
    for x, y, h in ((9, 4, 11), (12, 2, 13), (15, 3, 12), (18, 6, 9)):
        c.r(x, y, 2, h, skin)
    c.r(9, 12, 11, 7, skin); c.r(6, 11, 4, 4, skin); c.r(9, 18, 11, 1, sh)
    c.r(9, 19, 12, 5, INK); c.r(10, 20, 10, 4, hx('#c98a48'))
    c.save('ui/rc_signal.png')


def question():
    """The four things on the ledge when nobody answers."""
    w, g = R['wood'], R['gold']
    skin = hx('#f0c39a')
    c = C(30, 24, clear=True)                               # a sandglass
    c.r(7, 1, 16, 4, INK); c.r(8, 2, 14, 2, w[4]); c.r(7, 19, 16, 4, INK); c.r(8, 20, 14, 2, w[4])
    for i in range(7):
        k = max(1, 6 - i)
        c.r(15 - k - 1, 5 + i, 2 * k + 2, 1, INK); c.r(15 - k, 5 + i, 2 * k, 1, P[5])
        c.r(15 - k - 1, 18 - i, 2 * k + 2, 1, INK); c.r(15 - k, 18 - i, 2 * k, 1, P[5])
    for i in range(3, 7): k = max(1, 6 - i); c.r(15 - k, 5 + i, 2 * k, 1, g[3])
    c.r(14, 12, 2, 4, g[3]); c.r(11, 16, 8, 1, g[3]); c.r(10, 17, 10, 2, g[3])
    c.save('ui/rc_wait.png')
    c = C(30, 24, clear=True)                               # two speech bubbles, one to the other
    c.r(1, 2, 16, 11, INK); c.r(2, 3, 14, 9, P[5]); c.r(4, 13, 4, 3, INK); c.r(5, 12, 2, 3, P[5])
    c.r(4, 5, 9, 2, R['navy'][2]); c.r(4, 8, 6, 2, R['navy'][2])
    c.r(12, 10, 17, 10, INK); c.r(13, 11, 15, 8, R['teal'][4]); c.r(22, 20, 4, 3, INK); c.r(23, 19, 2, 3, R['teal'][4])
    c.r(15, 13, 10, 2, P[5]); c.r(15, 16, 7, 1, P[5])
    c.save('ui/rc_talk.png')
    c = C(30, 24, clear=True)                               # a folded note, passed quietly
    c.r(5, 3, 20, 15, INK); c.r(6, 4, 18, 13, P[5]); c.r(6, 4, 18, 1, P[3])
    for i in range(9): c.r(6 + i, 5 + i // 2, 1, 1, P[1]); c.r(23 - i, 5 + i // 2, 1, 1, P[1])
    c.r(9, 11, 12, 2, R['navy'][2]); c.r(9, 14, 7, 1, R['navy'][2])
    c.r(2, 15, 10, 7, INK); c.r(3, 16, 8, 5, skin); c.r(1, 18, 4, 5, INK); c.r(1, 19, 3, 4, hx('#c98a48'))
    c.save('ui/rc_ahead.png')
    c = C(30, 24, clear=True)                               # one hand up, and a question to the room
    for x, y, h in ((3, 7, 9), (6, 5, 11), (9, 6, 10), (12, 8, 8)):
        c.r(x - 1, y - 1, 4, h + 2, INK)
    c.r(2, 13, 13, 7, INK)
    for x, y, h in ((3, 7, 9), (6, 5, 11), (9, 6, 10), (12, 8, 8)): c.r(x, y, 2, h, skin)
    c.r(3, 14, 11, 5, skin); c.r(4, 19, 10, 5, INK); c.r(5, 20, 8, 4, R['coral'][3])
    q = R['coral'][2]
    c.r(18, 3, 9, 3, q); c.r(25, 5, 3, 5, q); c.r(21, 9, 5, 3, q); c.r(21, 11, 3, 3, q); c.r(21, 16, 3, 3, q)
    c.save('ui/rc_anyone.png')


def looking_down():
    """Eyes on the page, for this room only: a lowered lid with the pupil still showing under it.
    The shared sheets close the eyes in frames 5 and 7, which at this size looks like sleep."""
    os.makedirs(os.path.join(OUT, 'realclass'), exist_ok=True)
    for pid in ('priya_quiet', 'deshawn_offtask', 'jordan_skeptic', 'noah_g5_fractions', 'talia_dominator', 'marcus_volatile', 'meilin_anxious', 'diego_ell'):
        a = np.array(Image.open(os.path.join(OUT, 'cast', pid + '_seat.png')).convert('RGBA')).astype(int)
        f = [a[:, i * 40:(i + 1) * 40] for i in range(10)]
        eye = (np.abs(f[0] - f[6]).sum(2) > 0)                    # frame 6 is frame 0 with the lids down
        ys = np.where(eye.any(1))[0]; y1 = ys.max()
        out = np.zeros((64, 80, 4), np.uint8)
        for k, i in enumerate((5, 7)):
            head = f[6][ys.min() - 6:y1 + 1]                       # how far the head has dropped in this frame
            dy = min(range(0, 8), key=lambda d: np.abs(f[i][ys.min() - 6 + d:y1 + 1 + d] - head).sum())
            g = f[i].copy()
            for off in (0, 20):                                    # one eye, then the other
                xs = np.where(eye[:, off:off + 20].any(0))[0]
                if len(xs) == 0: continue
                x0, x1 = xs.min() + off, xs.max() + off
                for x in range(x0, x1 + 1):                        # the lower part of the open eye, under a lid line
                    g[y1 - 2 + dy, x] = (34, 26, 44, 255)
                    for y in (y1 - 1, y1):
                        g[y + dy, x] = f[0][y, x]
            out[:, k * 40:(k + 1) * 40] = g
        Image.fromarray(out).save(os.path.join(OUT, 'realclass', pid + '_down.png'))


if __name__ == '__main__':
    for s in ('us', 'kr'):
        room(s); plain_desk(s)
    tools(); opening(); question(); looking_down()
