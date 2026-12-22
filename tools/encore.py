"""Second set of original SWARMFALL cues. Run python tools/encore.py [cue ...]."""
import sys
from math import sin
from music import Track


def melody(score):
    """Each bar has equal subdivisions. MIDI note, '-' sustain, '.' rest."""
    bars = []
    for line in score.strip().split("|"):
        cells = line.split()
        assert len(cells) in (4, 8, 12, 16), line
        step = 4 / len(cells)
        phrase = []
        for j, n in enumerate(cells):
            if n == "-":
                phrase[-1][2] += step
            elif n != ".":
                phrase.append([j*step, int(n), step*.85])
        bars.append(phrase)
    assert len(bars) == 8
    return bars


def harmony(s, at, notes, gain, name, scale, offset=-2):
    """Double the longer notes of a line in diatonic thirds or sixths."""
    tones = [n for n in range(24, 100) if n % 12 in scale]
    for pos, n, length in notes:
        if length > .55 and n in tones:
            s.play(name, at+pos+.022, tones[tones.index(n)+offset], length, gain, -.34)


def guitars(s, a, root, rhythm, gain):
    for t, d in rhythm:
        for side in (-1, 1):
            s.play("chug", a+t+.009*(side+1), root+12, d, gain, .81*side)


def turn(s, a, count=4):
    for k in range(count):
        s.hit("tom" if k < count/2 else "floor", a+3+k/count, .48+.05*k, .46-k/count)


def accent(s, a, bar):
    if bar % 8 == 0:
        s.hit("crash", a, .32, -.51)
        s.hit("stomp", a, .55)
    if bar % 8 == 7:
        s.lift(a+4)


def eclipse():
    # Queen II. The D-A-D call climbs to F, then leans down to E and D.
    # Keep D in the upper strings over the descending D-C-Bb-A bass.
    s = Track(138, 56)
    dm = (38, [53, 57, 62, 65])
    bb = (34, [53, 58, 62, 65])
    gm = (31, [50, 55, 58, 62])
    c = (36, [52, 55, 60, 64])
    a7 = (33, [52, 55, 61, 64])
    fa = (33, [53, 57, 60, 65])
    throne = [dm, c, bb, fa, gm, bb, gm, a7]
    rise = [bb, c, dm, fa, bb, (29, [53, 57, 60, 65]), gm, a7]
    call = melody("""
        62 69 74 - 77 - 76 74 | 72 - - 67 69 72 74 76 |
        77 - - 74 70 - 69 70 | 72 - 69 - - . 65 69 |
        70 - 74 79 - 77 76 74 | 77 - - 74 70 72 74 77 |
        76 74 70 - 67 - 69 70 | 69 - - 64 69 73 76 73
    """)
    lament = melody("""
        65 - 69 70 74 - - 72 | 67 - 72 - 76 - 77 76 |
        74 - - - . 69 74 77 | 81 - 79 77 76 77 72 - |
        74 - 77 - 82 - 81 79 | 81 - - 77 72 - 69 - |
        70 74 79 - 77 - 76 74 | 73 - - 69 76 - 79 76
    """)
    for bar in range(56):
        a, i, part = 4*bar, bar % 8, bar//8
        quiet = part == 3
        peak = part in (2, 5, 6)
        alt = part in (1, 3, 5)
        r, chord = (rise if alt else throne)[i]
        line = (lament if alt else call)[i]
        accent(s, a, bar)
        s.play("sub", a, r, 3.91, .54)
        s.wash(a, chord[1:], 3.66, .16 if quiet else .126, "choir")
        if not i % 2:
            s.hit("stomp", a, .92)
            s.hit("anvil", a, .22, .6)
        if quiet:
            s.tune(a, line, .38, "keys")
            s.play("horn", a, chord[0], 3.3, .24, -.32)
            for j in range(8):
                s.play("glass", a+j*.5, chord[j % 4], .34, .136, .56*sin(j))
            for j in (0, .5, 2, 2.5):
                s.hit("floor", a+j, .71 if j % 2 == 0 else .41)
            if i >= 6:
                s.tune(a, line, .27, "solo")
                turn(s, a, 6)
            continue
        # The footsteps pull against the long, legato answer above them.
        for pos in ([0, .75, 1.5, 2, 2.75, 3.5] if peak else [0, 1.5, 2.75]):
            s.hit("kick", a+pos, .96 if pos % 2 == 0 else .68)
            s.hit("floor", a+pos+.045, .53, -.34)
        for pos in ([1, 3] if peak else [2]):
            s.hit("march", a+pos, .88)
            s.stick("snare", a+pos+.04, .38, .47)
        for pos in (0, 1.5, 2.75):
            s.play("roar", a+pos, r, .79 if not pos else .43, .365)
        if peak:
            guitars(s, a, r, [(0, 1.26), (1.5, .66), (2.75, .91)], .278)
        for j in range(16):
            if j % 2 and not peak:
                continue
            n = [r+12, chord[0], chord[1], chord[2], chord[3], chord[2], chord[1], chord[0]][j % 8]
            s.play("bow", a+j*.25, n, .205, .31, .58 if j % 2 else -.48)
            if peak and j % 2:
                s.hit("hat", a+j*.25, .084, .52)
        if i % 4 == 3:
            turn(s, a, 6)
        s.tune(a, line, .42 if alt else .34, "solo")
        s.tune(a, line, .41 if not alt else .29, "horn", -12)
        if part in (1, 4):
            s.tune(a, line, .16, "keys")
        if peak:
            s.wash(a, chord[1:], 3.7, .091)
            for t, n, d in line:
                if d > .6:
                    s.play("bell", a+t, n, d, .129, .48, 1)
                    s.play("horn", a+t, max(k for k in chord if k < n-2), d, .17, -.53)
        if part == 6:
            s.tune(a, line, .213, "axe")
    s.finish("eclipse")


