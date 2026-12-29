"""The hub's menus as things a teacher owns: a notebook, a locker, a corkboard, a trophy case, a
wall switch panel, a staff ID and the little tags that open them. 2 px per texel."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from paint import C, RAMP as R, INK, hx, rng   # noqa: E402

P, O, M = R['paper'], R['oak'], R['metal']


def notebook():
    c = C(430, 250, clear=True)
    n = R['navy']
    for i, k in enumerate(('coral', 'gold', 'teal', 'plum')):             # index tabs
        c.r(416, 26 + i * 34, 14, 26, INK); c.r(416, 27 + i * 34, 13, 24, R[k][3]); c.r(416, 27 + i * 34, 13, 2, R[k][5])
    c.r(0, 4, 420, 246, INK); c.r(1, 5, 418, 244, n[2]); c.r(1, 5, 418, 2, n[4]); c.r(1, 245, 418, 4, n[1])
    for x0 in (7, 214):
        c.r(x0, 9, 200, 234, INK); c.r(x0 + 1, 10, 198, 231, P[4])
        c.r(x0 + 1, 238, 198, 1, P[2]); c.r(x0 + 1, 240, 198, 1, P[1])
        for y in range(34, 236, 12):
            c.r(x0 + 6, y, 188, 1, hx('#eadfca'))
        c.r(x0 + (1 if x0 > 100 else 187), 10, 12, 228, hx('#efe3cd'))
    c.r(24, 10, 1, 228, hx('#efb9a6'))
    for y in range(20, 236, 14):                                          # the spiral
        c.r(200, y, 21, 5, INK); c.r(201, y + 1, 19, 2, M[4]); c.r(201, y + 3, 19, 1, M[1]); c.r(198, y, 3, 5, INK); c.r(220, y, 3, 5, INK)
    c.r(176, 0, 9, 40, INK); c.r(177, 0, 7, 38, R['coral'][3]); c.r(177, 0, 2, 38, R['coral'][5])
    c.save('ui/obj_notebook.png')


def locker():
    c = C(420, 258, clear=True)
    b = R['teal']
    c.r(64, 0, 356, 258, INK); c.r(65, 1, 354, 256, b[2]); c.r(65, 1, 354, 3, b[4]); c.r(65, 1, 3, 256, b[3]); c.r(415, 1, 4, 256, b[1])
    c.r(70, 28, 344, 186, INK); c.r(71, 29, 342, 184, hx('#26323f'))
    for x in (242,):
        c.r(x - 2, 28, 4, 186, INK); c.r(x - 1, 29, 2, 184, b[2])
    for i in range(4):                                                    # shelves
        y = 29 + i * 46
        c.r(71, y, 342, 5, hx('#1a242f')); c.r(71, y + 41, 342, 5, INK); c.r(71, y + 41, 342, 3, M[2]); c.r(71, y + 41, 342, 1, M[4])
        c.r(241, y, 3, 46, INK); c.r(242, y, 1, 46, b[3])
    for i in range(6):
        c.r(360, 8 + i * 3, 46, 1, b[1])
    # the open door, with what teachers keep on the inside of one
    c.r(0, 6, 66, 246, INK); c.r(1, 7, 63, 244, b[3]); c.r(1, 7, 63, 2, b[5]); c.r(4, 11, 57, 236, b[2]); c.r(60, 7, 4, 244, b[1])
    for i in range(5):
        c.r(16, 16 + i * 4, 32, 1, b[0])
    c.r(10, 44, 44, 34, INK); c.r(11, 45, 42, 32, P[5]); c.r(13, 47, 38, 24, R['sky'][3]); c.r(13, 62, 38, 9, R['leaf'][3])
    for i, k in enumerate(('coral', 'gold', 'plum', 'teal')):
        c.disc(18 + i * 9, 58, 3, 3, hx(('#8a5a36', '#e9b98a', '#5f3a26', '#c98f5c')[i])); c.r(15 + i * 9, 61, 7, 8, R[k][3])
    c.r(29, 41, 5, 5, R['coral'][3])
    c.r(12, 90, 38, 46, INK); c.r(13, 91, 36, 44, R['gold'][5])
    for i in range(6):
        c.r(17, 97 + i * 6, 26 - (i * 7) % 11, 1, R['gold'][1])
    c.r(28, 87, 6, 5, R['teal'][4])
    c.r(14, 148, 34, 40, INK); c.r(15, 149, 32, 38, M[4]); c.r(17, 151, 28, 34, R['sky'][4])
    for i in range(12):
        c.r(20 + i, 180 - i * 2, 3, 2, R['sky'][5])
    c.disc(22, 206, 6, 6, R['coral'][3]); c.disc(40, 210, 5, 5, R['gold'][3]); c.r(6, 118, 4, 18, INK); c.r(7, 119, 2, 16, M[4])
    c.save('ui/obj_locker.png')


def cork():
    c = C(430, 254, clear=True)
    c.r(0, 0, 430, 254, INK); c.r(1, 1, 428, 252, O[3]); c.r(1, 1, 428, 2, O[5]); c.r(1, 249, 428, 4, O[1]); c.r(8, 8, 414, 238, INK)
    k = hx('#c99a62')
    c.r(9, 9, 412, 236, k); c.r(9, 9, 412, 3, k * .80); c.r(9, 9, 3, 236, k * .86)
    for i in range(2600):
        g = rng(i, 11)
        c.r(12 + g % 407, 12 + (g >> 10) % 231, 1 + g % 2, 1, k * (.88 if i % 3 else 1.10))
    for i, (x, y, q) in enumerate(((404, 22, 'teal'), (16, 236, 'coral'), (412, 236, 'gold'))):
        c.disc(x, y, 3, 3, INK); c.disc(x, y, 2, 2, R[q][3])
    c.save('ui/obj_cork.png')


def case():
    c = C(330, 250, clear=True)
    w = R['wood']
    c.r(0, 4, 330, 18, INK); c.r(1, 5, 328, 16, w[3]); c.r(1, 5, 328, 2, w[5]); c.r(1, 18, 328, 3, w[1])
    c.r(8, 20, 314, 230, INK); c.r(9, 21, 312, 228, w[2]); c.r(9, 21, 3, 228, w[4]); c.r(317, 21, 4, 228, w[1])
    c.r(15, 26, 300, 218, INK)
    for y in range(27, 243):
        c.r(16, y, 298, 1, hx('#1d2b45') * (1 - (y - 27) / 520) + hx('#3b4f74') * ((y - 27) / 520))
    for x in (60, 165, 270):                                              # case lights
        c.r(x - 9, 27, 18, 3, R['gold'][5])
        for y in range(30, 90):
            s = c._s(x - 9 - (y - 30) // 3, y, 18 + (y - 30) // 3 * 2, 1)
            c.a[s] = c.a[s] * .88 + hx('#fff1bd') * .12 * (1 - (y - 30) / 60)
    for y in (100, 146, 192):
        c.r(16, y, 298, 4, INK); c.r(16, y, 298, 2, hx('#a9c3e6')); c.r(16, y, 298, 1, hx('#e6f2fb'))
    g = R['gold']                                                         # a cup on top at each end
    for x in (286,):
        c.r(x - 9, 32, 18, 13, INK); c.r(x - 8, 33, 16, 11, g[3]); c.r(x - 8, 33, 5, 11, g[5]); c.r(x + 4, 33, 4, 11, g[2])
        c.r(x - 13, 34, 4, 7, INK); c.r(x + 9, 34, 4, 7, INK); c.r(x - 2, 45, 4, 6, INK); c.r(x - 1, 45, 2, 6, g[3]); c.r(x - 7, 51, 14, 5, INK); c.r(x - 6, 52, 12, 3, w[3])
    c.save('ui/obj_case.png')


def shelf():
    """What stands on the cabinet's shelves: the class bell, an hourglass and a framed class photo."""
    g, w = R['gold'], R['wood']
    c = C(42, 38, clear=True)                                             # steady presence: the desk bell
    c.r(6, 31, 30, 7, INK); c.r(7, 32, 28, 5, w[3]); c.r(7, 32, 28, 1, w[5]); c.r(7, 36, 28, 1, w[1])
    for i, (x, n) in enumerate(((17, 8), (13, 16), (11, 20), (9, 24), (8, 26), (7, 28), (7, 28))):
        y = 10 + i * 3
        c.r(x - 1, y - 1, n + 2, 5, INK)
    for i, (x, n) in enumerate(((17, 8), (13, 16), (11, 20), (9, 24), (8, 26), (7, 28), (7, 28))):
        y = 10 + i * 3
        c.r(x, y, n, 3, g[3]); c.r(x + 2, y, max(2, n // 5), 3, g[5]); c.r(x + n - n // 4, y, n // 4, 3, g[2])
    c.r(18, 4, 6, 6, INK); c.r(19, 5, 4, 4, g[4]); c.r(6, 28, 30, 3, INK); c.r(7, 28, 28, 2, g[2])
    c.save('ui/shelf_steady_presence.png')
    c = C(42, 38, clear=True)                                             # wait mastery: the hourglass
    for y in (0, 32):
        c.r(8, y, 26, 6, INK); c.r(9, y + 1, 24, 4, w[3]); c.r(9, y + 1, 24, 1, w[5])
    for x in (10, 30):
        c.r(x - 1, 5, 4, 28, INK); c.r(x, 6, 2, 26, w[4])
    for i in range(26):
        n = 14 - int(12 * (1 - abs(i - 12.5) / 12.5))
        x = 21 - n // 2
        c.r(x - 1, 6 + i, n + 2, 1, INK); c.r(x, 6 + i, n, 1, hx('#cfe6ee'))
        if 5 <= i < 12 or i >= 19:
            c.r(x + 1, 6 + i, max(1, n - 2), 1, g[4])
    c.r(20, 18, 2, 10, g[4]); c.r(16, 8, 1, 5, hx('#ffffff')); c.r(16, 25, 1, 5, hx('#ffffff'))
    c.save('ui/shelf_wait_mastery.png')
    c = C(42, 38, clear=True)                                             # relationship sense: the class photo
    c.r(1, 3, 40, 33, INK); c.r(2, 4, 38, 31, g[3]); c.r(2, 4, 38, 1, g[5]); c.r(2, 34, 38, 1, g[1]); c.r(5, 7, 32, 25, INK)
    c.r(6, 8, 30, 23, R['sky'][4]); c.r(6, 22, 30, 9, R['leaf'][3])
    kids = (('#e9b98a', '#5f3a26', 'coral'), ('#8a5a36', '#241a18', 'teal'), ('#f0c79c', '#a8672e', 'gold'), ('#c98f5c', '#1f1a20', 'plum'))
    for i, (skin, hair, top) in enumerate(kids):
        x = 7 + i * 7; y = 15 + (i % 2) * 2
        c.r(x, y - 3, 7, 6, hx(hair)); c.r(x + 1, y, 5, 5, hx(skin)); c.r(x + 2, y + 2, 1, 1, INK); c.r(x + 4, y + 2, 1, 1, INK); c.r(x, y + 5, 7, 31 - y - 5, R[top][3])
    c.r(8, 36, 6, 2, INK); c.r(28, 36, 6, 2, INK)
    c.save('ui/shelf_relationship_sense.png')


def panel():
    c = C(372, 240, clear=True)
    b = R['stone']
    c.r(2, 0, 368, 240, INK); c.r(0, 2, 372, 236, INK); c.r(2, 2, 368, 235, b[3]); c.r(2, 2, 368, 2, b[5]); c.r(2, 233, 368, 4, b[1])
    c.r(8, 8, 356, 222, b[2]); c.r(9, 9, 354, 220, b[4]); c.r(9, 9, 354, 1, b[2])
    for x, y in ((5, 5), (364, 5), (5, 231), (364, 231)):
        c.r(x, y, 4, 4, INK); c.r(x, y, 3, 3, M[4]); c.r(x, y + 1, 3, 1, M[1])
    for yy in range(6):                                                   # the intercom
        for xx in range(13):
            c.r(296 + xx * 5, 14 + yy * 5, 2, 2, b[0])
    c.r(284, 14, 6, 6, INK); c.r(285, 15, 4, 4, R['leaf'][4])
    c.save('ui/obj_panel.png')
    for on in (True, False):
        s = C(26, 16, clear=True)
        s.r(0, 0, 26, 16, INK); s.r(1, 1, 24, 14, R['leaf'][3] if on else M[1])
        x = 13 if on else 1
        s.r(x, 1, 12, 14, INK); s.r(x + (1 if on else 0), 1, 11, 13, P[4]); s.r(x + (1 if on else 0), 1, 11, 2, P[5]); s.r(x + 4, 5, 1, 6, P[1]); s.r(x + 7, 5, 1, 6, P[1])
        s.save('ui/switch_%s.png' % ('on' if on else 'off'))
    s = C(20, 20, clear=True)
    s.disc(10, 10, 9, 9, INK); s.disc(10, 10, 8, 8, M[3]); s.disc(9, 9, 6, 6, M[4]); s.r(9, 2, 2, 7, R['coral'][3])
    s.save('ui/switch_dial.png')


def id_card():
    c = C(150, 116, clear=True)
    c.r(64, 0, 22, 14, INK); c.r(65, 0, 20, 13, R['teal'][3]); c.r(65, 0, 4, 13, R['teal'][5]); c.r(68, 12, 14, 8, INK); c.r(69, 13, 12, 6, M[4])
    c.r(2, 18, 146, 98, INK); c.r(0, 20, 150, 94, INK); c.r(2, 19, 146, 95, P[4]); c.r(1, 20, 148, 92, P[4]); c.r(1, 110, 148, 3, P[1])
    c.r(1, 20, 148, 16, R['teal'][2]); c.r(1, 20, 148, 2, R['teal'][4]); c.r(66, 23, 18, 4, INK)
    c.r(8, 42, 40, 58, INK); c.r(9, 43, 38, 56, R['sky'][3]); c.r(9, 85, 38, 14, R['sky'][2])
    for i in range(16):
        c.r(9 + i * 2, 103, 1 + rng(i, 9) % 2, 5, INK)
    c.save('ui/obj_id.png')


def tags():
    def new():
        return C(24, 18, clear=True)
    c = new()                                                             # schedule
    c.r(3, 1, 18, 17, INK); c.r(4, 2, 16, 15, P[5]); c.r(4, 2, 16, 3, R['coral'][3])
    for y in range(3):
        for x in range(4):
            c.r(6 + x * 4 - 1, 7 + y * 3, 2, 2, R['navy'][4] if (x + y) % 3 else R['gold'][3])
    c.save('ui/tag_schedule.png'); c = new()                              # notebook
    c.r(2, 2, 20, 15, INK); c.r(3, 3, 9, 12, P[5]); c.r(12, 3, 9, 12, P[4]); c.r(11, 2, 2, 14, M[2]); c.r(3, 15, 18, 1, R['navy'][3])
    for y in (6, 9, 12):
        c.r(4, y, 6, 1, R['navy'][4]); c.r(14, y, 6, 1, R['navy'][4])
    c.save('ui/tag_skills.png'); c = new()                                # trophy
    g = R['gold']
    c.r(6, 1, 12, 9, INK); c.r(7, 2, 10, 7, g[3]); c.r(7, 2, 3, 7, g[5]); c.r(3, 2, 3, 5, INK); c.r(18, 2, 3, 5, INK); c.r(10, 10, 4, 3, INK); c.r(7, 13, 10, 4, INK); c.r(8, 14, 8, 2, R['wood'][3])
    c.save('ui/tag_upgrade.png'); c = new()                               # staff id
    c.r(9, 0, 6, 4, R['teal'][3]); c.r(2, 4, 20, 13, INK); c.r(3, 5, 18, 11, P[5]); c.r(3, 5, 18, 2, R['teal'][3]); c.r(5, 8, 6, 7, R['sky'][3]); c.r(6, 9, 4, 3, hx('#e9b98a')); c.r(5, 12, 6, 3, R['wood'][3])
    c.r(13, 9, 7, 1, INK); c.r(13, 12, 5, 1, P[0]); c.save('ui/tag_profile.png'); c = new()     # locker
    t = R['teal']
    for x in (4, 12):
        c.r(x, 0, 9, 18, INK); c.r(x + 1, 1, 7, 16, t[3]); c.r(x + 1, 1, 7, 1, t[5]); c.r(x + 2, 4, 5, 1, t[1]); c.r(x + 2, 6, 5, 1, t[1]); c.r(x + 6, 10, 1, 3, g[4])
    c.save('ui/tag_items.png'); c = new()                                 # corkboard
    c.r(1, 1, 22, 16, INK); c.r(2, 2, 20, 14, O[3]); c.r(4, 4, 16, 10, hx('#c99a62')); c.r(6, 5, 6, 5, P[5]); c.r(13, 6, 5, 6, R['gold'][5]); c.r(8, 4, 2, 2, R['coral'][3]); c.r(15, 5, 2, 2, t[3])
    c.save('ui/tag_board.png'); c = new()                                 # switches
    c.r(5, 0, 14, 18, INK); c.r(6, 1, 12, 16, R['stone'][4]); c.r(8, 4, 3, 9, INK); c.r(8, 4, 3, 4, P[5]); c.r(13, 4, 3, 9, INK); c.r(13, 9, 3, 4, P[5]); c.r(8, 15, 2, 1, R['leaf'][3]); c.r(13, 15, 2, 1, R['coral'][3])
    c.save('ui/tag_settings.png'); c = new()                              # the school front: back to the first page
    c.r(11, 0, 2, 4, INK); c.r(13, 0, 4, 3, R['coral'][3])
    for i in range(4):
        c.r(10 - i * 2, 4 + i, 4 + i * 4, 1, INK)
    c.r(2, 8, 20, 10, INK); c.r(3, 9, 18, 8, hx('#e9b98a')); c.r(3, 9, 18, 1, P[5]); c.r(10, 11, 4, 6, INK); c.r(11, 12, 2, 5, t[3])
    for x in (5, 16):
        c.r(x, 11, 3, 3, INK); c.r(x + 1, 12, 1, 1, R['sky'][3])
    c.save('ui/tag_front.png')


if __name__ == '__main__':
    notebook(); locker(); cork(); case(); shelf(); panel(); id_card(); tags()
    import numpy as np                                                    # tags are used as button icons: bake them at x2
    from PIL import Image
    from paint import OUT
    for n in ('schedule', 'skills', 'upgrade', 'profile', 'items', 'board', 'settings', 'front'):
        p = os.path.join(OUT, 'ui', 'tag_%s.png' % n)
        im = Image.open(p); im.resize((im.width * 2, im.height * 2), 0).save(p, optimize=True)
