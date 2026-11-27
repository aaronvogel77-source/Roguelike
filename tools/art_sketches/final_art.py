from sk import C, write
import math
# Final boss "Der Turm" (Major Arcana XVI) in two forms, and two late elites.
# The tower uses a cold storm palette (slate stone, white-blue lightning, fire in
# the windows) so it reads apart from both regions. Light from the top left.

EMBER = {'o': '7a1e08', 'O': 'c8480e', 'f': 'f89028', 'F': 'ffe48a'}
SLATE = {'s': '1a1e2a', 'S': '30374a', 't': '515c76', 'T': '8692ac'}
STORM = {'e': '3a6ac8', 'E': '8ac8ff', 'L': 'eef8ff'}
RUNE = {'u': '2a5a9a', 'U': '9ad8ff'}
IRON = {'i': '1e1c22', 'I': '3e3a42', 'j': '6a646c', 'J': 'a49c9e'}
DUST = {'a': '3a3a44', 'A': '6a6a76', 'b': '9a98a4'}


def pal(*parts, **extra):
    out = {}
    for p in parts:
        out.update(p)
    out.update(extra)
    return out


def poly(pts):
    ys = [p[1] for p in pts]
    out = []
    for y in range(min(ys), max(ys) + 1):
        xs = []
        for i in range(len(pts)):
            (x0, y0), (x1, y1) = pts[i], pts[(i + 1) % len(pts)]
            if (y0 <= y + .5 < y1) or (y1 <= y + .5 < y0):
                xs.append(x0 + (y + .5 - y0) * (x1 - x0) / (y1 - y0))
        xs.sort()
        for k in range(0, len(xs) - 1, 2):
            for x in range(round(xs[k]), round(xs[k + 1])):
                out.append((x, y))
    return out


def shade(c, pts, ramp):
    S = set(pts)
    for (x, y) in S:
        left, top = (x - 1, y) not in S, (x, y - 1) not in S
        right, bottom = (x + 1, y) not in S, (x, y + 1) not in S
        if left and top: ch = ramp[3]
        elif (left or top) and not (right or bottom): ch = ramp[2]
        elif (right or bottom) and not (left or top): ch = ramp[0]
        else: ch = ramp[1]
        c.put(x, y, ch)


def plate(c, pts, ramp):
    shade(c, poly(pts), ramp)


