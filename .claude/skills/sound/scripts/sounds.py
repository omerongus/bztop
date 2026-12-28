#!/usr/bin/env python3
"""Renders the sound effects of the game, measures them and draws them.

  sounds.py list                                 every sound, with warnings
  sounds.py check cannon --set cannon.decay=3    what a change does
  sounds.py check cannon --wav build/sounds      and the files, to listen
  sounds.py check cannon --picture build/s.png   waveform and spectrum
  sounds.py apply cannon.decay=3 cannon.volume_db=-6
  sounds.py used                                 where each sound is played

Needs numpy, and Pillow for pictures:
uv run --with numpy --with pillow python sounds.py ...
"""
import argparse
import json
import re
import shutil
import subprocess
import sys
import tempfile
import wave
from collections import defaultdict
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(1, str(HERE.parents[1] / 'studio/scripts'))
import game  # noqa: E402

LIBRARY = 'audio/sound_library.tres'
LIMIT = 120                                     # seconds of one Godot
MOMENT = .05                                    # seconds: the loudest of these
FULL = .985                                     # of full scale: saturated
SATURATED = .10                                 # of the samples, a warning
APART = 9                                       # dB from the middle of all
SEAM = .25                                      # a jump at the end of a loop


# --- Rendering --------------------------------------------------------------

def render(names=(), changes=None, version='', out=None):
    """{name: {numbers, rate, samples}} of a version of the game (game.py).
    changes: {"cannon.decay": 3.0}, tried and not written. out: a folder that
    keeps the WAV files."""
    with tempfile.TemporaryDirectory() as folder, \
            game.copy_of(version) as copy:
        plan = Path(folder) / 'plan.json'
        plan.write_text(json.dumps({'set': changes or {}, 'out': folder,
                                    'names': list(names)}))
        done = subprocess.run(
            game.command(*game.script(HERE / 'render.gd', plan), copy=copy),
            env=game.environment('sound'), capture_output=True, text=True,
            timeout=LIMIT)
        found = {}
        for line in done.stdout.splitlines():
            if line.startswith('BAD '):
                raise ValueError(line[4:])
            if line.startswith('SOUND '):
                sound = json.loads(line[6:])
                path = Path(folder) / f'{sound["name"]}.wav'
                rate, samples = read(path)
                found[sound['name']] = {'numbers': sound['numbers'],
                                        'rate': rate, 'samples': samples}
                if out:
                    Path(out).mkdir(parents=True, exist_ok=True)
                    shutil.copy(path, out)
    if not found and not names:
        raise RuntimeError('The sounds could not be rendered: '
                           + (done.stderr or done.stdout)[-1500:])
    for name in names:
        if name not in found:
            raise ValueError(f'There is no sound "{name}".')
    return found


def read(path):
    """(samples per second, values from -1 to 1) of a mono 16-bit WAV."""
    with wave.open(str(path)) as f:
        data = np.frombuffer(f.readframes(f.getnframes()), dtype='<i2')
        return f.getframerate(), data / 32767


# --- Measuring --------------------------------------------------------------

def heard(freq):
    """A-weighting: how loud a pitch seems, as a factor (IEC 61672-1, 1.0 at
    1 kHz)."""
    f2 = np.square(np.maximum(freq, 1e-3))
    a = (12194 ** 2 * f2 ** 2 / (
        (f2 + 20.6 ** 2) * (f2 + 12194 ** 2)
        * np.sqrt((f2 + 107.7 ** 2) * (f2 + 737.9 ** 2))))
    return a * 10 ** (2 / 20)


def decibel(value):
    return 20 * np.log10(max(value, 1e-6))