def flare():
    # A minor. A short pickup before each guitar hook, then an open chorus.
    s = Track(156, 64)
    am, f = (33, [52, 57, 60]), (29, [53, 57, 60])
    c, g = (36, [52, 55, 60]), (31, [50, 55, 59])
    dm, e = (38, [53, 57, 62]), (40, [52, 56, 59])
    verse = [am, f, c, g, am, f, dm, e]
    chorus = [f, g, am, c, f, g, dm, e]
    riff = melody("""
        . 64 69 72 - 71 69 64 | 65 - 69 72 - 69 65 64 |
        67 . 67 72 76 74 72 - | 71 - 67 - . 62 64 67 |
        69 - . 72 71 69 64 69 | 72 - 74 76 - 74 72 69 |
        65 69 74 - 72 - 69 67 | 68 - - 71 76 - 74 71
    """)
    hook = melody("""
        72 - - 69 77 - 76 72 | 74 - 71 - - 67 71 74 |
        76 - - - 72 71 69 72 | 79 - - 76 74 72 67 - |
        69 72 77 - 81 - 79 77 | 79 - - 74 76 74 71 67 |
        69 74 77 - 76 74 72 69 | 71 - 68 - 64 - 68 71
    """)
    for bar in range(64):
        i, a, part = bar % 8, bar*4, bar//8
        wide = part in (2, 3, 6, 7)
        bridge = part == 4
        r, chord = (chorus if wide else verse)[i]
        line = (hook if wide else riff)[i]
        accent(s, a, bar)
        if bridge:
            s.wash(a, chord, 3.67, .155, "air")
            s.play("sub", a, r, 3.73, .49)
            s.tune(a, line, .38, "glass")
            for t in [0, .75, 2.5]:
                s.hit("kick", a+t, .74)
            s.hit("snare", a+2, .38)
            if i >= 4:
                s.tune(a, line, .21, "solo", -12)
                turn(s, a)
            continue
        for pos in ([0, 1, 2, 3] if wide else [0, .5, 1.75, 2.5, 3.5]):
            s.hit("kick", a+pos, 1.02 if pos % 1 == 0 else .78)
        for pos in (1, 3):
            s.hit("snare", a+pos, .95)
            s.hit("rim", a+pos+.021, .3, -.33)
        for j in range(8):
            s.hit("open" if wide and j % 2 else "hat", a+.5*j, .136, .45)
            n = r+12 if j in (3, 6) and not wide else r
            s.play("motor", a+.5*j, n, .425, .47)
        strokes = ([(0, 1.31), (1.5, .4), (2, 1.62)] if wide else
                   [(0, .28), (.5, .26), (1, .23), (1.75, .49), (2.5, .32), (3.5, .27)])
        guitars(s, a, r, strokes, .35)
        if i in (3, 7):
            turn(s, a)
        if wide:
            s.wash(a, chord, 3.75, .125)
            s.tune(a, line, .408, "lead")
            s.tune(a, line, .215, "axe", -12)
            if part in (3, 7):
                harmony(s, a, line, .218, "axe", [0, 2, 4, 5, 7, 9, 11])
            if part == 7:
                s.play("horn", a+1.5, chord[2], 2.23, .24, .39)
        else:
            s.tune(a, line, .472, "axe" if part != 1 else "pulse")
            for j in range(8):
                n = chord[[0, 2, 1, 2][j % 4]]+12
                s.play("pluck", a+j*.5+.25, n, .175, .157, .57*sin(j*2))
            if part == 5:
                s.tune(a, line, .205, "horn", -12)
    s.finish("flare")


