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


TOWER_PAL = pal(SLATE, STORM, RUNE, EMBER, IRON, DUST, k='0a0a10')

# --- Der Turm, phase 1 "Bollwerk": a living tower of slate, crowned with battlements, fire in its
# window-eyes and gate-mouth, shield runes on its flanks, a great rune shield, lightning round its crown
c = C(96, 106)
body = [(20, 104), (76, 104), (72, 60), (68, 26), (28, 26), (24, 60)]
masonry(c, body, 'sStT', 9, 6)
c.rect(18, 98, 60, 6, 'S'); c.rect(18, 98, 60, 1, 'T'); c.rect(18, 103, 60, 1, 's')
for x in range(20, 78, 7): c.put(x, 100, 's')
c.rect(26, 26, 44, 3, 'T'); c.rect(26, 28, 44, 1, 's')            # cornice under the crown
for k, x in enumerate(range(24, 72, 8)):      # battlements: merlons, one broken
    top = 12 if k != 4 else 17
    plate(c, [(x, 26), (x + 6, 26), (x + 6, top), (x, top)], 'sStT')
    c.put(x + 3, top + 4, 's')                # arrow slit
    if k == 4: c.text(x + 4, top - 2, ['T', ' t'])                  # chip broken off
for k, x in enumerate((25, 33, 41, 57, 65)):  # crown glow between the merlons
    c.put(x + 6, 24, 'u')
window(c, 37, 36, 7, 12); window(c, 58, 36, 7, 12)                # window-eyes, burning
c.text(36, 34, ['kk']); c.text(57, 34, ['kk'])                    # heavy brows of stone
c.rect(38, 46, 1, 2, 'F'); c.rect(59, 46, 1, 2, 'F')              # pupils of white fire
for yy in range(64, 86):                       # the gate: arched mouth with fire behind a portcullis
    d = yy - 64
    hw = 10 if d >= 10 else int(math.sqrt(max(0, 100 - (10 - d) ** 2)))
    for xx in range(-hw, hw + 1):
        t = d / 21
        c.put(48 + xx, yy, 'F' if t > .7 and abs(xx) < hw - 2 else 'f' if t > .45 else 'O' if t > .2 else 'o')
for x in range(39, 58, 3):                    # portcullis bars ending in teeth
    c.line(x, 66, x, 82, 'I'); c.put(x, 83, 'J')
c.line(38, 72, 58, 72, 'I'); c.line(38, 78, 58, 78, 'i')
c.text(37, 63, ['TTTTTTTTTTTTTTTTTTTTTT'])  # keystone arch
c.text(46, 61, ['tTTt', ' TT'])
rune(c, 31, 56); rune(c, 66, 56)              # shield runes on the flanks
for (path) in ([(30, 30), (33, 40), (31, 48)], [(64, 62), (67, 70), (65, 80)], [(28, 76), (31, 86), (29, 94)]):
    seam(c, path, 'u', 'e', 'E', 'L')        # storm-lit cracks
# Arms: a buttress arm hanging behind, the front arm bearing a great rune shield
plate(c, [(10, 34), (22, 30), (24, 44), (18, 64), (10, 70), (6, 56)], 'sStT')
plate(c, [(6, 70), (16, 68), (18, 78), (8, 80)], 'sStT')         # back fist
plate(c, [(14, 28), (28, 28), (30, 40), (16, 42)], 'sStT')        # back shoulder joining the body
plate(c, [(72, 32), (84, 34), (86, 44), (80, 50), (72, 46)], 'sStT')   # front shoulder
plate(c, [(74, 46), (94, 44), (95, 82), (85, 90), (74, 82)], 'iIjJ')   # tower shield of iron
for y in (50, 60, 70, 80): c.put(76, y, 'J'); c.put(92, y - 2, 'J')    # rivets
c.rect(83, 50, 2, 34, 'u'); c.rect(76, 62, 17, 2, 'u')            # rune cross on the shield
c.text(82, 60, [' UU ', 'UEEU', 'UEEU', ' UU '])                  # glowing heart of the rune
# Lightning crackling round the crown
bolt(c, [(30, 11), (27, 6), (31, 3), (28, 0)])
bolt(c, [(66, 11), (70, 7), (67, 3), (72, 0)])
bolt(c, [(48, 12), (46, 8), (50, 5)])
bolt(c, [(22, 22), (16, 18), (18, 13), (13, 9)])
bolt(c, [(74, 20), (80, 16), (78, 11), (84, 8)])
for (x, y) in ((40, 6), (57, 4), (11, 26), (86, 24), (52, 1)): c.put(x, y, 'E')   # loose sparks
smoke(c, ((8, 96), (84, 96), (14, 100), (90, 100)))               # dust at its foot
c.text(16, 104, ['aaAAaa' + ' ' * 52 + 'aaAAaa'])
write('boss_the_tower', TOWER_PAL, c, (48, 105), (0, -60))

