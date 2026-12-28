"""Jobs: pieces of work, each in its own copy of the project.

A copy is a git worktree with a branch of its own. The studio saves it after
every turn of the agent. Accepting makes one commit of it on the branch of the
owner's folder; dropping removes it. Both keep the steps under refs/studio/ID,
so nothing is lost: `git branch again refs/studio/design-3`.

A job: {id, agent, title, state, folder, branch, created, report, commit}.
state: open, checking (the agent says it is done, see checks.py), ready,
accepted or dropped.
"""
import os
import re
import shutil
import subprocess
import threading
import time
from pathlib import Path

import game
import places

COPIES = (Path(os.environ.get('XDG_CACHE_HOME', Path.home() / '.cache'))
          / 'bztop-studio')
OPEN = ('open', 'checking', 'ready')
# Both the owner's folder and the jobs write here; on accepting, what is not
# committed yet in the owner's folder goes first into a commit of its own.
NOTEBOOK = ('TODO.md', 'kb/', 'docs/studio/')
TITLE = 72                                      # characters
DIFF_LIMIT = 400_000                            # characters sent to the page


class Conflict(ValueError):
    """The project changed in the same places. files: which ones."""

    def __init__(self, files):
        super().__init__('The project changed in the same places: '
                         + ', '.join(files))
        self.files = files


def git(folder, *args, good=(0,)):
    """Its output. Hooks do not run: a commit of the studio is no news."""
    r = subprocess.run(['git', '-C', str(folder), '-c',
                        'core.hooksPath=/dev/null', *map(str, args)],
                       capture_output=True, text=True, errors='replace')
    if r.returncode not in good:
        raise ValueError(f'git {args[0]}: {(r.stderr or r.stdout).strip()}')
    return r.stdout


def names(text):
    return [n for n in text.split('\0') if n]


def short_title(text):
    first = next((x.strip() for x in text.splitlines() if x.strip()), 'Job')
    return first if len(first) <= TITLE else first[:TITLE - 1].rstrip() + '…'