def loudness(samples, rate):
    """dB(A) relative to full scale, of the loudest moment."""
    n = max(int(MOMENT * rate), 1)
    best = 0
    for start in range(0, max(len(samples) - n // 2, 1), n // 2):
        part = samples[start:start + n]
        power = np.abs(np.fft.rfft(part)) * heard(np.fft.rfftfreq(
            len(part), 1 / rate))
        # Parseval: one side of the spectrum holds half of it.
        best = max(best, np.sqrt(2 * np.sum(power ** 2)) / len(part)
                   * np.sqrt(len(part) / n))
    return decibel(best)


def measure(sound):
    """{seconds, peak, loud, bright, full, seam}. loud: dB(A) as it is played,
    with its volume. bright: Hz, the middle of the spectrum."""
    x, rate, numbers = sound['samples'], sound['rate'], sound['numbers']
    power = np.abs(np.fft.rfft(x)) ** 2
    freq = np.fft.rfftfreq(len(x), 1 / rate)
    return {
        'seconds': len(x) / rate, 'peak': float(np.max(np.abs(x))),
        'loud': float(loudness(x, rate)) + numbers['volume_db'],
        'bright': float(np.sum(power * freq) / max(np.sum(power), 1e-12)),
        'full': float(np.mean(np.abs(x) > FULL)),
        'seam': float(abs(x[0] - x[-1])) if numbers['loop'] else 0.0}


def warnings(all_):
    """{name: [what is odd]} for {name: measure()} of the whole library."""
    middle = float(np.median([m['loud'] for m in all_.values()]))
    odd = defaultdict(list)
    for name, m in all_.items():
        if m['full'] > SATURATED:
            odd[name].append(f'{m["full"]:.0%} of it is saturated: it sounds '
                             'harsh')
        if m['peak'] < .1:
            odd[name].append('nearly silent')
        if abs(m['loud'] - middle) > APART:
            odd[name].append(f'{abs(m["loud"] - middle):.0f} dB '
                             + ('louder' if m['loud'] > middle else 'quieter')
                             + ' than the middle of all')
        if m['seam'] > SEAM:
            odd[name].append('clicks where the loop starts again')
    return dict(odd)


def used():
    """{name: [file:line]}: where a sound is named in the code and data."""
    names = re.findall(r'^\[sub_resource type="Resource" id="(\w+)"\]',
                       (game.ROOT / LIBRARY).read_text(), re.M)
    places = {n: [] for n in names}
    for line in game.git('grep', '-nE', '&"[a-z_]+"', '--', '*.gd', '*.tres',
                         '*.tscn', ':!tests', f':!{LIBRARY}').splitlines():
        path, number, text = line.split(':', 2)
        for name in re.findall(r'&"([a-z_]+)"', text):
            if name in places:
                places[name].append(f'{path}:{number}')
    return places


# --- Telling ----------------------------------------------------------------

def table(all_, old=None):
    odd = warnings(all_)
    lines = ['sound               seconds  loud dB(A)  bright Hz']
    for name, m in sorted(all_.items(), key=lambda x: -x[1]['loud']):
        o = (old or {}).get(name)
        lines.append(
            f'{name:20}{m["seconds"]:6.2f}{m["loud"]:11.1f}{m["bright"]:11.0f}'
            + (f'   before {o["seconds"]:.2f} s, {o["loud"]:.1f} dB(A), '
               f'{o["bright"]:.0f} Hz' if o else '')
            + ('   ' + '; '.join(odd[name]) if name in odd else ''))
    return '\n'.join(lines)


def draw(sounds, width=700, height=130):
    """{title: sound} as rows: waveform on the left, spectrum over time on the
    right (up to 8 kHz)."""
    from PIL import Image, ImageDraw
    image = Image.new('RGB', (width * 2 + 10, (height + 24) * len(sounds)),
                      (16, 20, 20))
    pen = ImageDraw.Draw(image)
    longest = max(len(s['samples']) / s['rate'] for s in sounds.values())
    for row, (title, s) in enumerate(sounds.items()):
        top, x = row * (height + 24), s['samples']
        pen.text((4, top + 4), title, (230, 230, 230))
        shown = max(int(width * len(x) / s['rate'] / longest), 2)
        edges = np.linspace(0, len(x), shown + 1).astype(int)
        for i, (a, b) in enumerate(zip(edges, edges[1:])):
            part = x[a:max(b, a + 1)]
            pen.line([(i, top + 24 + height / 2 * (1 - part.max())),
                      (i, top + 24 + height / 2 * (1 - part.min()))],
                     (255, 184, 64))
        n = 512
        padded = np.pad(x, (0, max(n - len(x), 0)))
        starts = np.linspace(0, len(padded) - n, shown).astype(int)
        top_bin = int(8000 / s['rate'] * n)
        grid = np.array([np.abs(np.fft.rfft(padded[a:a + n] * np.hanning(n)))
                         [:top_bin] for a in starts]).T[::-1]
        level = np.clip((20 * np.log10(grid + 1e-4) + 40) / 80, 0, 1) * 255
        picture = Image.fromarray(level.astype('uint8')).resize(
            (shown, height))
        image.paste(picture, (width + 10, top + 24))
    return image


# --- Writing ----------------------------------------------------------------

def apply(changes, root=None):
    """Writes numbers into the sound library of the game."""
    path = (root or game.ROOT) / LIBRARY
    text = path.read_text()
    known = render([c.split('.')[0] for c in changes], changes)
    for change, value in changes.items():
        name, key = change.split('.')
        m = re.search(rf'^\[sub_resource type="Resource" id="{name}"\]\n'
                      r'(?:(?!\[).*\n)*', text, re.M)
        if not m:
            raise ValueError(f'{LIBRARY} has no block for "{name}".')
        old = known[name]['numbers'][key]
        line = f'{key} = ' + (str(old).lower() if isinstance(old, bool)
                              else f'{old:g}')
        block, n = re.subn(rf'^{key} = .*$', line, m[0], flags=re.M)
        if not n:
            block = m[0].rstrip('\n') + f'\n{line}\n\n'
        text = text[:m.start()] + block + text[m.end():]
    path.write_text(text)


# --- Commands ---------------------------------------------------------------

def parse_changes(texts):
    result = {}
    for text in texts:
        m = re.fullmatch(r'(\w+\.\w+)=(-?[\d.]+)', text)
        if not m:
            raise ValueError(f'"{text}" is not SOUND.NUMBER=VALUE.')
        result[m[1]] = float(m[2])
    return result


def parser():
    p = argparse.ArgumentParser(
        description=__doc__,
        formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest='command', required=True, metavar='command')
    sub.add_parser('list', help='every sound')
    c = sub.add_parser('check', help='some sounds, now and with a change')
    c.add_argument('name', nargs='+')
    c.add_argument('--set', nargs='+', default=[], metavar='SOUND.NUMBER=VALUE')
    c.add_argument('--before', metavar='COMMIT')
    c.add_argument('--wav', metavar='FOLDER')
    c.add_argument('--picture', metavar='FILE.png')
    c = sub.add_parser('apply', help='write numbers into the game')
    c.add_argument('change', nargs='+', metavar='SOUND.NUMBER=VALUE')
    sub.add_parser('used', help='where each sound is played')
    return p


def work(o):
    if o.command == 'list':
        print(table({n: measure(s) for n, s in render().items()}))
    elif o.command == 'used':
        for name, places in used().items():
            print(f'{name:20}{", ".join(places) or "nowhere"}')
    elif o.command == 'apply':
        apply(parse_changes(o.change))
        print(f'Written to {LIBRARY}. Run tools/run_tests.sh --suite=sound.')
    else:
        changes = parse_changes(o.set)
        now = render(o.name, changes, out=o.wav)
        old = render(o.name, version=o.before or '') \
            if changes or o.before else {}
        print(table({n: measure(s) for n, s in now.items()},
                    {n: measure(s) for n, s in old.items()}))
        print('\n'.join(f'{n}: ' + ', '.join(
            f'{k}={v if isinstance(v, bool) else format(v, "g")}'
            for k, v in s['numbers'].items()) for n, s in now.items()))
        if o.picture:
            rows = {}
            for name in o.name:
                if name in old:
                    rows[f'{name}, before'] = old[name]
                rows[name] = now[name]
            Path(o.picture).parent.mkdir(parents=True, exist_ok=True)
            draw(rows).save(o.picture)
            print(f'Picture: {o.picture}')


def main():
    try:
        work(parser().parse_args())
    except (ValueError, RuntimeError, OSError) as e:
        sys.exit(f'sounds.py: {e}')


if __name__ == '__main__':
    main()