# --- Der Turm, phase 2 "Die Stürzenden": the tower broken - a jagged stump with burning windows,
# the crown tumbling, masonry falling, two robed figures falling headlong, lightning striking, dust
c = C(100, 104)
stump = [(18, 102), (80, 102), (74, 66), (70, 52), (63, 58), (58, 46), (52, 55), (45, 44), (38, 54),
         (32, 48), (26, 60), (22, 70)]
masonry(c, stump, 'sStT', 9, 6)
c.rect(14, 96, 72, 8, 'S'); c.rect(14, 96, 72, 1, 'T'); c.rect(14, 103, 72, 1, 's')   # plinth
window(c, 38, 66, 7, 11); window(c, 60, 68, 7, 10)               # still-burning windows
for (x, s) in ((38, 64), (60, 66)):
    flame(c, x, s, 6, x)                      # fire licking out of them
for yy in range(82, 96):                       # the gate, collapsed and burning
    d = yy - 82
    hw = 8 if d >= 8 else int(math.sqrt(max(0, 64 - (8 - d) ** 2)))
    for xx in range(-hw, hw + 1):
        c.put(49 + xx, yy, 'F' if d > 9 and abs(xx) < hw - 1 else 'f' if d > 5 else 'O')
c.text(42, 82, ['  T  t  ', ' TtSs TS'])      # fallen stones in the gate
for path in ([(46, 46), (47, 54), (45, 62)], [(32, 52), (30, 60)], [(66, 58), (69, 66), (67, 74)],
             [(26, 74), (28, 84), (26, 92)]):
    seam(c, path, 'u', 'e', 'E', 'L')        # storm-lit cracks
# The crown, tumbling down to the right, tilted
crown = [(70, 14), (92, 22), (88, 32), (66, 24)]
shade(c, poly(crown), 'sStT')
for k in range(3):                            # its merlons, tilted
    bx, by = 72 + k * 7, 16 + k * 3
    plate(c, [(bx, by), (bx + 5, by + 2), (bx + 7, by - 4), (bx + 2, by - 6)], 'sStT')
