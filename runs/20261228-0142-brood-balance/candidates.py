import json, sys
from pathlib import Path
W = Path(__file__).resolve().parents[2] / '.claude/skills'
sys.path.insert(0, str(W / 'balance/scripts'))
import fights, balance
S = 12
C = {'now': '',
 'numbers': 'skitter.scrap_value=8 stalker.scrap_value=16 brute.scrap_value=36',
 'blitz': 'skitter.max_speed=510 stalker.max_speed=405 brute.max_speed=255 skitter.max_health=55 stalker.max_health=135 brute.max_health=390 bite.damage=30 acid_spit.damage=48 scythes.damage=135',
 'blend': 'skitter.scrap_value=12 stalker.scrap_value=24 brute.scrap_value=54 skitter.max_health=45 stalker.max_health=115 brute.max_health=340 bite.damage=15 acid_spit.damage=24 scythes.damage=68 skitter.max_speed=410 stalker.max_speed=325 brute.max_speed=205'}
DEFENCE = {'light_tank': 4, 'sentry': 3, 'heavy_tank': 1}      # 410 scrap
WAVE = {'skitter': 5, 'stalker': 2, 'brute': 1}                # the shape of a late wave
out = {}
for name, words in C.items():
    c = balance.parse_changes(words.split()); u = fights.units(c)
    cells = fights.mixes('brood', 'core_guard', S, u, c)
    mean = balance.mean_score(cells); err = (sum(x['error']**2 for x in cells))**.5 / 9
    jobs, sizes = [], (1, 2, 3, 4, 5, 6)
    for k in sizes:
        jobs += fights.rounds({a: n * k for a, n in WAVE.items()}, DEFENCE, S)
    r = fights.run(jobs, c)
    # share of the defence that is left after a wave of k times WAVE
    left = [round(fights.statistics.fmean(x['left_b'] for x in r[i*S:(i+1)*S]), 2) for i in range(len(sizes))]
    out[name] = {'changes': c, 'mean': round(mean, 3), 'error': round(err, 3), 'mixes': cells, 'defence_left': dict(zip(sizes, left))}
    print(f'{name:8} mean {mean:+.2f} ± {err:.2f}', [f'{x["score"]:+.2f}' for x in cells], 'defence left after a wave x1..x6:', left, flush=True)
json.dump(out, open('candidates.json', 'w'))
