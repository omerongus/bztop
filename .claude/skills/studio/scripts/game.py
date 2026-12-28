"""Runs the game for the tools, from a copy of the working tree.

The copy is in ~/.cache, so neither the editor nor the import cache of the
project is touched, and it has changes that are not committed yet. Every run
gets a home of its own: the player's settings and progress stay as they are.
"""
import contextlib
import fcntl
import io
import json
import os
import re
import shutil
import subprocess
import tarfile
from pathlib import Path

from places import HERE, HOME, ROOT, mark



def cache(root):
    """Where the copies of the game of one project folder are."""
    home = Path(os.environ.get('XDG_CACHE_HOME', Path.home() / '.cache'))
    return home / 'bztop-balance' / mark(root)


CACHE = cache(ROOT)
DRAFTS = ROOT / 'build/drafts'                 # git does not keep build/
DRAFT = 'draft:'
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


def commit(version='HEAD'):
    """The commit of a version. HEAD in the copy of a job is where the job
    began: its own commits are only steps the studio saved."""
    if version == 'HEAD' and HOME != ROOT:
        head = git('-C', str(HOME), 'rev-parse', 'HEAD').strip()
        return git('merge-base', 'HEAD', head).strip()
    return git('rev-parse', '--verify', '--end-of-options',
               f'{version}^{{commit}}').strip()


def environment(name):
    """The environment of a Godot with the home `name`."""
    home = CACHE / f'home_{name}'
    home.mkdir(parents=True, exist_ok=True)
    env = dict(os.environ, HOME=str(home), XDG_DATA_HOME=str(home),
               XDG_CONFIG_HOME=str(home), XDG_CACHE_HOME=str(home))
    # A window needs the right to open on the person's screen.
    env.setdefault('XAUTHORITY', str(Path.home() / '.Xauthority'))
    return env


def command(*args, headless=True, copy=None):
    return [GODOT, *(['--headless'] if headless else []),
            '--path', str(copy or CACHE / 'game'), *map(str, args)]


def screen(size):
    """What to put before a command so that its window opens on a virtual
    screen: the one the studio gives to its agents, or a new one."""
    if name := os.environ.get('STUDIO_DISPLAY'):
        return ['env', f'DISPLAY={name}']
    if not shutil.which('xvfb-run'):
        raise ValueError('This needs xvfb-run.')
    return ['xvfb-run', '-a', '-s', f'-screen 0 {size}x24']


def script(path, *args):
    """Godot's arguments to run a node script once the autoloads exist. The
    script finds args after its own path in OS.get_cmdline_user_args()."""
    return ['--script', HERE / 'launch.gd', '--', path, *args]


def refresh_copy():
    """Brings the copy up to date with the working tree."""
    CACHE.mkdir(parents=True, exist_ok=True)
    with open(CACHE / 'lock', 'w') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        _fill(CACHE / 'game', CACHE / 'files.json', _working())


@contextlib.contextmanager
def copy_of(version=''):
    """The folder of a copy of one version of the game, to run it from:
    '' the working tree, 'draft:NAME' the working tree with the files of
    build/drafts/NAME over it, else a commit. Commits share one copy and
    drafts another, so nobody else gets that copy until this one is done."""
    if not version:
        refresh_copy()
        yield CACHE / 'game'
        return
    kind = 'draft' if version.startswith(DRAFT) else 'before'
    files = _drafted(version) if kind == 'draft' else _committed(version)
    refresh_copy()                              # its import saves minutes
    with open(CACHE / f'lock_{kind}', 'w') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        copy = CACHE / kind
        if not copy.exists():
            shutil.copytree(CACHE / 'game/.godot', copy / '.godot')
        _fill(copy, CACHE / f'files_{kind}.json', files)
        yield copy


def drafts():
    return sorted(p.name for p in DRAFTS.glob('*') if p.is_dir())


def _wanted(name):
    return bool(name) and not name.startswith(SKIP)


def _stamp(path):
    stat = path.stat()
    return [stat.st_mtime_ns, stat.st_size]


# What a copy is made of: ({file: stamp}, function that gives the bytes).

def _working():
    names = [n for n in git('ls-files', '-co', '--exclude-standard',
                            '-z').split('\0')
             if _wanted(n) and (ROOT / n).is_file()]
    return ({n: _stamp(ROOT / n) for n in names},
            lambda n: (ROOT / n).read_bytes())


def _drafted(version):
    folder = DRAFTS / version.removeprefix(DRAFT)
    if folder.name not in drafts() or folder.parent != DRAFTS:
        raise ValueError(f'There is no draft {folder.name}. Put its files in '
                         f'build/drafts/{folder.name}/, each at its path in '
                         f'the project. Drafts: {", ".join(drafts())}.')
    stamps, read = _working()
    own = {p.relative_to(folder).as_posix(): p
           for p in folder.rglob('*') if p.is_file()}
    for name, path in own.items():
        stamps[name] = [folder.name, *_stamp(path)]
    return stamps, lambda n: own[n].read_bytes() if n in own else read(n)


def _committed(version):
    version = commit(version)
    stamps = {}
    for line in git('ls-tree', '-r', '-z', version).split('\0'):
        about, _, name = line.partition('\t')
        if _wanted(name):
            stamps[name] = [about.split()[2]]
    archive = []                                # read only when needed

    def read(name):
        if not archive:
            archive.append(tarfile.open(fileobj=io.BytesIO(subprocess.run(
                ['git', '-C', str(ROOT), 'archive', version],
                capture_output=True, check=True).stdout)))
        return archive[0].extractfile(name).read()
    return stamps, read


def _fill(copy, listing, files):
    """Makes the copy hold exactly these files, and imports what changed."""
    new, read = files
    copy.mkdir(parents=True, exist_ok=True)
    old = json.loads(listing.read_text()) if listing.exists() else {}
    if new == old:
        return
    listing.unlink(missing_ok=True)             # half a copy is no copy
    for n in old.keys() - new.keys():
        (copy / n).unlink(missing_ok=True)
    for n in new:
        if new[n] != old.get(n):
            (copy / n).parent.mkdir(parents=True, exist_ok=True)
            (copy / n).write_bytes(read(n))
    # The editor plugin is of no use here.
    project = copy / 'project.godot'
    project.write_text(''.join(
        line for line in project.read_text().splitlines(True)
        if 'res://addons/godot_ai/plugin.cfg' not in line))
    done = subprocess.run(command('--import', copy=copy),
                          env=environment('import'), capture_output=True,
                          text=True, timeout=IMPORT_LIMIT)
    if done.returncode:
        raise RuntimeError(f'Godot could not import the game:\n'
                           f'{(done.stdout + done.stderr)[-2000:]}')
    listing.write_text(json.dumps(new))
