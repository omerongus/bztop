"""Where things are. Everything else asks here, so tests can move it.

ROOT is the copy of the project this code belongs to. HOME is the owner's
folder: notes, questions and recorded plays are there for every copy.
"""
import fcntl
import hashlib
import json
import os
from contextlib import contextmanager
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]                          # the game's repository
SKILLS = ROOT / '.claude/skills'
AGENTS = ROOT / '.claude/agents'
HOME = Path(os.environ.get('STUDIO_HOME') or ROOT)
TALK = HOME / 'docs/studio/talk.json'           # in git: reaches every machine
LOCAL = HOME / '.studio'                        # this machine only, not in git
if os.environ.get('STUDIO_STAND_IN'):           # trying the page: keep apart
    LOCAL = LOCAL / 'stand-in'
    TALK = LOCAL / 'talk.json'


def mark(folder):
    """A short name for a folder, to keep things apart in ~/.cache."""
    return hashlib.sha1(str(folder).encode()).hexdigest()[:8]


def files():
    """Pictures that go with messages and questions."""
    folder = LOCAL / 'files'
    folder.mkdir(parents=True, exist_ok=True)
    return folder


def read(path, default):
    return json.loads(path.read_text()) if path.exists() else default


def write(path, data):
    """Replace a JSON file in one step, so a crash never leaves half of it."""
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_name(path.name + '.tmp')
    tmp.write_text(json.dumps(data, indent=1, ensure_ascii=False) + '\n')
    tmp.replace(path)


@contextmanager
def locked(name):
    """A file lock: the page and a command never change a file at once."""
    folder = LOCAL / 'locks'
    folder.mkdir(parents=True, exist_ok=True)
    with open(folder / name, 'w') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        yield
