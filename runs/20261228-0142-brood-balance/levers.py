"""levers.py NAME=FACTOR... [-- NAME=FACTOR ...] : mean of the mixed armies per try."""
import sys
from pathlib import Path
W = Path(__file__).resolve().parents[2] / '.claude/skills'
sys.path.insert(0, str(W / 'balance/scripts'))
import fights, balance
NOW = fights.units()
N = {'damage': [('bite', 'damage', 10), ('acid_spit', 'damage', 16), ('scythes', 'damage', 45)],
     'health': [('skitter', 'max_health', 35), ('stalker', 'max_health', 90), ('brute', 'max_health', 260)],
     'speed': [('skitter', 'max_speed', 340), ('stalker', 'max_speed', 270), ('brute', 'max_speed', 170)],
     'cost': [('skitter', 'scrap_value', 20), ('stalker', 'scrap_value', 40), ('brute', 'scrap_value', 90)],
     'armour': [('bite', 'armor_multiplier', .4), ('acid_spit', 'armor_multiplier', .6)],
     'spit': [('acid_spit', 'projectile_range', 340)]}
def changes(words):
    out = {}
    for w in words:
        k, v = w.split('=')
        if k in N:
            for u, p, x in N[k]:
                out[f'{u}.{p}'] = out.get(f'{u}.{p}', x) * float(v)
        else:
            out[k] = float(v)
    for k in out:
        if k.endswith('scrap_value'): out[k] = round(out[k])
    return out
tries, cur = [], []
for w in sys.argv[1:] + ['--']:
    if w == '--': tries.append(cur); cur = []
    else: cur.append(w)
for t in tries:
    c = changes(t)
    cells = fights.mixes('brood', 'core_guard', 6, fights.units(c), c)
    print(f'{" ".join(t):40} mean {balance.mean_score(cells):+.2f}  ' + ' '.join(f'{x["score"]:+.2f}' for x in cells), f'  {sum(x["seconds"] for x in cells) / 9:.0f} s', flush=True)
