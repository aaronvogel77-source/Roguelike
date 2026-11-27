"""Chain relics (package C), 16x16 icons, light from the top left, outline added by the build."""
from icons_relics_b import icon, GOLD, EMBER

# Zündschnur: a coiled fuse cord, its free end burning with a spark
icon('fuse_cord', {**EMBER, 'w': '3a2414', 'W': '6a4424', 'X': '9a6a38', 'B': 'c89a5a'}, [
    '.............F..',
    '...........F.fF.',
    '............fOf.',
    '...........XW...',
    '..........XW....',
    '....XXXXXXW.....',
    '..XXBBBBBXWw....',
    '.XBWWWWWWBXWw...',
    '.XBWXXXXXWBXw...',
    '.XBWXBBBXWBXw...',
    '.XBWXWwXWWBXw...',
    '.XBWWXXXWWBXw...',
    '..XBWWWWWBXWw...',
    '...XXBBBBXWw....',
    '....wwwwwww.....',
    '................'])

# Blutritus: a ritual dagger point-down over a bowl, a chain of blood drops falling into it
icon('blood_rite', {**GOLD, 'i': '3e434c', 'I': '8e98a8', 'W': 'e8f0ff', 'r': '5a0a12', 'R': 'a01828',
                    'S': 'e04a50', 'n': '2a1a14', 'N': '5a3a24', 'X': '8a5a2a'}, [
    '.......TG.......',
    '.......GG.......',
    '.......XX.......',
    '.......Xa.......',
    '....cGGGGGGa....',
    '.....aWIIa......',
    '......WIi.......',
    '......WIi.......',
    '.......Wi.......',
    '.......Ii.......',
    '........S.......',
    '........R.......',
    '.NNNNNN.S.NNNNn.',
    '.NrRRRSRRRRRrNn.',
    '..NNNNNNNNNNNn..',
    '....nnnnnnnn....'])

# Quellchor: three small bells hanging from an arc of glowing water
icon('spring_choir', {**GOLD, 'k': '2a1a08', 'u': '1a6a8a', 'U': '3ab0d0', 'V': 'b0f0ff', 'W': 'f0ffff'}, [
    '....UVWWWVU.....',
    '..UVVu.U.uVVU...',
    '.UVu...U...uVU..',
    '.Vu....V....uV..',
    '.U.....U.....U..',
    '..c....c....c...',
    '.GTa..GTa..GTa..',
    '.GTGa.GTGa.GTGa.',
    '.GTGa.GTGa.GTGa.',
    'GGGGGaGGGGaGGGGa',
    '.akka.akka.akka.',
    '..c....c....c...',
    '..V.......U.....',
    '.....U.......V..',
    '................',
    '................'])
