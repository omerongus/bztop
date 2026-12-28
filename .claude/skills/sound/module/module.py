"""The Sounds page: hear every effect, now, before and with other numbers."""
import base64
import io
import wave

import game
import sounds

kept = {}                                       # version stamp -> its sounds


def library(version=''):
    # Drawn and measured once for each state of the game's sounds.
    stamp = game.commit(version) if version else str(
        (game.ROOT / sounds.LIBRARY).stat().st_mtime_ns)
    if stamp not in kept:
        if len(kept) > 6:
            kept.clear()
        kept[stamp] = sounds.render(version=version)
    return kept[stamp]


def setup(q):
    now, places = library(), sounds.used()
    measured = {n: sounds.measure(s) for n, s in now.items()}
    odd = sounds.warnings(measured)
    return {'sounds': [{'name': n, 'numbers': now[n]['numbers'], **m,
                        'odd': odd.get(n, []), 'used': places.get(n, [])}
                       for n, m in measured.items()]}


def _wav(sound):
    """As it is played: with its volume."""
    out = io.BytesIO()
    x = sound['samples'] * 10 ** (sound['numbers']['volume_db'] / 20)
    with wave.open(out, 'wb') as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(sound['rate'])
        f.writeframes((x.clip(-1, 1) * 32767).astype('<i2').tobytes())
    return base64.b64encode(out.getvalue()).decode()


def hear(q):
    """One sound now, before this work and with the numbers tried."""
    name = q['name']
    changes = {f'{name}.{k}': float(v) for k, v in q['changes'].items()}
    rows = {'before': library('HEAD').get(name), 'now': library().get(name)}
    if changes:
        rows['tried'] = sounds.render([name], changes)[name]
    rows = {k: s for k, s in rows.items() if s}
    picture = io.BytesIO()
    sounds.draw(rows).save(picture, 'PNG')
    return {'wav': {k: _wav(s) for k, s in rows.items()},
            'text': sounds.table({k: sounds.measure(s)
                                  for k, s in rows.items()}),
            'picture': base64.b64encode(picture.getvalue()).decode()}


def save(q):
    sounds.apply({f'{q["name"]}.{k}': float(v)
                  for k, v in q['changes'].items()})
    return setup(q)


GET = {'setup': setup}
POST = {'hear': hear, 'save': save}
