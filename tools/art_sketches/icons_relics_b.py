"""Growing relics (package B), 16x16 icons, light from the top left, outline added by the build."""
import pathlib
ART = pathlib.Path(__file__).resolve().parents[2] / 'art'
GOLD = {'a': '6a4210', 'c': 'a8741c', 'G': 'e0aa30', 'T': 'fff0a0'}
EMBER = {'o': '7a1e08', 'O': 'c8480e', 'f': 'f89028', 'F': 'ffe48a'}
IRON = {'i': '2a2830', 'I': '4e4a56', 'J': '8a8696'}
BONE = {'y': '8a8068', 'Y': 'c8bea0', 'Z': 'f0e8d0', 'k': '1a1410'}


def icon(name, palette, rows):
    assert len(rows) == 16 and all(len(r) == 16 for r in rows), (name, [len(r) for r in rows])
    used = set(''.join(rows)) - {'.'}
    assert used <= set(palette), (name, sorted(used - set(palette)))
    out = ['kind = icon', '[palette]'] + [f'{k} = {v}' for k, v in palette.items()] + ['[icon]'] + rows
    (ART / f'icon_{name}.txt').write_text('\n'.join(out) + '\n')


# Glutsammler: an iron brazier on three legs, heaped with glowing coals, embers rising
icon('ember_collector', {**EMBER, **IRON}, [
    '.......F........',
    '....F.....f..F..',
    '......f.O.......',
    '...O.......f....',
    '.....fFf.O......',
    '..OfFFFfFfO.....',
    '.oOfFfOfFFfOo...',
    'JJJJJJJJJJJJJJi.',
    'IJIIIIIIIIIIIIi.',
    '.IIoIIIIIoIIIi..',
    '..IIIIIIIIIIi...',
    '...iiiiiiiii....',
    '....J..I..i.....',
    '...J...I...i....',
    '..J....I....i...',
    '..ii...i....ii..'])

# Knochenzähler: a bone abacus, three rods of skull and bone beads in a bone frame
icon('bone_counter', {**BONE, 'w': '3a2414', 'W': '6a4424'}, [
    '................',
    '.ZYYYYYYYYYYYYy.',
    '.YyyyyyyyyyyyYy.',
    '.Yy.ZY.ZY.....y.',
    '.WWWWWWWWWWWWWw.',
    '.Yy.Yy.Yy.....y.',
    '.Yy.....ZY.ZY.y.',
    '.WWWWWWWWWWWWWw.',
    '.Yy.....Yy.Yy.y.',
    '.Yy.ZZY.......y.',
    '.WWZkZkWWWWWWWw.',
    '.Yy.YYY.......y.',
    '.Yy.Y.Y.......y.',
    '.ZYYYYYYYYYYYYy.',
    '.yyyyyyyyyyyyyy.',
    '................'])

# Totenbuch: a dark leather book, a bone skull on the cover, iron corners, a red ribbon
icon('book_of_dead', {**BONE, 'n': '1e1418', 'N': '3a2830', 'M': '5a4048', 'J': '8a8696', 'r': '8a1020',
                      'R': 'd03040', 'p': 'd8ccb0'}, [
    '................',
    '..JMMMMMMMMMMJ..',
    '..MNNNNNNNNNNnp.',
    '..MNNNNNNNNNNnp.',
    '..MNNNNZYNNNNnp.',
    '..MNNNZYYYNNNnp.',
    '..MNNNYkYkNNNnp.',
    '..MNNNYYYYNNNnp.',
    '..MNNNNYkYNNNnp.',
    '..MNNNNNNNNNNnp.',
    '..MNNNyNNyNNNnp.',
    '..MNNNNyyNNNNnp.',
    '..JnnnnnnnnnnJp.',
    '......Rr..pppp..',
    '......Rr........',
    '.......r........'])