def slipstream():
    # C# minor. Kick and bass answer each other in the holes of the break.
    s = Track(172, 64)
    cs, a6 = (37, [52, 56, 61, 63]), (33, [52, 57, 61, 64])
    b, fs = (35, [54, 59, 63, 66]), (30, [54, 57, 61, 64])
    e, gs = (40, [52, 56, 59, 64]), (32, [51, 56, 60, 63])
    chase = [cs, cs, a6, b, cs, e, fs, gs]
    sky = [a6, b, cs, e, a6, fs, b, gs]
    sync = melody("""
        . . 68 - 73 - - 75 76 - . 75 - 73 71 - | 68 - 64 68 - 73 75 - |
        76 - 73 69 - 68 69 73 | 71 - . 66 71 75 78 75 |
        73 - - 68 75 76 . 73 | 71 68 71 76 - 78 80 - |
        81 - 80 78 - 73 69 66 | 68 - . 72 75 - 72 68
    """)
    top = melody("""
        76 - - 73 81 - 80 76 | 78 - - 75 71 - 75 78 |
        80 - - - 76 75 73 68 | 71 - 76 - - . 71 68 |
        69 73 76 - - 80 81 80 | 78 - 76 73 - 69 73 76 |
        75 - 71 66 71 75 78 - | 80 - 75 - 72 - 68 -
    """)
    for bar in range(64):
        i, a, part = bar % 8, bar*4, bar//8
        lift = part in (2, 3, 6, 7)
        half = part in (0, 4)
        r, chord = (sky if lift else chase)[i]
        line = (top if lift else sync)[i]
        accent(s, a, bar)
        for pos in ([0, 1.75, 3.25] if half else
                    ([0, 1.5, 2.75, 3.5] if i % 2 else [0, 1.75, 2.5])):
            s.hit("kick", a+pos, 1.03)
        for pos in ([2] if half else [1, 3]):
            s.hit("snare", a+pos, .96)
            s.hit("rim", a+pos+.018, .42, .39)
        if not half:
            for t in (.75, 2.25, 3.75):
                s.hit("snare", a+t, .15, -.46)
        for j in range(16):
            if half and j % 2:
                continue
            s.hit("open" if j in (6, 14) else "hat", a+j*.25, .146 if j % 2 == 0 else .063, .54*sin(j))
        if i == 7:
            turn(s, a, 6)
        if half:
            s.wash(a, chord, 3.68, .156, "air")
            s.play("sub", a, r, 3.9, .56)
            s.tune(a, line, .47, "glass")
            if i >= 4:
                s.tune(a, line, .265, "pulse", -12)
        else:
            for t, dur, off in [(0, .66, 0), (.75, .39, 12), (1.5, .83, 0),
                                (2.5, .39, 0), (3, .23, 12), (3.5, .39, 7 if i != 7 else 0)]:
                s.play("reese", a+t, r+off, dur, .525 if not off else .312)
                s.play("sub", a+t, r, dur, .26)
            for j in (1, 4, 7, 10, 13):
                for k, n in enumerate(chord[:3]):
                    s.play("pluck", a+j*.25, n+12, .19, .152, (k-1)*.62)
            s.tune(a, line, .407, "reed" if lift else "pulse")
            if lift:
                s.wash(a, chord[:3], 3.5, .11)
                s.tune(a, line, .23, "pulse", -12)
            if part in (3, 5, 7):
                s.tune(a, line, .21, "glass")
            if part == 7:
                harmony(s, a, line, .189, "lead", [1, 3, 4, 6, 8, 9, 11])
    s.finish("slipstream")


