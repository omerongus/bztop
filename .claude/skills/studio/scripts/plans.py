"""Plans: jobs that an agent proposes and the owner starts.

A plan: {id, by, why, created, state, items}. state: proposed, started, over
or refused. An item: {title, agent, goal, done, after, task, state, job}.
after: numbers (from 1) of the items that must be accepted before; task: its
number in TODO.md. state: waiting, started or removed.
"""
import threading
import time

import places

LONGEST = 12                                    # items of one plan
FINAL = ('accepted', 'dropped')


class Plans:
    def __init__(self):
        self.lock = threading.RLock()
        self.all = places.read(self._file(), [])

    @staticmethod
    def _file():
        return places.LOCAL / 'plans.json'

    def write(self):
        places.write(self._file(), self.all)

    def find(self, number):
        for plan in self.all:
            if plan['id'] == number:
                return plan
        raise ValueError(f'There is no plan {number}.')

    def add(self, by, why, items, people):
        """A new proposal. It replaces the one this agent made before, if the
        owner has not started it."""
        ready = [_item(i, n, people) for n, i in enumerate(items, 1)]
        if not 0 < len(ready) <= LONGEST:
            raise ValueError(f'A plan has 1 to {LONGEST} jobs.')
        with self.lock:
            for old in self.all:
                if old['by'] == by and old['state'] == 'proposed':
                    old['state'] = 'refused'
            number = max((p['id'] for p in self.all), default=0) + 1
            self.all.append({'id': number, 'by': by, 'why': why.strip(),
                             'created': int(time.time()), 'state': 'proposed',
                             'items': ready})
            self.write()
        return number

    def start(self, number, items, people):
        """items: as the owner left them, all of them; {'keep': False} for
        one that is not wanted."""
        with self.lock:
            plan = self.find(number)
            if plan['state'] != 'proposed':
                raise ValueError('This plan does not wait any more.')
            if len(items) != len(plan['items']):
                raise ValueError('The plan changed. Look at it again.')
            ready = []
            for n, (new, old) in enumerate(zip(items, plan['items']), 1):
                item = _item({**old, **new}, n, people)
                if not new.get('keep', True):
                    item['state'] = 'removed'
                ready.append(item)
            if all(i['state'] == 'removed' for i in ready):
                raise ValueError('Nothing is left of the plan.')
            plan.update(items=ready, state='started')
            self.write()

    def refuse(self, number):
        with self.lock:
            self.find(number)['state'] = 'refused'
            self.write()

    def change(self, number, n, **what):
        with self.lock:
            self.find(number)['items'][n - 1].update(what)
            self.write()

    # --- What comes next ----------------------------------------------------

    @staticmethod
    def due(plan, jobs):
        """[(number, item)] of the jobs that can start now."""
        def solved(n):
            before = plan['items'][n - 1]
            return before['state'] == 'removed' or jobs.get(
                before['job'], {}).get('state') == 'accepted'
        return [(n, i) for n, i in enumerate(plan['items'], 1)
                if i['state'] == 'waiting' and all(map(solved, i['after']))]

    @staticmethod
    def finished(plan, jobs):
        return all(i['state'] == 'removed'
                   or jobs.get(i['job'], {}).get('state') in FINAL
                   for i in plan['items'])

    @staticmethod
    def brief(plan, n, jobs):
        """The first message of a job."""
        item = plan['items'][n - 1]
        lines = [item['goal']]
        if item['done']:
            lines.append(f'Done when: {item["done"]}')
        if item['task']:
            lines.append(f'This is task {item["task"]} of TODO.md.')
        for before in item['after']:
            job = jobs.get(plan['items'][before - 1]['job'])
            if job:
                lines.append(f'Before this, and already in your copy: '
                             f'{job["title"]}.\n{job["report"]}')
        if plan['why']:
            lines.append(f'It is part of a plan: {plan["why"]}')
        return '\n\n'.join(lines)

    @staticmethod
    def summary(plan, jobs):
        """For who proposed it, at the end."""
        lines = ['Your plan is over.']
        for i in plan['items']:
            job = jobs.get(i['job'])
            state = job['state'] if job else 'removed by the owner'
            lines.append(f'- {i["title"]} ({i["agent"]}'
                         + (f', task {i["task"]}' if i['task'] else '')
                         + f'): {state}.' + (f' {job["report"]}' if job
                                             and state == 'accepted' else ''))
        return '\n'.join([*lines, 'Bring TODO.md up to date, and say in two '
                          'lines what you recommend next.'])


def _item(given, number, people):
    title = str(given.get('title') or '').strip()
    goal = str(given.get('goal') or '').strip()
    if not title or not goal:
        raise ValueError(f'Job {number} needs a title and a goal.')
    if not people.get(given.get('agent'), {}).get('copy'):
        able = ', '.join(n for n, p in people.items() if p['copy'])
        raise ValueError(f'Job {number}: "{given.get("agent")}" does not work '
                         f'in jobs. These do: {able}.')
    after = sorted({int(n) for n in given.get('after') or []})
    if any(not 0 < n < number for n in after):
        raise ValueError(f'Job {number} can only come after jobs listed '
                         'before it.')
    return {'title': title, 'agent': given['agent'], 'goal': goal,
            'done': str(given.get('done') or '').strip(), 'after': after,
            'task': str(given.get('task') or '').strip(), 'state': 'waiting',
            'job': ''}