def seam(c, path, halo='o', line='O', core='f', hot='F'):
    """A glowing seam in three light steps."""
    for (x0, y0), (x1, y1) in zip(path, path[1:]):
        c.line(x0 + 1, y0, x1 + 1, y1, halo)
    for (x0, y0), (x1, y1) in zip(path, path[1:]):
        c.line(x0, y0, x1, y1, line)
        n = max(abs(x1 - x0), abs(y1 - y0), 1)
        for i in range(1, n, 2):
            c.put(round(x0 + (x1 - x0) * i / n), round(y0 + (y1 - y0) * i / n), core)
    mx, my = path[len(path) // 2]
    c.put(mx, my, hot)


def bolt(c, path):
    """Lightning: a white core with a blue fringe."""
    seam(c, path, 'e', 'E', 'L', 'L')


def masonry(c, pts, ramp, block_w=8, block_h=5, mortar='s'):
    """A stone mass of staggered blocks: each block lit on its top/left edge."""
    S = set(poly(pts))
    shade(c, list(S), ramp)
    for (x, y) in S:
        row = y // block_h
        if y % block_h == 0 or (x + (block_w // 2 if row % 2 else 0)) % block_w == 0:
            c.put(x, y, mortar)
        elif y % block_h == 1 and (x - 1, y) in S:
            c.put(x, y, ramp[2])
    return S


def window(c, x, y, w, h):
    """An arched window with fire inside, hottest low in the middle."""
    for yy in range(h):
        hw = w // 2 if yy >= w // 2 else int(math.sqrt(max(0, (w / 2) ** 2 - (w / 2 - yy) ** 2)))
        for xx in range(-hw, hw + 1):
            t = yy / max(1, h - 1)
            ch = 'F' if t > .55 and abs(xx) < hw - 1 else 'f' if t > .3 else 'O' if t > .12 else 'o'
            c.put(x + xx, y + yy, ch)
        c.put(x - hw - 1, y + yy, 'T'); c.put(x + hw + 1, y + yy, 's')
    c.rect(x - w // 2 - 1, y + h, w + 3, 1, 'T')


def rune(c, cx, cy):
    """A glowing shield rune: a ring with a cross-tick, light blue core."""
    for i in range(16):
        a = i / 16 * math.tau
        c.put(cx + round(math.cos(a) * 3), cy + round(math.sin(a) * 3), 'u')
    c.text(cx - 1, cy - 2, [' U', 'UUU', ' U', ' U'])


def smoke(c, pts):
    for k, (x, y) in enumerate(pts):
        c.text(x, y, ['bA', 'AA'] if k % 2 == 0 else ['A', 'a'])


def sparks(c, pts):
    for k, (x, y) in enumerate(pts):
        c.put(x, y, 'F' if k % 3 == 0 else 'f' if k % 3 == 1 else 'O')


def flame(c, x, y, size, seed=0):
    for i in range(size):
        w = max(0, (size - i) // 2 - (1 if i < 2 else 0))
        sway = round(math.sin(i * 0.9 + seed) * 0.8)
        for dx in range(-w, w + 1):
            t = i / max(1, size - 1)
            core = abs(dx) <= w // 2 and t < .5
            ch = 'F' if core and t < .3 else 'f' if t < .55 or core else 'O' if t < .8 else 'o'
            c.put(x + dx + sway, y - i, ch)


import random

CLOUD = {'c': '10131e', 'C': '1e2434', 'h': '343c52', 'H': '56607a'}
MOSS = {'g': '2e3a34', 'G': '4a5a4a'}
BANNER = {'v': '2a0e1a', 'V': '4e1a2c', 'w': '7a2e40'}
TOWER_PAL = pal(SLATE, STORM, RUNE, EMBER, IRON, DUST, CLOUD, MOSS, BANNER, k='08080e')


def stones(c, region, ramp='sStT', seed=1, row_h=(5, 6), widths=(6, 11), mortar='s', moss=None, soot=()):
    """Individual stones in staggered courses: each lit on its top/left, dark bottom/right,
    some with chipped corners; optional moss low down and soot streaks below given points."""
    R = random.Random(seed)
    S = set(region)
    ys = sorted({y for _, y in S})
    y = ys[0]
    while y <= ys[-1]:
        h = R.choice(row_h)
        xs = sorted({x for (x, yy) in S if yy == y} or {0})
        x = xs[0] - R.randint(0, 5)
        while x <= xs[-1]:
            w = R.randint(*widths)
            for yy in range(y, y + h):
                for xx in range(x, x + w):
                    if (xx, yy) not in S: continue
                    if yy == y or xx == x: ch = mortar
                    elif yy == y + 1: ch = ramp[3] if xx == x + 1 else ramp[2]
                    elif xx == x + 1: ch = ramp[2]
                    elif yy == y + h - 1 or xx == x + w - 1: ch = ramp[0]
                    else: ch = ramp[1]
                    c.put(xx, yy, ch)
            if R.random() < .3:                      # a chipped corner
                cx, cy = (x + w - 2, y + 1) if R.random() < .5 else (x + 1, y + h - 1)
                if (cx, cy) in S: c.put(cx, cy, mortar)
            if R.random() < .15 and (x + w // 2, y + h // 2) in S:   # a hairline crack
                c.put(x + w // 2, y + h // 2, ramp[0]); c.put(x + w // 2 + 1, y + h // 2 + 1, ramp[0])
            if moss and y > ys[-1] - 18 and R.random() < .35:
                for k in range(R.randint(2, 4)):
                    if (x + 1 + k, y + 1) in S: c.put(x + 1 + k, y + 1, moss[k % 2])
            x += w
        y += h
    for (sx, sy, n) in soot:                          # soot streaks running down below a window
        for i in range(n):
            if (sx, sy + i) in S and i % 3 != 2: c.put(sx, sy + i, ramp[0])
            if (sx + 1, sy + i) in S and i % 2 == 0: c.put(sx + 1, sy + i, ramp[0])


def outline_left(c, region, ch):
    """Rim light on the top/left silhouette (light from the top left)."""
    S = set(region)
    for (x, y) in S:
        if (x - 1, y) not in S or (x, y - 1) not in S:
            c.put(x, y, ch)


def halo_bolt(c, path, width=1):
    """Heavy lightning: white core, light-blue glow, a dark-blue halo on empty pixels."""
    pts = []
    for (x0, y0), (x1, y1) in zip(path, path[1:]):
        n = max(abs(x1 - x0), abs(y1 - y0), 1)
        for i in range(n + 1):
            pts.append((round(x0 + (x1 - x0) * i / n), round(y0 + (y1 - y0) * i / n)))
    for (x, y) in pts:
        for dx in range(-2 - width, 3 + width):
            for dy in (-1, 0, 1):
                if abs(dx) + abs(dy) <= 2 + width and c.g[y + dy][x + dx] == '.' if 0 <= y + dy < c.h and 0 <= x + dx < c.w else False:
                    c.put(x + dx, y + dy, 'e')
    for (x, y) in pts:
        for dx in range(-width, width + 1):
            c.put(x + dx, y, 'E')
    for (x, y) in pts:
        c.put(x, y, 'L')


def eye_window(c, x, y, w, h):
    """A window-eye: fire with an inner glow gradient, a white-hot pupil, a stone frame."""
    for yy in range(h):
        hw = w // 2 if yy >= w // 2 else int(math.sqrt(max(0, (w / 2) ** 2 - (w / 2 - yy) ** 2)))
        for xx in range(-hw, hw + 1):
            d = math.hypot(xx / max(1, w / 2), (yy - h * .6) / (h * .55))
            ch = 'L' if d < .25 else 'F' if d < .5 else 'f' if d < .75 else 'O' if d < .95 else 'o'
            c.put(x + xx, y + yy, ch)
        c.put(x - hw - 1, y + yy, 'T'); c.put(x + hw + 1, y + yy, 's'); c.put(x + hw + 2, y + yy, 'k')
    c.rect(x - w // 2 - 1, y + h, w + 3, 1, 'T'); c.rect(x - w // 2 - 1, y + h + 1, w + 3, 1, 's')


def roman_xvi(c, x, y, ch='U', shadow='u'):
    glyphs = ['I', 'V', 'X']   # written mirrored: enemies face left on the stage, so it reads XVI
    shapes = {'X': ['# #', ' # ', '# #'], 'V': ['# #', '# #', ' # '], 'I': ['#', '#', '#']}
    for g in glyphs:
        for j, row in enumerate(shapes[g]):
            for i, p in enumerate(row):
                if p == '#':
                    c.put(x + i + 1, y + j + 1, shadow); c.put(x + i, y + j, ch)
        x += len(shapes[g][0]) + 1


def tattered_banner(c, x, y, w, h, seed):
    R = random.Random(seed)
    cuts = [h - R.randint(0, 6) for _ in range(w)]
    for i in range(w):
        for j in range(cuts[i]):
            ch = 'w' if i == 0 else 'v' if i == w - 1 else 'V'
            if R.random() < .04: continue                 # a moth hole
            c.put(x + i, y + j, ch)
        c.put(x + i, y + cuts[i] - 1, 'v')
    c.rect(x - 1, y - 1, w + 2, 1, 'I')
    roman_xvi(c, x + (w - 9) // 2, y + 4, 'f', 'o') if w >= 9 else c.text(x + w // 2 - 1, y + 4, ['oFo', ' o '])


def cloud(c, cx, cy, rx, ry):
    for y in range(-ry, ry + 1):
        for x in range(-rx, rx + 1):
            d = (x / rx) ** 2 + (y / ry) ** 2
            if d > 1: continue
            v = -x / rx * .4 - y / ry
            c.put(cx + x, cy + y, 'H' if v > .7 else 'h' if v > .1 else 'C' if v > -.6 else 'c')


def chunk(c, x, y, w, h, far=False, streak=True):
    ramp = 'cChH' if far else 'sStT'
    plate(c, [(x, y + 1), (x + w - 1, y), (x + w, y + h - 1), (x + 1, y + h)], ramp)
    if streak:
        for i in range(1, 4):
            if 0 <= y - i * 2: c.put(x + w // 2 - i // 2, y - i * 2, 'a' if not far else 'C')


# --- Der Turm, phase 1 "Bollwerk": a living tower of slate under a storm, the tallest thing on the stage.
# Crowned battlements overhanging on corbels, banners in tatters, an Arcana XVI sigil, window-eyes
# burning with inner glow, a gaping gate-maw with fire and smoke, iron bands, chains, shield runes,
# a buttress arm and a great rune shield, branching lightning with glow halos, orbiting debris.
c = C(108, 112)
cloud(c, 34, 6, 16, 6); cloud(c, 58, 4, 18, 5); cloud(c, 80, 8, 14, 6); cloud(c, 22, 10, 10, 4)   # storm crown
body = poly([(24, 104), (84, 104), (80, 64), (77, 34), (31, 34), (28, 64)])
stones(c, body, seed=16, moss='gG', soot=((40, 56, 10), (69, 56, 9), (36, 90, 8)))
outline_left(c, body, 'T')
c.rect(20, 102, 68, 8, 'S'); c.rect(20, 102, 68, 1, 'T'); c.rect(20, 109, 68, 1, 's')   # plinth
for x in range(22, 88, 6): c.put(x, 104, 's'); c.put(x + 1, 105, 'T')
for y in (50, 94):                            # iron bands with rivets
    c.rect(29, y, 50, 2, 'I'); c.rect(29, y, 50, 1, 'j')
    for x in range(31, 79, 5): c.put(x, y, 'J'); c.put(x + 1, y + 1, 'i')
for (x0, x1) in ((24, 32), (76, 84)):         # corbels under the overhang
    for k in range(3):
        c.rect(x0 + k * 3, 33 + k, 3, 2, 'S'); c.put(x0 + k * 3, 33 + k, 'T')
parapet = poly([(18, 30), (90, 30), (88, 35), (20, 35)])
shade(c, parapet, 'sStT')
for x in range(20, 88, 4): c.put(x, 32, 's')
for k, x in enumerate(range(18, 88, 10)):     # tall merlons, one broken off
    top = 15 if k != 5 else 22
    m = poly([(x, 30), (x + 7, 30), (x + 7, top), (x, top)])
    stones(c, m, seed=40 + k, row_h=(4, 5), widths=(4, 7))
    outline_left(c, m, 'T')
    c.rect(x + 3, top + 4, 1, 4, 'u'); c.put(x + 3, top + 5, 'U')      # glowing arrow slit
    if k == 5: c.text(x + 5, top - 3, ['T', 'tS', ' s'])                # the broken chip
tattered_banner(c, 32, 36, 6, 18, 3); tattered_banner(c, 70, 36, 6, 16, 4)   # banners in tatters
for (x0, n) in ((29, 26), (79, 22)):         # iron chains hanging from the corners of the crown
    for i in range(n):
        if i % 3 != 2: c.put(x0, 36 + i, 'J' if i % 3 == 0 else 'j')
    c.text(x0 - 1, 36 + n, ['jJj', ' j'])     # a hook at the end
roman_xvi(c, 50, 37)                          # carved Arcana XVI, glowing
eye_window(c, 43, 49, 11, 15); eye_window(c, 66, 49, 11, 15)          # burning window-eyes
c.line(35, 43, 50, 47, 'k'); c.line(35, 44, 50, 48, 's'); c.line(35, 42, 49, 46, 'T')   # angry stone brows
c.line(74, 43, 59, 47, 'k'); c.line(74, 44, 59, 48, 's'); c.line(74, 42, 60, 46, 'T')
for yy in range(68, 100):                     # the gate-maw: fire, hottest deep inside
    d = yy - 68
    hw = 13 if d >= 13 else int(math.sqrt(max(0, 169 - (13 - d) ** 2)))
    for xx in range(-hw, hw + 1):
        g = math.hypot(xx / 13, (yy - 92) / 22)
        c.put(55 + xx, yy, 'L' if g < .2 else 'F' if g < .45 else 'f' if g < .7 else 'O' if g < .9 else 'o')
for x in range(43, 68, 3):                    # broken portcullis teeth hanging from above
    n = 6 + (x * 7) % 5
    c.line(x, 69, x, 69 + n, 'I'); c.put(x, 70 + n, 'J'); c.put(x + 1, 69, 'i')
c.rect(41, 68, 29, 1, 'i')
for i in range(30):                           # keystone arch
    a = math.pi + i / 29 * math.pi
    c.put(55 + round(math.cos(a) * 14), 81 + round(math.sin(a) * 14), 'T' if i < 15 else 'S')
c.text(52, 64, ['TttT', ' uU', ' TT'])         # keystone with a rune
smoke(c, ((40, 64), (66, 62), (70, 58), (38, 58)))   # smoke rolling from the maw
sparks(c, ((58, 64), (48, 60), (62, 58)))
for (cx, cy) in ((34, 70), (76, 72), (35, 84), (76, 86)): rune(c, cx, cy)   # shield runes
for path in ([(32, 58), (35, 64), (33, 68)], [(74, 78), (77, 84), (75, 90)], [(30, 92), (33, 98)], [(46, 36), (44, 41)]):
    seam(c, path, 'u', 'e', 'E', 'L')        # storm-lit cracks
# The buttress arm behind and its fist
arm = poly([(8, 44), (30, 38), (31, 52), (24, 72), (16, 86), (6, 80), (4, 60)])
stones(c, arm, seed=7, widths=(5, 8)); outline_left(c, arm, 'T')
fist = poly([(2, 84), (18, 82), (21, 94), (16, 100), (4, 100), (1, 92)])
stones(c, fist, seed=9, widths=(4, 6)); outline_left(c, fist, 'T')
seam(c, [(10, 60), (13, 68)], 'u', 'e', 'E', 'L')
# The front shoulder and a great iron tower shield with a rune and a lightning emblem
sh = poly([(76, 36), (92, 38), (95, 50), (86, 56), (77, 52)])
stones(c, sh, seed=11, widths=(4, 7)); outline_left(c, sh, 'T')
shield = poly([(80, 50), (106, 48), (107, 92), (94, 104), (80, 94)])
shade(c, shield, 'iIjJ')
for (x, y) in ((83, 53), (103, 52), (83, 90), (103, 88), (93, 100)): c.put(x, y, 'J'); c.put(x + 1, y + 1, 'i')
for y in range(54, 96, 2): c.put(81, y, 'j')  # bevel of the rim
c.rect(92, 54, 3, 44, 'u'); c.rect(84, 70, 20, 3, 'u'); c.rect(93, 54, 1, 44, 'U'); c.rect(84, 71, 20, 1, 'U')   # rune cross
c.text(89, 66, ['  EE ', ' ELLE', 'ELLLE', ' ELLE', '  EE '])   # blazing heart
c.text(85, 78, ['  L', ' LE', 'LE', ' EL', '  E'])    # lightning emblem
# Lightning: heavy branching bolts from the storm down onto the crown and the shield
halo_bolt(c, [(30, 8), (26, 14), (31, 18), (27, 24)], 1)
halo_bolt(c, [(28, 16), (20, 20), (14, 27)], 0)
halo_bolt(c, [(78, 10), (83, 17), (79, 22), (86, 30), (92, 38)], 1)
halo_bolt(c, [(83, 17), (94, 20), (100, 28)], 0)
halo_bolt(c, [(56, 7), (53, 12), (57, 15)], 0)
halo_bolt(c, [(100, 30), (104, 40), (100, 46)], 0)
for (x, y, w, h) in ((4, 30, 4, 3), (98, 22, 3, 3), (12, 18, 3, 2), (2, 66, 3, 3), (102, 98, 3, 2)):
    chunk(c, x, y, w, h)                      # debris orbiting the tower
for (x, y) in ((9, 26), (98, 14), (6, 40), (104, 58)): c.put(x, y, 'E')
smoke(c, ((10, 104), (92, 104), (16, 106), (98, 106), (28, 106)))
write('boss_the_tower', TOWER_PAL, c, (54, 110), (0, -64))

# --- Der Turm, phase 2 "Die Stürzenden": the tower breaks - a huge lightning strike splits it,
# fire bursts from the break, the crown topples, chunks of masonry fall at many depths,
# two great robed figures plunge headlong with terrified faces, dust plumes billow below.
c = C(112, 112)
cloud(c, 22, 6, 18, 6); cloud(c, 50, 4, 16, 5); cloud(c, 90, 6, 18, 6)   # the storm
for (x, y, w, h) in ((6, 30, 5, 4), (100, 40, 6, 4), (14, 56, 4, 3), (96, 70, 5, 3), (40, 22, 4, 3), (70, 14, 5, 4)):
    chunk(c, x, y, w, h, far=True, streak=False)   # far debris, dim in the storm
stump = poly([(20, 106), (88, 106), (82, 70), (79, 56), (72, 62), (66, 50), (60, 60), (54, 46),
              (48, 58), (42, 50), (36, 60), (30, 54), (26, 70)])
stones(c, stump, seed=21, moss='gG', soot=((40, 76, 10), (66, 78, 9)))
outline_left(c, stump, 'T')
c.rect(16, 102, 76, 8, 'S'); c.rect(16, 102, 76, 1, 'T'); c.rect(16, 109, 76, 1, 's')
c.rect(27, 92, 56, 2, 'I'); c.rect(27, 92, 56, 1, 'j')                 # a burst iron band, bent outward
c.text(82, 89, ['jJ', ' jJ', '  j'])
eye_window(c, 40, 66, 8, 11); eye_window(c, 68, 68, 8, 10)            # still-burning windows
for yy in range(84, 102):                     # the gate, split and roaring with fire
    d = yy - 84
    hw = 11 if d >= 11 else int(math.sqrt(max(0, 121 - (11 - d) ** 2)))
    for xx in range(-hw, hw + 1):
        g = math.hypot(xx / 11, (yy - 99) / 15)
        c.put(55 + xx, yy, 'L' if g < .25 else 'F' if g < .5 else 'f' if g < .75 else 'O')
c.text(46, 86, ['  T t  T ', ' TtSs TSs'])   # fallen stones in the gate
for path in ([(48, 58), (50, 68), (47, 78)], [(32, 62), (30, 72)], [(74, 62), (77, 72), (75, 82)],
             [(28, 80), (30, 90), (28, 98)], [(60, 62), (62, 74)]):
    seam(c, path, 'u', 'e', 'E', 'L')
for k, x in enumerate(range(30, 82, 5)):      # fire bursting from the break
    flame(c, x, 60 - (k * 5) % 9, 9 + (k * 7) % 7, k)
sparks(c, ((24, 40), (86, 38), (44, 30), (70, 34), (36, 42), (78, 46), (58, 36), (92, 52), (18, 52)))
crown = poly([(74, 16), (104, 26), (98, 38), (70, 28)])                # the crown toppling to the right
stones(c, crown, seed=33, row_h=(4, 5), widths=(4, 7)); outline_left(c, crown, 'T')
for k in range(3):
    bx, by = 76 + k * 9, 18 + k * 3
    m = poly([(bx, by), (bx + 6, by + 2), (bx + 9, by - 6), (bx + 3, by - 8)])
    stones(c, m, seed=50 + k, row_h=(3, 4), widths=(3, 5)); outline_left(c, m, 'T')
c.text(84, 30, ['oFf', 'fOo', ' o'])          # embers spilling from it
tattered_banner(c, 92, 34, 5, 12, 8)          # a banner still hanging from it, torn
for (x, y, w, h) in ((6, 20, 8, 6), (90, 52, 9, 6), (24, 34, 6, 5), (98, 80, 7, 5), (4, 70, 8, 6), (60, 38, 6, 4),
                     (34, 22, 5, 4), (8, 90, 6, 5)):
    chunk(c, x, y, w, h)                      # near masonry falling, with dust trails
def figure(robe, trim, crowned):
    """An upright robed figure with arms thrown up in terror, drawn small, to be turned and dropped."""
    f = C(22, 34)
    for y in range(14, 32):                        # robe widening to the hem
        half = 4 + (y - 14) // 4
        for x in range(-half, half + 1):
            u = (x + half) / (2 * half)
            ch = robe[2] if u < .22 else robe[0] if u > .75 else robe[1]
            if (x + half) % 3 == 2 and y > 18: ch = robe[0]
            f.put(11 + x, y, ch)
        f.put(11 - half, y, robe[3] if y < 20 else robe[2])
    for x in range(3, 20): f.put(x, 31, trim if x % 2 else 'O')   # embroidered hem
    f.rect(8, 14, 7, 1, trim); f.rect(8, 20, 7, 1, trim)           # collar and belt
    f.text(8, 32, ['kk  kk'])                                      # feet
    for (x0, x1) in ((7, 2), (15, 20)):                            # arms thrown up, sleeves
        f.line(x0, 15, x1, 4, robe[1]); f.line(x0 + (1 if x1 < x0 else -1), 15, x1 + (1 if x1 < x0 else -1), 4, robe[2])
        f.text(x1 - 1, 2, ['ml', 'lm'])
    f.ell(11, 10, 4, 4, 'dzml')                                    # head
    f.text(9, 9, ['L L', 'k k'])                                   # eyes wide with terror
    f.text(10, 12, ['kk'])                                         # mouth open in a scream
    f.text(9, 7, ['d d'])                                          # raised brows
    f.text(7, 8, ['d', 'd']); f.text(15, 8, ['d', 'd'])            # hair
    if crowned:
        f.text(8, 3, ['M N M', 'MMMMM'])                           # the crown, slipping
    return f


def drop(f, cx, cy, deg):
    """Pastes a small grid turned by deg degrees (nearest pixel) centred at (cx, cy)."""
    a = math.radians(deg)
    ca, sa = math.cos(a), math.sin(a)
    r = int(math.hypot(f.w, f.h) / 2) + 1
    for y in range(-r, r + 1):
        for x in range(-r, r + 1):
            sx = ca * x + sa * y + f.w / 2
            sy = -sa * x + ca * y + f.h / 2
            ix, iy = int(math.floor(sx)), int(math.floor(sy))
            if 0 <= ix < f.w and 0 <= iy < f.h and f.g[iy][ix] != '.':
                c.put(cx + x, cy + y, f.g[iy][ix])


drop(figure('xXyY', 'M', True), 20, 26, 160)      # the crowned king, plunging head first on the left
drop(figure('vVwW', 'O', False), 84, 58, -145)    # the second, tumbling past the break
halo_bolt(c, [(52, 0), (47, 10), (53, 18), (48, 28), (54, 36), (52, 48)], 2)   # the huge strike
halo_bolt(c, [(47, 10), (38, 14), (32, 20)], 0)
halo_bolt(c, [(53, 18), (62, 24), (66, 32)], 0)
halo_bolt(c, [(48, 28), (40, 34)], 0)
halo_bolt(c, [(96, 4), (92, 12), (97, 18)], 0)
for (x, y) in ((44, 4), (60, 10), (30, 26), (68, 20), (100, 14)): c.put(x, y, 'E')
for (x, y, s) in ((8, 102, 3), (94, 100, 3), (26, 104, 2), (86, 104, 2), (2, 104, 2), (104, 104, 2)):   # dust plumes
    for k in range(s):
        cloud(c, x + k * 3, y - k * 4, 4 - k // 2, 3)
write('boss_the_tower_p2', pal(TOWER_PAL, x='1e2a3a', X='34465a', y='566a84', Y='7a90aa', W='a85a6a',
      d='2a1a10', z='7a4630', m='c2825a', l='eab288', M='dca42c', N='fff0a0'), c, (55, 110), (0, -56))

# --- Vergoldeter Schnitter: a tall skeletal reaper in gilded armour over a black robe, a crown of coins
# and thorns, glowing eye sockets, an engraved golden scythe with a dripping edge, floating coins
c = C(66, 80)
for y in range(26, 77):                       # long tattered robe
    half = 7 + (y - 26) // 4
    for x in range(-half, half + 1):
        if y > 73 and (x * 3 + y) % 4 == 0: continue
        u = (x + half) / (2 * half)
        ch = 'Q' if u < .18 else 'q' if u > .76 else 'h'
        if (x + half) % 4 == 3 and y > 40 and u < .8: ch = 'q'
        c.put(22 + x, y, ch)
for x in range(9, 37):                        # gold embroidery on the hem
    y = 72 + (1 if x % 4 < 2 else 0)
    c.put(x, y, 'G' if x % 2 else 'g'); c.put(x, y - 2, 'g' if x % 3 == 0 else c.g[y - 2][x])
for (x, y) in ((12, 52), (30, 56), (16, 62), (28, 66), (11, 68)): c.text(x, y, ['GT', 'gG'])   # coins sewn on
shade(c, poly([(13, 30), (31, 30), (33, 44), (22, 48), (11, 44)]), 'kgMG')   # gilded breastplate (dark gold, bright only at the edges)
for y in (34, 38, 42): c.line(16, y, 28, y, 'g'); c.put(16, y, 'T')         # engraved ribs on it
c.text(20, 32, ['k', 'Tk']); c.put(22, 44, 'k')                             # engraved skull mark
c.ell(10, 31, 5, 4, 'gMGT'); c.ell(34, 31, 5, 4, 'gMGT')                   # pauldrons
for (x, y) in ((8, 29), (32, 29)): c.put(x, y, 'W')
for k in range(3): c.put(6 + k * 3, 34, 'g'); c.put(30 + k * 3, 34, 'g')   # scalloped edges
shade(c, poly([(12, 48), (32, 48), (34, 54), (10, 54)]), 'kgMG')            # gilded fauld
c.rect(11, 50, 23, 1, 'k'); c.put(22, 52, 'T')
c.ell(22, 18, 8, 10, 'qhQR')                  # hood
c.ell(24, 19, 6, 7, 'kkkk')                   # hood opening
c.ell(24, 19, 5, 6, 'yyYW')                   # skull face (uncovered)
c.text(21, 16, ['kkkkk', 'kTkTk', 'kFkFk'])   # deep sockets, a gold flame in each
c.text(23, 20, ['k']); c.text(21, 22, ['YkYkY', 'kYkYk'])   # nose, teeth
c.text(22, 25, ['yYy'])                       # jaw
for k, x in enumerate(range(15, 31, 3)):      # crown of coins and thorns on the hood
    c.text(x, 6 + (1 if k % 2 else 0), ['T', 'G'] if k % 2 else ['G', 'GT', 'g'])
c.rect(15, 9, 15, 1, 'g'); c.text(21, 8, ['TGT'])
c.line(31, 36, 39, 40, 'h'); c.line(31, 37, 39, 41, 'q')          # front arm
shade(c, poly([(33, 36), (38, 38), (37, 41), (32, 39)]), 'gMGT')   # vambrace
c.text(39, 38, ['GG', 'gGT'])                 # golden bony hand on the shaft
c.line(8, 34, 4, 48, 'h'); c.text(3, 48, ['Gg', 'gG'])            # back arm and claw
c.line(52, 6, 36, 76, 'n'); c.line(53, 6, 37, 76, 'N')            # long scythe shaft
for y in (20, 40, 60): c.text(52 - (y - 6) * 16 // 70 - 1, y, ['gTg'])   # gold bands on the shaft
c.text(35, 75, ['gTg', ' G'])                 # gilded butt cap
blade = poly([(46, 4), (54, 0), (61, 1), (65, 6), (65, 22), (62, 15), (58, 9), (52, 6), (46, 7)])
shade(c, blade, 'ggGT')                       # a great golden crescent blade
c.line(50, 5, 63, 14, 'g'); c.line(51, 3, 60, 3, 'T')              # bevel and highlight
for (x, y) in ((54, 2), (57, 3)): c.put(x, y, 'k')                 # engraving
c.text(56, 2, ['k k']); c.text(58, 5, ['k'])
for (x, y, n) in ((61, 15, 3), (63, 19, 4), (58, 11, 2)):
    for i in range(n): c.put(x, y + i + 1, 'G' if i < n - 1 else 'T')   # molten gold dripping off the edge
c.text(50, 4, ['TTg', 'gGg'])                 # socket where the blade meets the shaft
for (x, y) in ((4, 14), (40, 18), (6, 60), (46, 46), (58, 34), (2, 30)):   # floating coins with a glint
    c.text(x, y, ['GT', 'gG']); c.put(x + 2, y - 1, 'W')
c.text(14, 77, ['kk        kk'])
write('gilded_reaper', {'q': '0c0a10', 'Q': '2a2430', 'h': '1a161e', 'R': '3a3440', 'k': '06060a', 'y': 'a89a7a',
      'Y': 'd8ccaa', 'W': 'fffbe8', 'g': '7a5814', 'G': 'dca42c', 'T': 'fff0a0', 'n': '3a2418', 'N': '6a4a2a',
      'F': 'ffd040', 'M': 'a8801e'}, c, (22, 78), (30, -66))

# --- Aschenphönix: a phoenix of ash and fire with its wings raised high in a V (so it stays within
# its place on the stage), layered feathers glowing from ash at the root to fire at the tips,
# a fiery crest, a white-hot core with heat shimmer, ash and sparks, talons on a cinder perch
c = C(52, 76)
cx = 26
for side in (-1, 1):                          # wings raised in a V: broad, feathered, ash to fire
    S = (cx + side * 5, 40); T = (cx + side * 20, 1)
    L = math.hypot(T[0] - S[0], T[1] - S[1])
    d = ((T[0] - S[0]) / L, (T[1] - S[1]) / L)
    n = (-d[1], d[0]) if (-d[1]) * side > 0 else (d[1], -d[0])   # outward normal
    steps = 160
    for k in range(steps + 1):
        t = k / steps
        w = 2 + 10 * math.sin(math.pi * min(1, t * 1.05)) ** .6 * (1 - t * .35)
        feather = int(t * 11)                    # which of the 11 long feathers this is
        edge_cut = (t * 11) % 1 > .8             # gap between feather tips
        for si in range(int(w * 3) + 1):
            sdist = si / 3
            if edge_cut and sdist > w - 2: continue
            f = sdist / max(1, w)
            col = 'B' if f < .12 else 'b' if f < .3 else 'A' if f < .5 else 'O' if f < .72 else 'f' if f < .9 else 'F'
            if (t * 11) % 1 < .12 and .15 < f < .9: col = 'a'   # dark line between feathers
            if f < .5 and feather % 2 == 1 and col == 'A': col = 'b'   # alternate shading
            x = S[0] + d[0] * L * t + n[0] * sdist
            y = S[1] + d[1] * L * t + n[1] * sdist
            c.put(round(x), round(y), col)
    for k in range(40):                          # wing bone, lit on its top/left edge
        x, y = S[0] + d[0] * L * k / 39, S[1] + d[1] * L * k / 39
        c.put(round(x), round(y), 'B'); c.put(round(x - n[0]), round(y - n[1]), 'a')
for y in range(30, 54):                       # ash body
    half = 7 - abs(y - 42) // 3
    for x in range(-half, half + 1):
        u = (x + half) / max(1, 2 * half)
        c.put(cx + x, y, 'B' if u < .2 and y < 38 else 'b' if u < .45 else 'A' if u < .8 else 'a')
for (dx, dy) in ((-4, 34), (4, 34), (-5, 38), (5, 38), (-5, 46), (5, 46), (-3, 50), (3, 50)):
    c.put(cx + dx, dy, 'O'); c.put(cx + dx + (1 if dx < 0 else -1), dy + 1, 'o')   # ember-tipped breast feathers
for (dx, dy, ch) in ((0, 0, 'L'), (-1, 0, 'F'), (1, 0, 'F'), (0, -1, 'F'), (0, 1, 'F'), (-1, -1, 'f'), (1, 1, 'f'),
                     (-2, 0, 'f'), (2, 0, 'f'), (0, 2, 'f'), (0, -2, 'f'), (-2, 1, 'O'), (2, -1, 'O'), (-1, 2, 'O'), (1, -2, 'O')):
    c.put(cx + dx, 42 + dy, ch)               # white-hot core
for (dx, dy) in ((-4, -3), (4, -4), (-5, 2), (5, 3), (-3, 5), (3, -6)): c.put(cx + dx, 42 + dy, 'O')   # heat shimmer
c.ell(cx + 4, 26, 5, 5, 'aAbB')               # head, raised between the wings
c.text(cx + 1, 30, ['bb', 'b'])               # neck
c.text(cx + 1, 22, ['BB'])
c.text(cx + 5, 24, ['FL', 'oO'])              # blazing eye
c.text(cx + 8, 25, ['Bb', 'bBk', ' kk', '  k'])   # hooked beak
for k, (x, y, s) in enumerate(((cx + 1, 22, 6), (cx + 3, 21, 8), (cx + 5, 21, 7), (cx - 1, 24, 5), (cx + 7, 22, 4))):
    flame(c, x, y, s, k)                       # fiery crest
for k in range(5):                            # burning tail feathers sweeping down behind the perch
    for i in range(16):
        x = cx - 2 - k * 2 + i // 4 - (i * i) // 50
        y = 52 + i
        if y >= 76: break
        c.put(x, y, 'A' if i < 4 else 'O' if i < 8 else 'f' if i < 12 else 'F')
perch = poly([(cx - 16, 64), (cx + 16, 62), (cx + 18, 68), (cx + 12, 72), (cx - 12, 72), (cx - 18, 68)])
shade(c, perch, 'kaAb')                        # a charred cinder perch
for path in ([(cx - 12, 66), (cx - 6, 69), (cx - 1, 67)], [(cx + 3, 65), (cx + 10, 68)]):
    seam(c, path)
for x in (cx - 3, cx + 3):                    # legs and talons gripping the perch
    c.line(x, 53, x, 61, 'a'); c.text(x - 2, 61, ['bBb', 'k k'])
for k, (x, y) in enumerate(((2, 34), (49, 30), (4, 50), (48, 52), (6, 20), (46, 14), (14, 58), (40, 60),
                            (26, 2), (20, 8))):
    c.put(x, y, ('F', 'f', 'O', 'b', 'B', 'A')[k % 6])   # sparks and ash trailing
write('ash_phoenix', pal(EMBER, a='2e2a2e', A='57514f', b='8a827c', B='c2b9ae', L='fffbe0', k='100808'),
      c, (26, 72), (8, -50))
