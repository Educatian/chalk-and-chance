"""Bakes the longer round-two cues (22 kHz mono) into assets/audio/sfx. All synthesised here from
seeded noise and sines; no outside recordings. Run once, then let Godot import them."""
import os, wave
import numpy as np
SR = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'assets', 'audio', 'sfx')
rs = np.random.RandomState(7)


def t(d):
    return np.arange(int(d * SR)) / SR


def band(n, lo, hi):
    f = np.fft.rfftfreq(n, 1 / SR)
    s = np.fft.rfft(rs.randn(n))
    s[(f < lo) | (f > hi)] = 0
    x = np.fft.irfft(s, n)
    return x / (np.abs(x).max() + 1e-9)


def put(buf, x, at, g=1.0):
    i = int(at * SR)
    x = x[:max(0, len(buf) - i)]
    buf[i:i + len(x)] += x * g


def hump(n, a=.15):
    k = np.linspace(0, 1, n)
    return np.minimum(1, k / a) * np.minimum(1, (1 - k) / a)


def save(name, x, peak):
    x = x / np.abs(x).max() * peak
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32000).astype('<i2').tobytes())


def strokes(name, spec):
    b = np.zeros(int(.62 * SR))
    for at, d, lo in spec:
        n = int(d * SR)
        put(b, band(n, lo, lo + 2600) * hump(n) * (.7 + .3 * np.sign(np.sin(2 * np.pi * 95 * t(d)[:n]))), at)
        put(b, np.sin(2 * np.pi * 190 * t(.03)) * np.exp(-t(.03) * 120), at, .5)     # the chalk lands
    save(name, b, .30)


strokes('chalk_a', ((0, .13, 2300), (.18, .10, 2700), (.33, .20, 2100)))
strokes('chalk_b', ((0, .20, 2000), (.25, .08, 2900), (.38, .08, 2600), (.50, .10, 2300)))
n = int(.5 * SR); b = np.zeros(n)
for at in (0, .24):
    m = int(.22 * SR); put(b, band(m, 250, 1500) * hump(m, .35), at)
save('wipe', b, .30)
b = np.zeros(int(.5 * SR))
for i in range(8):                                   # eight cards come up, one after another
    m = int(.05 * SR); put(b, band(m, 900, 5200) * np.exp(-np.linspace(0, 6, m)), .045 * i, .6 + .4 * rs.rand())
save('cards', b, .30)
x = t(.09); save('tock', np.sin(2 * np.pi * 1150 * x) * np.exp(-x * 90) + .5 * np.sin(2 * np.pi * 420 * x) * np.exp(-x * 60), .28)
n = int(.26 * SR); save('chair', band(n, 180, 900) * hump(n, .3) * (.6 + .4 * np.sin(2 * np.pi * 34 * t(.26)[:n])), .26)
D, X = 3.4, .5                                       # rain, cross-faded into a loop
n = int((D + X) * SR); r = band(n, 500, 7000) * .5 + band(n, 120, 700) * .35
for _ in range(90):
    m = int(.02 * SR); put(r, np.sin(2 * np.pi * rs.uniform(1400, 3600) * t(.02)[:m]) * np.exp(-np.linspace(0, 7, m)), rs.uniform(0, D + X - .03), .35)
k = int(X * SR); f = np.linspace(0, 1, k); r[:k] = r[:k] * np.sqrt(f) + r[-k:] * np.sqrt(1 - f); save('rain', r[:-k], .42)
n = int(1.7 * SR); e = np.minimum(1, np.linspace(0, 12, n)) * np.exp(-np.linspace(0, 4.5, n)); save('rumble', band(n, 28, 130) * e + .25 * band(n, 100, 420) * e ** 2, .60)
x = t(1.7); save('bell', sum(a * np.sin(2 * np.pi * 880 * m * x) * np.exp(-x * d) for m, a, d in ((1, 1, 2.6), (2.01, .5, 3.6), (2.76, .35, 5), (4.1, .2, 8))), .34)
b = np.zeros(int(3.0 * SR))
for i, (f0, at) in enumerate(((196, 0), (293.66, .18), (392, .36), (493.88, .54), (587.33, .74), (783.99, .96))):
    x = t(3.0 - at); put(b, (np.sin(2 * np.pi * f0 * x) + .3 * np.sin(4 * np.pi * f0 * x)) * np.minimum(1, x / .06) * np.exp(-x * 1.15), at, .5 if i else .8)
b *= np.minimum(1, np.linspace(30, 0, len(b))); save('clearing', b, .45)

# --- landing and handling ---------------------------------------------------------------------------
def wood(d, f0, damp, click=.35):                     # a knuckle on a desk: body, then the grain
    x = t(d)
    return np.sin(2 * np.pi * f0 * x * (1 - .12 * x / d)) * np.exp(-x * damp) + .5 * np.sin(2 * np.pi * f0 * 2.7 * x) * np.exp(-x * damp * 2) + click * band(len(x), 700, 3800) * np.exp(-x * 160)


b = np.zeros(int(.42 * SR)); put(b, wood(.3, 118, 17), 0); m = int(.3 * SR); put(b, band(m, 1800, 6500) * hump(m, .08) ** 2, .05, .22); save('knock', b, .62)
save('knock_soft', wood(.2, 150, 30, .2), .34)
x = t(.22); save('dull', np.sin(2 * np.pi * 92 * x) * np.exp(-x * 24) + .25 * band(len(x), 120, 700) * np.exp(-x * 40), .36)
b = np.zeros(int(.2 * SR))
for at in (0, .055):
    m = int(.045 * SR); put(b, band(m, 2200, 8000) * np.exp(-np.linspace(0, 6, m)), at)
put(b, wood(.1, 320, 50), .06, .5); save('snip', b, .34)
m = int(.09 * SR); save('lift', band(m, 900, 4200) * hump(m, .3) + .3 * np.sin(2 * np.pi * np.linspace(260, 420, m) * t(.09)[:m]) * hump(m, .3), .16)
m = int(.3 * SR); save('toss', band(m, 500, 3600) * hump(m, .45) ** 2, .22)
# the real-classroom mode: two children whispering (no words), and a pencil drummed on a desk
b = np.zeros(int(1.1 * SR)); r = np.random.RandomState(5)
for i in range(7):
    m = int(r.uniform(.07, .14) * SR); put(b, band(m, 900 + 300 * (i % 3), 3400) * hump(m, .35), .02 + i * .145 + r.uniform(0, .03), r.uniform(.6, 1))
save('whisper', b, .20)
b = np.zeros(int(.5 * SR))
for i, g in enumerate((1, .7, .9)): put(b, wood(.09, 410 + 30 * i, 55, .5), .13 * i, g)
save('drum', b, .34)
