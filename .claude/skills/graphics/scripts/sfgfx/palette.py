"""Colours. One ramp per material, dark to light. Shadows lean cool, highlights lean warm."""
import math


def ramp(text):
    return [tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) for h in text.split()]


RAMPS = {k: ramp(v) for k, v in dict(
    hull='1d2320 343d31 566048 828a62 b9b98a', steel='23272e 434a52 6d757a 9ea4a0 dcdccb',
    dark='121519 1f2428 30373a 485150 6b7469', rust='2a1518 4f2620 7f3f27 b0622f d9934a',
    hazard='3a2416 6f461b b07a24 e6ae3a ffe07a', concrete='1f2226 34383a 4d524f 6b6f66 8f9282',
    deck='171b1f 262c2f 383f3f 4e5651 6c7468', bone='5a5348 8c8468 bdb48c e3dbb2 fff9dc',
    tarp='23231c 3c3a29 5b5638 817a4c aca36a', scrap='3a1a16 6e3320 a9552a dc8a3c ffc878',
    scrap2='54301e 8f5a2b c98f42 f2c468 fff0b4', char='0c0c10 17161a 262327 3a3533 544c45',
    soil='14110f 1f1a16 2c251e 3a3126 4a3f30', scorch='0b0a0c 0f0d0e 141112 191515 1f1a19',
    rock0='0c0d14 161821 24262f 363840 4d4e52', rock1='11121a 1f2029 31333c 484a51 64645f',
    rock2='171821 292b34 3f4149 5b5c60 7c7a72').items()}
TEAM = {'blue': ramp('101c44 1c3c86 2f6ccb 5aa6f2 b4e2ff'), 'red': ramp('360e18 701a1c b23022 ea5a38 ffa878')}
TEAM_LIGHT = {'blue': ramp('8fe0ff 3f9cff'), 'red': ramp('ff9a7c ff4a30')}      # bright, deep
LIGHTS = {k: ramp(v)[0] for k, v in dict(amber='ffcf5a', molten='ff8e2a', core='ffd479', ember='ff7a2c', heat='ff8a34',
                                         white='fff6d8', eye='5cf59a').items()}
TEAM_LIT = ('tlight', 'tcoil')
# Template team: the team paint drawn in marker colours the game swaps for any colour (view/top_down/shaders/
# team_paint.gdshader). Five ramp shades, the same five worn (chipped paint is darker), the bright and deep light.
TEMPLATE = 'template'
KEY_RAMP = [(8 * i + 1, 254, 1) for i in range(5)]
KEY_WORN = [(8 * i + 1, 253, 1) for i in range(5)]
MARKERS = set(KEY_RAMP) | set(KEY_WORN)
KEY_LIGHT = {'bright': (1, 252, 1), 'deep': (1, 251, 1)}
PIT = ramp('0a0c10')[0]
OUTLINE = (5, 6, 11)
STRIPE = ramp('1b1a1e')[0]
CHIP_PRIMER, CHIP_METAL = ramp('7a4430')[0], ramp('a9a595')[0]
GROUND = {k: ramp(v) for k, v in dict(
    plain='08090f 0e1018 151821 1d212b 272c36 343943', blue='0a1226 102145 183a73 2558a4 3f86d6 7cc0f5',
    red='1a0810 34101a 5c1a20 8c2a26 c24a34 ee8a62', warm='16120f 2a2119 463724 6b5432 967a48 c6a86a').items()}

MATERIALS = (list(RAMPS) + ['team', 'pit', 'bladed', 'bolt'] + list(TEAM_LIT) + list(LIGHTS))
# The Brood: glossy chitin (a sharp specular top step) and wet flesh. Appended so the older ids stay put.
BROOD_RAMPS = {k: ramp(v) for k, v in dict(chitin='070a09 142019 26372f 41594f 8fb0a2',
                                           flesh='17140b 2c2715 4a4123 6e6234 9c8e56',
                                           cranium='24221f 4a4740 78746a a8a396 d6d0c0',
                                                creep='040306 0a070c 120d17 1d1624 30273c').items()}
RAMPS.update(BROOD_RAMPS)
# Living skin in the team's colour: the team ramp, but it never chips down to metal like paint does.
MATERIALS += list(BROOD_RAMPS) + ['hide', 'glowhide']   # glowhide: hide that also glows, and breathes
ID = {m: i + 1 for i, m in enumerate(MATERIALS)}        # 0 = empty
TEAM_PAINT = ('team', 'hide', 'glowhide')
PAINTED = ('team', 'hull', 'hazard')                    # these chip and get dirty

# The glow of anything with glowhide swells and fades like breath: seconds per breath, dimmest, brightest. Exported
# with the sprites, so the game and the previews agree.
BREATH = (3.6, .1, 1.0)


def breath(seconds, period=BREATH[0], low=BREATH[1], high=BREATH[2]):
    """How strong the glow is at that moment; UnitVisual.breath() in the game does the same."""
    return low + (high - low) * (.5 - .5 * math.cos(math.tau * seconds / period))


# Scanner look: brightness level 0-4 per material, then one ramp per side.
SCAN_LEVEL = dict(team=3.7, hide=3.0, glowhide=3.0, hull=2.35, steel=3.5, dark=1.35, pit=0, rust=1.9, hazard=2.9, concrete=1.5, deck=1.35,
                  bone=4, tarp=1.8, bolt=2, char=1.2, bladed=.6, scrap=3.2, scrap2=4, soil=.8, scorch=.2,
                  rock0=.85, rock1=1.35, rock2=1.9, chitin=1.5, flesh=2.4, cranium=3.6, creep=.6, tcoil=1.5, tlight=4, amber=4, molten=4, ember=4, heat=4,
                  white=4, eye=4, core=4)
SCAN = {'friend': ramp('020805 0a2615 1a6034 42ba64 aaffba'), 'enemy': ramp('0e0702 4a2208 a85412 f69628 ffe496'),
        'scrap': ramp('040907 2c3e38 6e8c80 c4e0d2 fafffa')}

# Smooth look (target camera, unit cards): plain colours, lit continuously.
SMOOTH = dict(hull=(104, 106, 82), steel=(128, 128, 118), dark=(54, 55, 49), pit=(12, 12, 11), bladed=(20, 20, 20),
              rust=(120, 68, 38), hazard=(196, 144, 44), concrete=(92, 89, 78), deck=(74, 75, 66), bone=(204, 196, 168),
              tarp=(96, 88, 60), scrap=(176, 102, 46), scrap2=(200, 146, 78), char=(52, 47, 43), soil=(64, 50, 36),
              scorch=(18, 16, 14), rock0=(80, 62, 45), rock1=(98, 77, 56), rock2=(116, 93, 69), bolt=(84, 85, 76),
              chitin=(28, 32, 44), flesh=(118, 38, 52), cranium=(170, 180, 182), creep=(22, 14, 28))
SMOOTH_TEAM = {'blue': (58, 112, 182), 'red': (190, 56, 38)}


def assert_no_marker_clash():
    """A marker colour in ordinary art would be recoloured by the game."""
    seen = {tuple(c) for ramps in (RAMPS.values(), GROUND.values(), SCAN.values(), TEAM.values()) for r in ramps for c in r}
    seen |= {PIT, OUTLINE, STRIPE, CHIP_PRIMER, CHIP_METAL, *LIGHTS.values()}
    clash = seen & (MARKERS | set(KEY_LIGHT.values()))
    assert not clash, f'marker colours used by the art: {clash}'


assert_no_marker_clash()