def standard():
    # G minor, 12/8 march. The short calls leave room for a flute-like answer.
    s = Track(136, 56)
    gm, eb = (31, [50, 55, 58, 62]), (39, [51, 55, 58, 63])
    f, bb = (29, [53, 57, 60, 65]), (34, [53, 58, 62, 65])
    cm, d = (36, [51, 55, 60, 63]), (38, [54, 57, 60, 62])
    field = [gm, eb, bb, f, gm, cm, eb, d]
    flag = [bb, f, gm, eb, cm, gm, eb, d]
    call = melody("""
        67 - 69 70 - 74 79 - - 77 74 70 | 75 - 74 70 - 67 63 - - . . . |
        65 - 67 70 - 72 74 - - 77 - 74 | 72 - - 69 - 65 60 - - . 62 65 |
        67 - 70 74 - 77 79 - 77 74 - 70 | 72 - 75 79 - - 75 - 72 67 - 63 |
        67 - - 70 - 72 75 - - 74 - 72 | 69 - 66 62 - - . 62 66 69 - 74
    """)
    song = melody("""
        77 - - - - 74 70 - 74 77 - 79 | 81 - - 77 - 72 69 - - 72 - 77 |
        79 - - - 77 74 70 - - 74 - 77 | 75 - - - - 70 67 - - 70 - 67 |
        72 - 74 75 - - 79 - - 75 - 72 | 74 - - 70 - 67 62 - - 67 - 70 |
        75 - - 79 - 82 79 - 77 75 - 72 | 74 - - - - 69 66 - 69 74 - 69
    """)
    for bar in range(56):
        part, i, a = bar//8, bar % 8, 4*bar
        big = part in (2, 5, 6)
        calm = part == 3
        r, chord = (flag if big else field)[i]
        line = (song if big else call)[i]
        accent(s, a, bar)
        for j in range(12):
            k = [0, 1, 2, 3, 2, 1, 0, 2, 1, 3, 2, 1][j]
            if calm:
                s.play("keys", a+j/3, chord[k], .29, .17, .45*sin(j))
            else:
                s.play("bow", a+j/3, chord[k], .26, .29, .52 if j % 2 else -.48)
                if j % 3 == 2:
                    s.hit("ride" if big else "hat", a+j/3, .126, .48)
                if j in (0, 5, 6, 9, 11):
                    s.hit("floor", a+j/3, .64 if j % 3 == 0 else .43, -.32)
        s.play("sub", a, r, 3.8, .51)
        if calm:
            s.wash(a, chord[1:], 3.71, .134, "choir")
            s.tune(a, line, .348, "solo", -12)
            if i >= 4:
                s.hit("stomp", a, .82)
                s.hit("stomp", a+2, .71)
                turn(s, a, 6)
            continue
        for pos in (0, 2/3, 2, 8/3):
            s.hit("kick", a+pos, .95 if pos % 2 == 0 else .62)
        for pos in (1, 3):
            s.hit("march", a+pos, .96)
            s.hit("rim", a+pos+.04, .26, -.43)
        if i % 4 == 3:
            turn(s, a, 6)
        if big:
            s.wash(a, chord[1:], 3.65, .13)
            s.tune(a, line, .437, "solo")
            s.tune(a, line, .367, "horn", -12)
            if part == 6:
                harmony(s, a, line, .263, "reed", [0, 2, 3, 5, 7, 9, 10])
        else:
            s.tune(a, line, .43, "horn", -12 if part == 1 else 0)
            if part == 4:
                s.tune(a, line, .256, "axe", -12)
            if i in (1, 3):
                for j in range(3):
                    s.play("reed", a+3+j/3, chord[j]+12, .27, .29, .35, 1)
    s.finish("standard")


