#!/usr/bin/env python3
"""Generates the maps of the campaign "First Contact" (world/campaign/*.tscn).

Each map is one mission (campaign/missions/*.tres): the player (Core Guard,
Blue) starts on the west, the Brood (Red) live in the east. A map lists its
size, relief, terrain, scrap fields, the player's starting base, the Brood
buildings and units, and the named markers its mission's steps use.
Edit the lists and run:  python3 tools/gen_campaign_maps.py
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from gen_map_02 import FORMS, TERRAIN, blob, node, vec  # noqa: E402

EXT = [
    ('Script', 'res://world/ground.gd', '1_grid'),
    ('Script', 'res://world/block.gd', '2_block'),
    ('Script', 'res://world/nav_region.gd', '3_nav'),
    ('PackedScene', 'res://buildings/foundry.tscn', '4_foundry'),
    ('Script', 'res://economy/scrap_field.gd', '5_field'),
    ('Script', 'res://systems/respawner.gd', '6_respawner'),
    ('PackedScene', 'res://units/tank.tscn', '7_tank'),
    ('PackedScene', 'res://units/harvester.tscn', '8_harvester'),
    ('Resource', 'res://data/ai/default_ai.tres', '9_ai'),
    ('Resource', 'res://data/ai/sentry_ai.tres', '10_sentry_ai'),
    ('PackedScene', 'res://world/match_systems.tscn', '12_systems'),
    ('Script', 'res://tutorial/tutorial_director.gd', '13_director'),
    ('Script', 'res://ui/mission_complete_screen.gd', '14_complete'),
    ('PackedScene', 'res://buildings/factory.tscn', '15_factory'),
    ('PackedScene', 'res://units/gun_tower.tscn', '16_tower'),
    ('PackedScene', 'res://units/brood/spawning_pit.tscn', '17_pit'),
    ('PackedScene', 'res://buildings/hive_core.tscn', '18_hive'),
    ('PackedScene', 'res://units/brood/gorger.tscn', '19_gorger'),
    ('Script', 'res://world/terrain/terrain_zone.gd', '20_zone'),
    ('Resource', 'res://data/terrain/rubble.tres', '21_rubble'),
    ('Resource', 'res://data/terrain/swamp.tres', '22_swamp'),
    ('Resource', 'res://data/terrain/lake.tres', '24_lake'),
    ('Script', 'res://world/terrain/height_feature.gd', '30_height'),
]

# Each map: name, half size, the player's Foundry (position, deployed?), extra
# units of the player (scene id, position), relief/terrain/fields (as in
# gen_map_02), Brood pits (position, spawner settings), the Hive Core,
# Gorgers, and markers.
MAPS = {
    'mission_01': dict(
        title='Silent Survey', half=(1600, 1000),
        foundry=((-1300, 150), True),
        harvesters=[(-1120, 330)],
        player=(-1120, -60),
        items=[
            ('RidgeWest', 'ridge', (-500, -420), dict(to=(0, 360), r=120, h=150)),
            ('RocksNorth', 'hill', (-150, -820), dict(r=170, h=110)),
            ('RiseEast', 'hill', (900, 200), dict(r=360, h=60)),
            ('RidgeEast', 'ridge', (1150, -500), dict(to=(250, -120), r=120, h=160)),
            ('RubbleWash', 'zone', (250, -380), dict(type='rubble', r=150, seed=11)),
            ('SwampSouth', 'zone', (-200, 600), dict(type='swamp', r=220, seed=12, squash=0.7)),
            ('FieldNorth', 'field', (300, -650), dict(pieces=16, radius=140)),
            ('FieldSouth', 'field', (-650, 700), dict(pieces=6, radius=90)),
        ],
        markers={'NorthField': (300, -650), 'Ambush': (520, -420), 'GorgerFrom': (1400, -760),
                 'RaidFrom': (1400, 560), 'Home': (-1300, 150)},
    ),
    'mission_02': dict(
        title='Dig In', half=(2200, 1400),
        foundry=((-1950, 0), False),
        harvesters=[(-1800, 260)],
        player=(-1780, -120),
        items=[
            ('Plateau', 'mesa', (-1250, 0), dict(r=260, h=60, flank=0.3)),
            ('PlateauRampW', 'ramp', (-1400, 0), dict(to=(-260, 0), r=120, h=60)),
            ('PlateauRampE', 'ramp', (-1100, 0), dict(to=(260, 0), r=120, h=60)),
            ('RidgeNorth', 'ridge', (-300, -700), dict(to=(500, -250), r=140, h=170)),
            ('RidgeSouth', 'ridge', (-300, 600), dict(to=(450, 300), r=140, h=170)),
            ('HillCentre', 'hill', (500, 0), dict(r=300, h=80)),
            ('RubbleNE', 'zone', (1300, -900), dict(type='rubble', r=200, seed=21)),
            ('SwampSE', 'zone', (900, 900), dict(type='swamp', r=240, seed=22, squash=0.6)),
            ('FieldWest', 'field', (-1700, -750), dict(pieces=10, radius=110)),
            ('FieldEast', 'field', (-500, 750), dict(pieces=12, radius=120)),
        ],
        markers={'Plateau': (-1250, 0), 'EastField': (-500, 750), 'WaveNE': (2000, -1200),
                 'WaveSE': (2000, 1200), 'Home': (-1950, 0)},
    ),
    'mission_03': dict(
        title='Spreading', half=(2400, 1500),
        foundry=((-2000, 0), True),
        factory=(-1750, 420),
        harvesters=[(-1820, 220), (-1820, -230)],
        towers=[(-700, -60)],
        player=(-1800, -420),
        items=[
            ('RuinRise', 'hill', (-700, 0), dict(r=260, h=50)),
            ('RidgeMidN', 'ridge', (0, -500), dict(to=(300, 0), r=130, h=160)),
            ('RidgeMidS', 'ridge', (100, 450), dict(to=(250, 0), r=130, h=160)),
            ('PeakEast', 'hill', (1500, -450), dict(r=220, h=140)),
            ('RubbleRuin', 'zone', (-700, 120), dict(type='rubble', r=160, seed=31)),
            ('LakeEast', 'zone', (1350, 600), dict(type='lake', r=180, seed=32)),
            ('FieldHome', 'field', (-1900, -650), dict(pieces=10, radius=110)),
            ('FieldMidN', 'field', (-400, -950), dict(pieces=12, radius=120)),
            ('FieldMidS', 'field', (-300, 950), dict(pieces=12, radius=120)),
            ('FieldEast', 'field', (1250, -50), dict(pieces=14, radius=130)),
        ],
        pits=[('PitNorth', (700, -750), dict(target='')), ('PitSouth', (900, 800), dict(target=''))],
        gorgers=[(820, -560), (1000, 640)],
        markers={'PitC': (-250, -900), 'Expand1': (1900, 0), 'Expand2': (-150, 950), 'Expand3': (1250, 280),
                 'Expand4': (300, 0), 'Expand5': (1900, -900), 'Expand6': (1900, 950), 'Outpost': (-700, -60),
                 'Home': (-2000, 0)},
    ),
    'mission_04': dict(
        title='Burn the Hive', half=(3200, 2000),
        foundry=((-2900, 0), False),
        harvesters=[(-2750, 260), (-2750, -260)],
        player=(-2700, -500),
        items=[
            ('WallNorth', 'ridge', (1400, -2000), dict(to=(0, 1050), r=150, h=260)),
            ('WallMid', 'ridge', (1400, -380), dict(to=(0, 760), r=150, h=260)),
            ('WallSouth', 'ridge', (1400, 950), dict(to=(0, 1050), r=150, h=260)),
            ('RiseHome', 'hill', (-2600, 0), dict(r=420, h=55)),
            ('HillMidN', 'hill', (-500, -700), dict(r=300, h=90)),
            ('HillMidS', 'hill', (-500, 750), dict(r=300, h=90)),
            ('RidgeCentre', 'ridge', (300, -250), dict(to=(0, 500), r=130, h=150)),
            ('SwampCentre', 'zone', (-1300, 0), dict(type='swamp', r=260, seed=41, squash=0.7)),
            ('RubblePassN', 'zone', (1100, -700), dict(type='rubble', r=160, seed=42)),
            ('RubblePassS', 'zone', (1100, 700), dict(type='rubble', r=160, seed=43)),
            ('LakeHive', 'zone', (2500, -1300), dict(type='lake', r=240, seed=44)),
            ('FieldHomeA', 'field', (-2600, -950), dict(pieces=10, radius=110)),
            ('FieldHomeB', 'field', (-2600, 950), dict(pieces=8, radius=100)),
            ('FieldMidN', 'field', (-800, -1250), dict(pieces=14, radius=130)),
            ('FieldMidS', 'field', (-800, 1250), dict(pieces=14, radius=130)),
            ('FieldCentre', 'field', (0, 0), dict(pieces=12, radius=120)),
            ('FieldHive', 'field', (2300, 700), dict(pieces=14, radius=130)),
        ],
        pits=[('PitPassN', (1000, -700), dict(units='brute', wave=1, interval=60, cap=2, first=120, target='')),
              ('PitPassS', (1000, 700), dict(units='brute', wave=1, interval=60, cap=2, first=150, target=''))],
        hive=((2600, 0), dict(units='skitter,stalker,skitter', wave=3, interval=50, cap=8, first=90, target='')),
        gorgers=[(2300, 450)],
        markers={'HiveCore': (2450, 0), 'HiveMaw': (2320, 0), 'PassN': (1400, -700), 'PassS': (1400, 700), 'Home': (-2900, 0)},
    ),
}


def spawner_lines(p):
    """Overrides of a BroodSpawner child (instanced scene) from params p."""
    lines = []
    if 'units' in p:
        lines.append('units = PackedStringArray(%s)' % ', '.join('"%s"' % k for k in p['units'].split(',')))
    for key, prop in (('wave', 'wave_size'), ('interval', 'interval'), ('cap', 'cap'), ('first', 'first_delay')):
        if key in p:
            lines.append('%s = %s' % (prop, p[key]))
    if p.get('target'):
        lines.append('target_marker = "%s"' % p['target'])
    return lines


def build(key, m):
    hw, hh = m['half']
    out = ['[gd_scene load_steps=%d format=3]\n' % (len(EXT) + 1)]
    out += ['[ext_resource type="%s" path="%s" id="%s"]' % e for e in EXT]
    out.append('')
    area = 'Rect2(%d, %d, %d, %d)' % (-hw, -hh, 2 * hw, 2 * hh)
    out.append('[node name="%s" type="Node2D"]\n' % ''.join(w.capitalize() for w in key.split('_')))
    out.append(node('Ground', 'Node2D', '.', ['script = ExtResource("1_grid")', 'area = ' + area]))
    items = m['items']
    out.append('[node name="Heights" type="Node2D" parent="."]\n')
    for name, kind, (x, y), p in items:
        if kind in FORMS:
            lines = ['position = ' + vec(x, y), 'script = ExtResource("30_height")', 'form = %d' % FORMS[kind],
                     'radius = %g' % p['r'], 'height = %g' % p['h']]
            if 'to' in p:
                lines.append('to = ' + vec(*p['to']))
            if 'flank' in p:
                lines.append('flank = %g' % p['flank'])
            out.append(node(name, 'Node2D', 'Heights', lines))

    def zone_lines(p):
        pts = blob(p['r'], p['seed'], p.get('squash', 1.0))
        return ['script = ExtResource("20_zone")', 'type = ExtResource("%s")' % TERRAIN[p['type']],
                'polygon = PackedVector2Array(%s)' % ', '.join('%d, %d' % q for q in pts)]

    out.append('[node name="Terrain" type="Node2D" parent="."]\n')
    for name, kind, (x, y), p in items:
        if kind == 'zone' and p['type'] != 'lake':
            out.append(node(name, 'Node2D', 'Terrain', ['position = ' + vec(x, y)] + zone_lines(p)))
    out.append(node('Nav', 'NavigationRegion2D', '.', ['script = ExtResource("3_nav")', 'bounds = ' + area]))
    out.append('[node name="Walls" type="Node2D" parent="Nav"]\n')
    walls = [('North', (0, -hh - 32), (2 * hw + 128, 64)), ('South', (0, hh + 32), (2 * hw + 128, 64)),
             ('West', (-hw - 32, 0), (64, 2 * hh)), ('East', (hw + 32, 0), (64, 2 * hh))]
    for name, (x, y), (w, h) in walls:
        out.append(node(name, 'StaticBody2D', 'Nav/Walls', ['position = ' + vec(x, y), 'script = ExtResource("2_block")',
                                                             'size = ' + vec(w, h), 'style = 1']))
    out.append('[node name="Terrain" type="Node2D" parent="Nav"]\n')
    for name, kind, (x, y), p in items:
        if kind == 'zone' and p['type'] == 'lake':
            out.append(node(name, 'Node2D', 'Nav/Terrain', ['position = ' + vec(x, y)] + zone_lines(p)))
    out.append('[node name="Bases" type="Node2D" parent="Nav"]\n')
    (fx, fy), deployed = m['foundry']
    out.append('[node name="BlueFoundry" parent="Nav/Bases" instance=ExtResource("4_foundry")]\nposition = %s\n%s'
               % (vec(fx, fy), 'start_deployed = true\n' if deployed else ''))
    if 'factory' in m:
        out.append('[node name="BlueFactory" parent="Nav/Bases" instance=ExtResource("15_factory")]\nposition = %s\nstart_deployed = true\n'
                   % vec(*m['factory']))
    for name, (x, y), p in m.get('pits', []):
        out.append('[node name="%s" parent="Nav/Bases" instance=ExtResource("17_pit")]\nposition = %s\nteam = 2\n' % (name, vec(x, y)))
        lines = spawner_lines(p)
        if lines:
            out.append('[node name="BroodSpawner" parent="Nav/Bases/%s"]\n%s\n' % (name, '\n'.join(lines)))
    if 'hive' in m:
        (x, y), p = m['hive']
        out.append('[node name="HiveCore" parent="Nav/Bases" instance=ExtResource("18_hive")]\nposition = %s\nteam = 2\n'
                   'exit_offset = Vector2(-120, 0)\nrally_offset = Vector2(-240, 0)\n' % vec(x, y))
        out.append('[node name="BroodSpawner" parent="Nav/Bases/HiveCore"]\n%s\n' % '\n'.join(spawner_lines(p)))
    out.append('[node name="Scrap" type="Node2D" parent="."]\n')
    for name, kind, (x, y), p in items:
        if kind == 'field':
            out.append(node(name, 'Node2D', 'Scrap', ['position = ' + vec(x, y), 'script = ExtResource("5_field")',
                                                       'max_pieces = %d' % p['pieces'], 'radius = %.1f' % p['radius']]))
    out.append('[node name="Spawns" type="Node2D" parent="."]\n')
    out.append(node('PlayerSpawn', 'Marker2D', 'Spawns', ['position = ' + vec(*m['player']), 'script = ExtResource("6_respawner")',
                                                          'unit_scene = ExtResource("7_tank")', 'controller_kind = 1']))
    for i, pos in enumerate(m.get('harvesters', [])):
        out.append(node('BlueHarvester%d' % (i + 1), 'Marker2D', 'Spawns', [
            'position = ' + vec(*pos), 'script = ExtResource("6_respawner")', 'unit_scene = ExtResource("8_harvester")',
            'controller_kind = 2', 'ai_profile = ExtResource("9_ai")', 'respawn = false']))
    for i, pos in enumerate(m.get('towers', [])):
        out.append(node('BlueTower%d' % (i + 1), 'Marker2D', 'Spawns', [
            'position = ' + vec(*pos), 'script = ExtResource("6_respawner")', 'unit_scene = ExtResource("16_tower")',
            'controller_kind = 2', 'ai_profile = ExtResource("10_sentry_ai")', 'respawn = false']))
    for i, pos in enumerate(m.get('gorgers', [])):
        out.append(node('Gorger%d' % (i + 1), 'Marker2D', 'Spawns', [
            'position = ' + vec(*pos), 'script = ExtResource("6_respawner")', 'unit_scene = ExtResource("19_gorger")',
            'team = 2', 'controller_kind = 2', 'ai_profile = ExtResource("9_ai")', 'respawn = false']))
    out.append('[node name="Markers" type="Node2D" parent="."]\n')
    for name, pos in m['markers'].items():
        out.append(node(name, 'Marker2D', 'Markers', ['position = ' + vec(*pos)]))
    out.append('[node name="MatchSystems" parent="." instance=ExtResource("12_systems")]\nmap_bounds = %s\n' % area)
    out.append(node('TutorialDirector', 'Node', '.', ['script = ExtResource("13_director")', 'campaign = true']))
    out.append(node('MissionCompleteScreen', 'CanvasLayer', '.', ['script = ExtResource("14_complete")']))
    return '\n'.join(out)


if __name__ == '__main__':
    root = Path(__file__).parent.parent / 'world' / 'campaign'
    root.mkdir(parents=True, exist_ok=True)
    for key, m in MAPS.items():
        (root / ('%s.tscn' % key)).write_text(build(key, m))
        pieces = sum(p['pieces'] for _, k, _, p in m['items'] if k == 'field')
        print('world/campaign/%s.tscn (%s): %d scrap pieces' % (key, m['title'], pieces))