c.text(76, 22, ['oF', 'fO'])                  # embers spilling from it
# Falling blocks of masonry
for (x, y, w, h) in ((8, 20, 7, 5), (84, 44, 8, 5), (22, 36, 5, 4), (90, 64, 6, 4), (6, 50, 6, 5), (60, 30, 5, 4)):
    plate(c, [(x, y + 1), (x + w - 1, y), (x + w, y + h - 1), (x + 1, y + h)], 'sStT')
    c.put(x + w // 2, y - 2, 'a'); c.put(x + w // 2 + 1, y - 4, 'a')   # dust trail above
# Two robed figures falling headlong (heads at the bottom, faces visible)
def faller(cx, top, robe_r, flip):
    # legs and feet up top, robe flaring, head below
    c.rect(cx - 2 * flip, top, 2, 5, 'I'); c.rect(cx + 1 * flip, top + 1, 2, 4, 'I')   # legs kicking up
    for y in range(top + 4, top + 18):
        half = 2 + (y - top - 4) // 3
        for x in range(-half, half + 1):
            u = (x + half) / (2 * half)
            c.put(cx + x, y, robe_r[2] if u < .25 else robe_r[0] if u > .75 else robe_r[1])
    c.line(cx - 5, top + 10, cx - 9, top + 16, robe_r[1]); c.line(cx + 5, top + 10, cx + 9, top + 14, robe_r[1])   # arms flung out
    c.ell(cx, top + 21, 3, 3, 'dzml')         # head, face showing
    c.put(cx - 1, top + 21, 'k'); c.put(cx + 1, top + 21, 'k'); c.put(cx, top + 23, 'k')   # eyes and a cry
    c.text(cx - 2, top + 24, ['GHG'] if flip > 0 else ['aAa'])      # a falling crown / hood
faller(20, 4, 'vVw', 1)                       # the crowned one, falling left
faller(54, 18, 'xXy', -1)                     # the second, falling over the break
# Lightning striking the break from above
bolt(c, [(46, 0), (42, 10), (47, 18), (44, 30), (46, 42)])
bolt(c, [(44, 30), (36, 36)])
bolt(c, [(88, 0), (84, 8), (88, 12)])
for (x, y) in ((40, 22), (52, 6), (30, 30), (70, 40)): c.put(x, y, 'E')
smoke(c, ((10, 92), (88, 90), (30, 44), (64, 40), (4, 98), (94, 98), (74, 50)))
sparks(c, ((34, 60), (68, 60), (56, 50), (24, 66), (78, 72)))
c.text(10, 103, ['aaAAaa' + ' ' * 68 + 'aaAAaa'])
write('boss_the_tower_p2', pal(TOWER_PAL, v='3a1420', V='6a2a3a', w='8a4a5a', x='1e2a3a', X='34465a', y='566a84',
      d='3a2014', z='7a4630', m='c2825a', l='eab288', G='dca42c', H='fff0a0'), c, (49, 104), (0, -50))

# --- Vergoldeter Schnitter: a gilded skeletal reaper in a coin-studded black robe, golden scythe raised
c = C(58, 64)
for y in range(20, 61):                       # tattered robe
    half = 6 + (y - 20) // 4
    for x in range(-half, half + 1):
        if y > 57 and (x * 3 + y) % 4 == 0: continue
        u = (x + half) / (2 * half)
        ch = 'Q' if u < .2 else 'q' if u > .76 else 'h'
        if (x + half) % 4 == 3 and y > 28 and u < .8: ch = 'q'
        c.put(18 + x, y, ch)
for (x, y) in ((13, 30), (21, 34), (15, 41), (24, 45), (12, 50), (20, 54), (26, 57), (10, 57)):
    c.text(x, y, ['GT', 'gG'])                # gold coins studded in the robe
c.rect(11, 36, 15, 2, 'g'); c.rect(11, 36, 15, 1, 'G')           # gold chain belt
for x in range(12, 26, 3): c.put(x, 36, 'T')
c.ell(18, 13, 7, 8, 'qhQR')                   # hood
c.ell(20, 14, 5, 6, 'kkkk')                   # hood opening
c.ell(20, 14, 4, 5, 'yyYW')                   # skull face (uncovered)
c.text(19, 13, ['k k']); c.text(19, 14, ['G G'])                  # sockets with gold glints
c.text(20, 16, ['k']); c.text(19, 18, ['YkY', 'kYk'])             # nose, teeth
c.text(17, 21, ['GTGTG'])                     # gilded collar bones
for y in (24, 26, 28): c.line(14, y, 22, y, 'g'); c.put(14, y, 'G')   # gilded ribs showing
c.line(24, 26, 31, 30, 'h'); c.line(24, 27, 31, 31, 'q')          # front arm
c.text(31, 29, ['GG', 'gG'])                  # golden bony hand
c.line(8, 26, 5, 38, 'h'); c.text(4, 38, ['Gg'])                  # back arm
c.line(42, 4, 30, 58, 'n'); c.line(43, 4, 31, 58, 'N')            # long scythe shaft
for y in (16, 32, 46): c.put(39 - (y - 4) // 5, y, 'G')            # gold bands on the shaft
plate(c, [(38, 2), (45, 0), (51, 2), (55, 7), (55, 14), (52, 10), (48, 6), (43, 5), (38, 5)], 'ggGT')   # golden scythe blade
c.line(41, 5, 52, 9, 'g')                     # bevel of the cutting edge
for x in (44, 48): c.put(x, 2, 'T')           # glints on the blade

for (x, y) in ((4, 12), (34, 14), (8, 44), (40, 40)): c.text(x, y, ['T'])   # glints of gold dust
c.text(12, 61, ['kk      kk'])
write('gilded_reaper', {'q': '0c0a10', 'Q': '2a2430', 'h': '1a161e', 'R': '3a3440', 'k': '06060a',
      'y': 'a89a7a', 'Y': 'd8ccaa', 'W': 'f4ecd8', 'g': '8a6418', 'G': 'dca42c', 'T': 'fff0a0',
      'n': '3a2418', 'N': '6a4a2a'}, c, (18, 62), (24, -58))

# --- Aschenphönix: a phoenix of ash and embers, wings spread wide, a glowing core, a burning tail
c = C(60, 52)
wings = ([(24, 24), (14, 14), (6, 6), (1, 1), (4, 10), (3, 16), (8, 20), (7, 26), (13, 28), (14, 33), (22, 32)],
         [(30, 24), (40, 14), (48, 6), (57, 0), (55, 9), (57, 15), (51, 19), (52, 25), (45, 27), (44, 32), (34, 32)])
for side, w in enumerate(wings):             # two wings rising in a V
    shade(c, poly(w), 'aAbB')
    d = -1 if side == 0 else 1
    for k in range(5):                        # rows of feathers, darker lines between them
        x0 = 27 + d * (6 + k * 5)
        c.line(x0, 30 - k, x0 + d * 4, 18 - k * 3, 'a')
    for (x, y) in w[3:-1]:                    # ember tips along the trailing edge
        c.put(x, y, 'f'); c.put(x - d, y, 'O'); c.put(x - d, y + 1, 'o')
    c.put(w[3][0], w[3][1], 'F')
c.ell(27, 30, 7, 9, 'aAbB')                   # ash body
c.ell(27, 30, 3, 4, 'oOfF')                   # glowing core
c.text(26, 29, ['F'])
for (x, y) in ((22, 26), (31, 34), (24, 36)): c.put(x, y, 'O')    # ember speckles
c.ell(33, 18, 4, 4, 'aAbB')                   # head
c.text(34, 17, ['F', 'o']); c.put(35, 17, 'k')                     # glowing eye
c.text(37, 18, ['bB', 'Bkk', ' k'])           # hooked beak
for k, (x, y) in enumerate(((30, 13), (31, 11), (33, 10), (29, 10))):   # crest of flame
    flame(c, x, y, 3 + k % 2, k)
for k in range(5):                            # burning tail feathers trailing down
    for i in range(10):
        x = 24 - k * 2 + i // 4
        y = 38 + i
        c.put(x, y, 'A' if i < 4 else 'O' if i < 7 else 'f')
    c.put(24 - k * 2 + 2, 48, 'F')
c.text(26, 40, ['kk  kk']); c.text(25, 47, [' bb   bb'])         # legs
c.text(24, 49, ['bB bB  bB bB'][:12])         # talons
for (x, y) in ((10, 40), (46, 36), (14, 32), (50, 24), (40, 44), (6, 22)): c.put(x, y, 'F' if x % 3 else 'f')
for (x, y) in ((18, 4), (40, 2), (52, 14)): c.put(x, y, 'b')       # ash drifting
write('ash_phoenix', pal(EMBER, a='2e2a2e', A='57514f', b='8a827c', B='c2b9ae', k='100808'), c, (28, 50), (14, -32))