def arcflash():
    # E minor. Seven and nine sixteenths against the snare, then half-time.
    s = Track(164, 64)
    em, c = (28, [52, 55, 59]), (36, [52, 55, 60])
    d, b = (38, [50, 54, 57]), (35, [51, 54, 59])
    g, am = (31, [50, 55, 59]), (33, [52, 57, 60])
    riff = [em, em, c, d, em, g, am, b]
    rush = [c, d, em, g, c, am, d, b]
    bite = melody("""
        64 . 64 67 69 - 70 71 | . 64 67 69 - 67 64 . |
        60 64 67 - 72 - 71 67 | 69 - 66 62 66 69 72 - |
        71 . 67 64 62 64 67 69 | 71 - 74 79 - 74 71 67 |
        69 72 - 76 75 74 72 69 | 71 - 66 . 63 - 66 71
    """)
    solo = melody("""
        76 - - 72 67 72 76 79 | 81 - 78 - . 74 76 78 |
        79 - 76 71 - 67 71 76 | 74 - 71 - 67 . 71 74 |
        72 76 79 - 84 - 83 79 | 81 - 76 72 - 69 72 76 |
        78 - 81 - 78 76 74 69 | 71 - - 75 78 - 75 71
    """)
    for bar in range(64):
        part, i, a = bar//8, bar % 8, bar*4
        peak = part in (2, 3, 6, 7)
        pit = part == 4
        r, chord = (rush if peak else riff)[i]
        line = (solo if peak else bite)[i]
        accent(s, a, bar)
        if pit:
            hits = [0, 3, 6, 10, 12]
        elif peak:
            hits = [0, 2, 4, 6, 8, 10, 12, 14]
        else:
            hits = [0, 2, 4, 7, 9, 12, 14] if i % 2 == 0 else [0, 3, 5, 7, 10, 12, 15]
        for k, j in enumerate(hits):
            t = a+j*.25
            note = r if peak or k not in (3, 5) else r+7
            s.hit("kick", t, .88 if k % 2 == 0 else .63)
            s.play("motor", t, note, .38 if not pit else .57, .47)
            if not peak:
                guitars(s, t, note, [(0, .48 if pit else .28)], .437)
        for pos in ([2] if pit else [1, 3]):
            s.hit("snare", a+pos, 1.)
            s.stick("march", a+pos+.026, .42)
        if pit:
            s.hit("anvil", a+1.5, .39, -.48)
            s.play("roar", a, r, 2.11, .46)
            for pos in (2, 2.5, 3.25):
                s.play("pulse", a+pos, chord[1]+12, .14, .2, .43, 1)
            if i >= 6:
                turn(s, a, 8)
            continue
        for j in range(8):
            s.hit("ride" if peak else "hat", a+j*.5, .16, .45)
        if i in (3, 7):
            turn(s, a, 8)
        if peak:
            guitars(s, a, r, [(0, 1.62), (1.75, .35), (2.5, 1.26)], .38)
            s.wash(a, chord, 3.55, .127)
            s.tune(a, line, .481, "axe")
            s.tune(a, line, .237, "lead", -12)
            if part in (3, 7):
                harmony(s, a, line, .266, "axe", [0, 2, 4, 6, 7, 9, 11])
            if part == 7:
                s.tune(a, line, .19, "solo")
        elif part == 1:
            for t in (.75, 1.75, 2.5):
                s.play("horn", a+t, chord[1], .52, .37, -.33)
                s.play("horn", a+t, chord[2], .52, .32, .33)
        else:
            s.tune(a, line, .44, "pulse" if part == 0 else "axe")
            if part == 5:
                s.tune(a, line, .26, "reed", -12)
    s.finish("arcflash")