class Jobs:
    def __init__(self):
        self.lock = threading.RLock()
        self.all = {j['id']: j for j in places.read(self._file(), [])}

    @staticmethod
    def _file():
        return places.LOCAL / 'jobs.json'

    def write(self):
        with self.lock:
            places.write(self._file(), list(self.all.values()))

    def change(self, job, **what):
        with self.lock:
            job.update(what)
            self.write()

    def open(self):
        return [j for j in self.all.values() if j['state'] in OPEN]

    def find(self, name):
        if name not in self.all:
            raise ValueError(f'There is no job "{name}".')
        return self.all[name]

    # --- A copy -------------------------------------------------------------

    def create(self, agent, title):
        with self.lock:
            number = max((int(i.rpartition('-')[2]) for i in self.all),
                         default=0) + 1
            name = f'{agent}-{number}'
            folder = COPIES / places.mark(places.ROOT) / name
            slug = re.sub(r'[^a-z0-9]+', '-', title.lower()).strip('-')[:30]
            branch = f'job/{name}' + (f'-{slug}' if slug else '')
            folder.parent.mkdir(parents=True, exist_ok=True)
            git(places.ROOT, 'worktree', 'add', '-q', '-b', branch, folder,
                'HEAD')
            self._seed(folder)
            job = {'id': name, 'agent': agent, 'title': short_title(title),
                   'state': 'open', 'folder': str(folder), 'branch': branch,
                   'created': int(time.time()), 'report': '', 'commit': ''}
            self.all[name] = job
            self.write()
            return job

    @staticmethod
    def _seed(folder):
        """The game's imported files, so the first run does not take minutes."""
        ready = game.cache(places.ROOT) / 'game/.godot'
        for target in (game.cache(folder) / 'game/.godot',
                       folder / 'build/tests/.godot'):
            if ready.exists() and not target.exists():
                shutil.copytree(ready, target)

    def save(self, job, words):
        """Commits everything in the copy. True if there was something, and
        no conflict is left open."""
        folder = job['folder']
        with self.lock:
            if self.conflicts(job):
                return False
            # The sandbox leaves empty files such as .bashrc for a moment.
            passing = [n for n in names(git(
                folder, 'ls-files', '-o', '-z', '--exclude-standard'))
                if n.startswith('.') and _empty(Path(folder) / n)]
            git(folder, 'add', '-A', '--', '.',
                *(f':(exclude,literal){n}' for n in passing))
            if not self._merging(job) and not git(
                    folder, 'diff', '--cached', '--name-only'):
                return False
            git(folder, 'commit', '-q', '--no-verify', '-m',
                f'{job["id"]}: {short_title(words)}')
            return True

    @staticmethod
    def _merging(job):
        return bool(git(job['folder'], 'rev-parse', '-q', '--verify',
                        'MERGE_HEAD', good=(0, 1)).strip())

    def conflicts(self, job):
        """Files where the marks of a conflict are still in the text."""
        if not self._merging(job):
            return []
        folder = Path(job['folder'])
        open_ = names(git(folder, 'diff', '-z', '--name-only',
                          '--diff-filter=U'))
        return [n for n in open_ if (folder / n).is_file() and re.search(
            rb'^(<{7}|>{7}) ', (folder / n).read_bytes(), re.M)]

    def base(self, job):
        """Where the copy and the owner's folder parted."""
        return git(places.ROOT, 'merge-base', 'HEAD', job['branch']).strip()

    def changes(self, job):
        """{files: [{name, added, removed}], diff}: what accepting brings."""
        base = self.base(job)
        files = []
        for line in names(git(job['folder'], 'diff', '--numstat', '-z',
                              '--no-renames', base)):
            added, removed, name = line.split('\t', 2)
            files.append({'name': name, 'added': added, 'removed': removed})
        diff = git(job['folder'], 'diff', '--no-renames', '--no-ext-diff',
                   base)
        return {'files': files, 'diff': diff[:DIFF_LIMIT],
                'cut': len(diff) > DIFF_LIMIT,
                'into': git(places.ROOT, 'branch', '--show-current').strip()}

    # --- Its end ------------------------------------------------------------

    def accept(self, job, title):
        """One commit with the job's work on the branch of the owner's folder.
        Raises Conflict and leaves the copy ready for the agent to solve it."""
        root, folder = places.ROOT, job['folder']
        with self.lock:
            self.save(job, 'last changes')
            if left := self.conflicts(job):
                raise Conflict(left)
            mine = {f['name'] for f in self.changes(job)['files']}
            if not mine:
                raise ValueError('This job changed nothing. Drop it instead.')
            self._keep_notebook(mine)
            head = git(root, 'rev-parse', 'HEAD').strip()
            git(folder, 'merge', '-q', '--no-edit', '--no-verify', head,
                good=(0, 1))
            if self._merging(job):
                raise Conflict(names(git(folder, 'diff', '-z', '--name-only',
                                         '--diff-filter=U')))
            blocked = mine & set(self._dirty())
            if blocked:
                raise ValueError(
                    'You have changes of your own that are not committed in '
                    f'{", ".join(sorted(blocked))}. Commit or undo them, then '
                    'accept again.')
            tree = git(folder, 'rev-parse', 'HEAD^{tree}').strip()
            commit = git(root, 'commit-tree', tree, '-p', head, '-m',
                         title.strip() or job['title'], '-m',
                         f'Job {job["id"]} of BZTOP Studio.').strip()
            git(root, 'merge', '-q', '--ff-only', commit)
            self._close(job, 'accepted', commit=commit,
                        files=len(mine))
            return commit

    def drop(self, job):
        with self.lock:
            try:
                self.save(job, 'dropped')
            except ValueError:
                pass                            # a broken copy goes as well
            self._close(job, 'dropped')

    @staticmethod
    def _dirty():
        """Files of the owner's folder that differ from its last commit."""
        lines = names(git(places.ROOT, 'status', '--porcelain', '-z',
                          '--no-renames', '-uall'))
        return [x[3:] for x in lines]

    def not_in_a_copy(self):
        """Changes of the owner that a new job does not see, but for notes."""
        return [n for n in self._dirty() if not n.startswith(NOTEBOOK)]

    def _keep_notebook(self, wanted):
        files = [n for n in self._dirty()
                 if n in wanted and n.startswith(NOTEBOOK)]
        if files:
            git(places.ROOT, 'add', '--', *files)
            git(places.ROOT, 'commit', '-q', '--no-verify', '-m',
                'Notes and tasks', '--only', '--', *files)

    def _close(self, job, state, **more):
        root, folder = places.ROOT, Path(job['folder'])
        git(root, 'update-ref', f'refs/studio/{job["id"]}', job['branch'])
        if folder.exists():
            git(root, 'worktree', 'remove', '--force', folder)
        git(root, 'worktree', 'prune')
        git(root, 'branch', '-D', job['branch'])
        shutil.rmtree(game.cache(folder), ignore_errors=True)
        self.change(job, state=state, closed=int(time.time()), **more)


def _empty(path):
    return not path.is_file() or path.stat().st_size == 0
