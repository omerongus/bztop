"""Rocket Tank against each unit, and mixed armies, for candidate numbers.
usage: sweep.py ROUNDS [NAME: UNIT.NUMBER=VALUE ...]..."""
import json, statistics, sys
from pathlib import Path
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1] / '.claude/skills/balance/scripts'))
import fights, balance
S = int(sys.argv[1])
FOES = {'brute': (6, 9), 'skitter': (5, 33), 'stalker': (5, 17), 'heavy_tank': (8, 7), 'light_tank': (5, 8)}
file = HERE / 'result.json'
out = json.loads(file.read_text()) if file.exists() else {}
for option in sys.argv[2:]:
    name, _, words = option.partition(':')
    c = balance.parse_changes(words.split())
    jobs = []
    for foe, (n, m) in FOES.items():
        jobs += fights.rounds({'rocket_tank': n}, {foe: m}, S)
    r = fights.run(jobs, c)
    row = {f: round(statistics.fmean(x['left_a'] - x['left_b'] for x in r[i*S:(i+1)*S]), 2) for i, f in enumerate(FOES)}
    mix = balance.mean_score(fights.mixes('brood', 'core_guard', S, fights.units(c), c))
    out[name.strip()] = {'rounds': S, 'changes': c, 'duels': row, 'brood_vs_core': round(mix, 3)}
    print(f'{name:18}', row, f'brood mix {mix:+.2f}', flush=True)
file.write_text(json.dumps(out, indent=1))