def aurora():
    # A major. Descending glass arpeggios under a rising melody.
    s = Track(142, 64)
    a6, fs = (33, [52, 57, 61, 64]), (30, [52, 57, 61, 66])
    d, e = (38, [54, 57, 62, 66]), (40, [52, 56, 59, 64])
    bm, cs = (35, [54, 59, 62, 66]), (37, [52, 56, 61, 64])
    tide = [fs, cs, d, a6, bm, fs, d, e]
    sky = [a6, e, fs, d, a6, bm, d, e]
    ripple = melody("""
        66 69 73 - . 69 68 66 | 64 - 68 71 73 - 71 68 |
        69 74 - 76 . 74 73 69 | 64 - 61 - . 64 68 69 |
        71 74 78 - . 76 74 71 | 73 76 78 - 81 - 80 76 |
        78 - . 74 73 69 73 74 | 76 - - 71 68 - 71 76
    """)
    hook = melody("""
        69 - 73 76 - - 73 69 | 71 - 76 80 - 76 73 71 |
        73 - 76 81 - - 80 76 | 78 - - 74 69 - . 66 |
        69 73 76 81 - 83 85 - | 83 - - 81 78 76 74 71 |
        74 76 78 - 81 - 78 74 | 76 - - - . 71 73 68
    """)
    for bar in range(64):
        part, i, a = bar//8, bar % 8, bar*4
        glide = part in (0, 4)
        lift = part in (2, 3, 6, 7)
        r, chord = (sky if lift else tide)[i]
        line = (hook if lift else ripple)[i]
        accent(s, a, bar)
        for j in range(16):
            k = [3, 2, 1, 2, 0, 2, 1, 2][j % 8]
            n = chord[k]+(12 if j % 8 in (0, 2, 3) else 0)
            if part == 4 and i < 4 and j % 2:
                continue
            s.play("glass" if glide or lift else "pluck", a+j*.25, n, .201,
                   .163 if lift else .224, .62*sin(j*1.4))
        if glide:
            s.wash(a, chord, 3.76, .145, "air")
            s.play("sub", a, r, 3.82, .41)
            s.tune(a, line, .35, "keys")
            if part == 0 or i >= 4:
                for t in (0, 2.5):
                    s.hit("kick", a+t, .82)
                s.hit("snare", a+2, .38)
            if i >= 4:
                s.tune(a, line, .197, "solo", -12)
                for j in range(4 if i < 7 else 8):
                    s.hit("snare", a+j*(1 if i < 7 else .5), .18+j*.032)
            continue
        for beat in range(4):
            t = a+beat
            s.hit("kick", t, 1.02)
            s.hit("open", t+.5, .173, .43)
            s.hit("hat", t+.75, .089, -.33)
            if beat % 2:
                s.hit("snare", t, .68)
                s.hit("rim", t+.031, .4, -.41)
            s.play("sub", t+.21, r, .72, .55)
            s.play("motor", t+.50, r+12, .38, .324)
            for k, n in enumerate(chord[:3]):
                s.play("lead", t+.47, n, .39, .126, (k-1)*.67)
        if i == 7:
            turn(s, a)
        if lift:
            s.wash(a, chord[1:], 3.68, .118)
            s.tune(a, line, .329, "lead")
            s.tune(a, line, .292, "pulse", -12)
            if part in (3, 7):
                harmony(s, a, line, .204, "solo", [1, 2, 4, 6, 8, 9, 11])
            if part == 7:
                s.tune(a, line, .175, "keys")
        else:
            s.tune(a, line, .368, "pulse" if part == 1 else "reed")
            if part == 5:
                s.tune(a, line, .26, "keys", -12)
    s.finish("aurora")