# Blutsiegel: a red wax seal with a ring imprint, a drop of blood running from it
icon('blood_seal', {**GOLD, 'r': '5a0a12', 'R': 'a01828', 'S': 'd84050', 'X': 'f08890'}, [
    '................',
    '.....RRSRR......',
    '...RRSXSSRRr....',
    '..RSXSSSSRRRr...',
    '..RSSRRRRRSRr...',
    '.RSSRGGGGRSRRr..',
    '.RSRGcTcaGRSRr..',
    '.RSRGTcacGRRRr..',
    '.RSRGcaacGRRr...',
    '..RSRGGGaRRRr...',
    '..RRRRRRRRRrr...',
    '...rRRRRRrr.....',
    '.....rrRr.......',
    '.......SR.......',
    '.......RR.......',
    '.......rr.......'])

# Lebensquell: a stone basin on a pedestal, glowing water welling up from its centre
icon('wellspring', {'s': '34343c', 'S': '5a5a66', 't': '8a8a98', 'T': 'b8b8c4', 'u': '1a6a8a', 'U': '3ab0d0',
                    'W': 'b0f0ff', 'V': 'f0ffff'}, [
    '.......V........',
    '......WVW.......',
    '.......W........',
    '....U..U..U.....',
    '.....U.W.U......',
    '..TTTTTTTTTTTt..',
    '.TUUUWVWUUUUUSs.',
    '.TtuUUUUUUUuuSs.',
    '..tSSSSSSSSSSs..',
    '...sSSSSSSSSs...',
    '.....tSSSs......',
    '.....tSSSs......',
    '.....tSSSs......',
    '....TtSSSSs.....',
    '...TttSSSSSs....',
    '...ssssssssss...'])

# Geizhals-Beutel: a bulging leather purse tied with a cord, coins peeking and spilling
icon('misers_purse', {**GOLD, 'n': '3a2414', 'N': '6a4424', 'X': '9a6a38', 'B': 'c89a5a', 'r': '8a1a1a'}, [
    '................',
    '.....T.G........',
    '....GTGGT.......',
    '.....nrrn.......',
    '......rr........',
    '.....NXXN.......',
    '...NXBBXXNn.....',
    '..NXBBXXXXNn....',
    '.NXBBXXXXXXNn...',
    '.NXBXXXXXXXNn...',
    '.NXXXXXXXGXNn...',
    '.NXXXXXXXXXNn...',
    '..NXXXXXXXNn....',
    '...nnnnnnnn.GT..',
    '..........GTGG..',
    '...........aa...'])

# Narrenmaske: a harlequin mask, red and black diamonds, two horns of a jester's cap with bells
icon('fools_mask', {**GOLD, 'r': '6a1020', 'R': 'b02838', 'S': 'e05060', 'b': '14101a', 'B': '2e2638',
                    'w': 'e8e0f0', 'W': 'fffaff'}, [
    '.GR..........BG.',
    '.TRR........BBT.',
    '...SR......BB...',
    '...SRR....BBb...',
    '....RRr..BBb....',
    '...TGRRrBBbGT...',
    '...GGwwwwwwGa...',
    '..wWRRwwwBBwww..',
    '..wRbRRwBBbBww..',
    '..wRRRwwwBBBww..',
    '..wwwwwwwwwwww..',
    '...wwwwSSwwww...',
    '....wwwRRwww....',
    '.....wwwwww.....',
    '................',
    '................'])

# Kronjuwel: a great cut gemstone in a gold setting with claws, facets catching the light
icon('crown_jewel', {**GOLD, 'v': '3a1060', 'V': '7a2ab0', 'P': 'b060e0', 'Q': 'e8c0ff', 'W': 'ffffff'}, [
    '................',
    '......T.........',
    '.....GTG........',
    '....aG.Ga.......',
    '...GPPPPPPa.....',
    '..GPQWQPPVVa....',
    '..GPWQPPVVVa....',
    '.GPQPPPVVVVva...',
    '.GPPPPVVVVVva...',
    '.aGPPVVVVVvva...',
    '..aGVVVVVvva....',
    '...aGVVVvva.....',
    '....aGVvva......',
    '.....aGva.......',
    '......aa........',
    '................'])
