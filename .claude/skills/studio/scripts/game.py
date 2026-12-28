"""Runs the game for the tools, from a copy of the working tree.

The copy is in ~/.cache, so neither the editor nor the import cache of the
project is touched, and it has changes that are not committed yet. Every run
gets a home of its own: the player's settings and progress stay as they are.
"""
import fcntl
import hashlib
import json
import os
import re
import shutil
import subprocess
from pathlib import Path

from places import HERE, ROOT

CACHE = (Path(os.environ.get('XDG_CACHE_HOME', Path.home() / '.cache'))
         / 'bztop-balance'
         / hashlib.sha1(str(ROOT).encode()).hexdigest()[:8])
GODOT = os.environ.get('GODOT', 'godot')
IMPORT_LIMIT = 900                              # seconds
SKIP = ('.claude/', 'scratch/', 'runs/', 'kb/', 'docs/', 'tests/')
BROKEN = re.compile(r'^(?:SCRIPT ERROR|Parse Error|ERROR).*', re.M)


def git(*args):
    r = subprocess.run(['git', '-C', str(ROOT), *args], capture_output=True,
                       text=True)
    if r.returncode:
        raise ValueError(f'git {args[0]}: {r.stderr.strip()}')
    return r.stdout


def environment(name):
    """The environment of a Godot with the home `name`."""
    home = CACHE / f'home_{name}'
    home.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ, HOME=str(home), XDG_DATA_HOME=str(home),
               XDG_CONFIG_HOME=str(home), XDG_CACHE_HOME=str(home))
    # A window needs the right to open on the person's screen.
    env.setdefault('XAUTHORITY', str(Path.home() / '.Xauthority'))
    return env


def command(*args, headless=True):
    return [GODOT, *(['--headless'] if headless else []),
            '--path', str(CACHE / 'game'), *map(str, args)]


def script(path, *args):
    """Godot's arguments to run a node script once the autoloads exist. The
    script finds args after its own path in OS.get_cmdline_user_args()."""
    return ['--script', HERE / 'launch.gd', '--', path, *args]


def refresh_copy():
    """Brings the copy up to date with the working tree."""
    copy = CACHE / 'game'
    copy.mkdir(parents=True, exist_ok=True)
    with open(CACHE / 'lock', 'w') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        names = {n for n in git('ls-files', '-co', '--exclude-standard',
                                '-z').split('\0')
                 if n and not n.startswith(SKIP) and (ROOT / n).is_file()}
        listing = CACHE / 'files.json'
        old = json.loads(listing.read_text()) if listing.exists() else {}
        new = {}
        for n in names:
            stat = (ROOT / n).stat()
            new[n] = [stat.st_mtime_ns, stat.st_size]
        if new == old:
            return
        listing.unlink(missing_ok=True)         # half a copy is no copy
        for n in old.keys() - names:
            (copy / n).unlink(missing_ok=True)
        for n in names:
            if new[n] != old.get(n):
                (copy / n).parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(ROOT / n, copy / n)
        # The editor plugin is of no use here.
        project = copy / 'project.godot'
        project.write_text(''.join(
            line for line in project.read_text().splitlines(True)
            if 'res://addons/godot_ai/plugin.cfg' not in line))
        done = subprocess.run(command('--import'), env=environment('import'),
                              capture_output=True, text=True,
                              timeout=IMPORT_LIMIT)
        if done.returncode:
            raise RuntimeError(f'Godot could not import the game:\n'
                               f'{(done.stdout + done.stderr)[-2000:]}')
        listing.write_text(json.dumps(new))
