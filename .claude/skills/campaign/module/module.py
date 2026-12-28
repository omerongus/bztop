"""The Campaign page: the missions as the player lives them, and what the bot
lived in them."""
import threading

import campaign

playing = threading.Lock()                      # one run of the page at once


def missions(q):
    data = campaign.read()
    found = campaign.warnings(data)
    fresh = campaign.news(data)
    return {'title': data['title'], 'runs': campaign.saved(), 'missions': [
        {**{k: m[k] for k in ('file', 'title', 'briefing', 'outro', 'scrap',
                              'map', 'listed')},
         'new': [name for kind, name in fresh[n] if kind != 'build'],
         'speakers': campaign.speakers(m),
         'warnings': [{'step': s, 'text': t}
                      for number, s, t in found if number == n + 1],
         'steps': [{**{k: s[k] for k in ('text', 'goal', 'goal_arg',
                                         'goal_count', 'marker', 'action',
                                         'build')},
                    'wave': campaign.wave(s, data),
                    'threat': campaign.threat(s, data),
                    'waits': s['goal'] in campaign.WAITS}
                   for s in m['steps']]}
        for n, m in enumerate(data['missions'])]}


def run(q):
    """What the bot lived: {file: its numbers}."""
    data = campaign.load(q['name'])
    old = campaign.load(q['against']) if q.get('against') else None
    result = {}
    for name, group in campaign.by_mission(data['plays']).items():
        times = [campaign.step_times(p) for p in group]
        result[name] = {
            'plays': len(group), 'won': sum(p['won'] for p in group),
            'numbers': campaign.middle(group),
            'times': [campaign.statistics.median(
                [t[i] for t in times if len(t) > i])
                for i in range(max(map(len, times)))],
            # Of one play, not a mean: what a mission felt like.
            'samples': group[0]['samples']}
    return {'missions': result, 'verdicts': campaign.verdicts(data['plays']),
            'text': campaign.results_text(data, old)}


def play(q):
    with playing:
        data = campaign.read()
        chosen = campaign.pick(data, [q['mission']] if q['mission'] else [])
        plays = campaign.play(chosen, int(q['seeds']))
        return {'name': campaign.fights.save_run('page', {'plays': plays},
                                                 campaign.KIND)}


GET = {'missions': missions, 'run': run}
POST = {'play': play}
