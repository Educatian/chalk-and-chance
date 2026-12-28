"""Five more move icons for the lecture and the group table, on the same 8x8 grid (drawn twice as
large) and in the same ink as assets/v2/ui/move_*.png.  Run: py -3 tools/art/v3/move_icons.py"""
import os
from PIL import Image

INK = (36, 48, 79, 255)
ICONS = {
    "present": ["#######.", "#.....#.", "#.###.#.", "#.....#.", "#######.", "..#.#...", ".#...#..", "........"],
    "check":   ["......#.", ".....##.", "....##..", "#..##...", "####....", ".##.....", "........", "........"],
    "observe": ["..###...", ".#...#..", "#..#..#.", "#.###.#.", "#..#..#.", ".#...#..", "..###...", "........"],
    "share":   ["....#...", "######..", "....#...", "........", "..#.....", ".######.", "..#.....", "........"],
    "next":    ["...#....", "...##...", "######..", "#######.", "######..", "...##...", "...#....", "........"],
}
out = os.path.join(os.path.dirname(__file__), "..", "..", "..", "assets", "v3", "ui")
for name, rows in ICONS.items():
    im = Image.new("RGBA", (16, 16))
    for y in range(16):
        for x in range(16):
            if rows[y // 2][x // 2] == "#":
                im.putpixel((x, y), INK)
    im.save(os.path.join(out, "move_%s.png" % name))