def horizon():
    # Reply to Eclipse. The same three notes open into a major third.
    s = Track(162, 72)
    d, a6 = (38, [54, 57, 62, 66]), (33, [52, 57, 61, 64])
    bm, g = (35, [54, 59, 62, 66]), (31, [55, 59, 62, 67])
    em, fs = (28, [52, 55, 59, 64]), (30, [54, 57, 61, 66])
    night = [bm, g, d, a6, em, bm, g, a6]
    day = [d, a6, bm, fs, g, d, em, a6]
    signal = melody("""
        62 69 74 - 78 - 76 74 | 73 - 69 - 64 . 69 73 |
        74 - 78 - 81 78 76 74 | 73 69 66 - - 69 73 76 |
        79 - - 78 74 71 74 79 | 81 - 78 76 74 - 69 66 |
        67 71 76 - 79 - 78 74 | 76 - - 73 69 - 73 69
    """)
    drive = melody("""
        71 74 78 - 76 74 . 71 | 67 71 74 79 - 78 74 - |
        69 - 66 69 - 74 76 78 | 76 - 73 69 64 - . 66 |
        67 71 76 - 74 - 71 67 | 66 71 74 - 78 - 76 74 |
        79 - 78 74 71 - 74 79 | 81 - - 76 73 69 64 69
    """)
    crown = melody("""
        78 - - 76 74 - 78 81 | 85 - - 83 81 - 76 73 |
        74 78 83 - 81 78 76 74 | 73 - 78 - - 76 73 69 |
        71 74 79 - 83 - 81 79 | 81 - 78 74 - 69 74 78 |
        79 - 76 71 67 71 76 79 | 81 - - - 76 73 69 64
    """)
    for bar in range(72):
        part, i, a = bar//8, bar % 8, bar*4
        full = part in (2, 3, 6, 7, 8)
        minor = part in (1, 4, 5)
        r, chord = (night if minor else day)[i]
        line = (drive if minor else crown if part in (3, 7) else signal)[i]
        accent(s, a, bar)
        if part == 4:
            s.wash(a, chord[1:], 3.81, .166, "choir")
            s.play("sub", a, r, 3.88, .49)
            s.tune(a, line, .42, "keys")
            for t in (0, 1.5, 2.5):
                s.hit("stomp", a+t, .77)
            if i >= 4:
                s.tune(a, line, .32, "horn", -12)
                turn(s, a, 6)
            continue
        for pos in ([0, .5, 1.5, 2, 2.5, 3.5] if full else [0, 1.5, 2.75]):
            s.hit("kick", a+pos, .96 if pos % 2 == 0 else .73)
        for pos in (1, 3):
            s.hit("march", a+pos, .84)
            s.stick("snare", a+pos+.023, .57)
        for j in range(8):
            s.play("motor", a+j*.5, r+12*(j in (5, 7)), .42, .414)
            s.hit("ride" if full else "hat", a+j*.5, .128, .47)
        for j in range(16):
            n = chord[[0, 1, 2, 3, 1, 2, 3, 2][j % 8]]
            s.play("bow", a+j*.25, n, .209, .24, -.57 if j % 2 else .57)
        if i in (3, 7):
            turn(s, a, 8 if i == 7 else 4)
        if full:
            guitars(s, a, r, [(0, .42), (.5, .82), (1.5, .39), (2, 1.72)], .313)
            s.wash(a, chord[:3], 3.74, .114)
            s.tune(a, line, .36, "axe" if part in (3, 6) else "solo")
            s.tune(a, line, .338, "horn", -12)
            if part >= 6:
                harmony(s, a, line, .215, "lead", [1, 2, 4, 6, 7, 9, 11])
            if part == 8:
                s.tune(a, line, .186, "bell")
        else:
            s.tune(a, line, .428, {0: "horn", 1: "reed", 5: "axe"}[part])
            s.play("strings", a, chord[2], 3.54, .18, -.45)
            if part == 5:
                guitars(s, a, r, [(0, .65), (1.5, .69), (3, .65)], .29)
    s.finish("horizon")


if __name__ == "__main__":
    tracks = {f.__name__: f for f in (flare, slipstream, standard, arcflash, aurora, horizon, eclipse)}
    for name in sys.argv[1:] or tracks:
        tracks[name]()
