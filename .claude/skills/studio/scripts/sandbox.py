"""Where the commands of an agent run: a sandbox of Claude Code (bubblewrap).

Commands may write in the project, in the game's copy and in a scratch folder,
and nowhere else. Of the home folder they only read what the tools need, and
of the network only the Python packages. rules.py decides what still asks.
"""
import os
import select
import subprocess
from pathlib import Path

import game
import places
import rules

HOME = Path.home()
READABLE = ('.cache/uv', '.local/share/uv', '.local/bin', '.gitconfig',
            '.config/git', '.config/godot', '.local/share/godot')
PACKAGES = ['pypi.org', 'files.pythonhosted.org']
SCREEN = '2560x1440x24'
SCREEN_WAIT = 10                                # seconds for Xvfb to start


def git_folder():
    """The repository of this folder, which may be a worktree of it."""
    r = subprocess.run(['git', '-C', str(places.ROOT), 'rev-parse',
                        '--path-format=absolute', '--git-common-dir'],
                       capture_output=True, text=True)
    return r.stdout.strip() or str(places.ROOT / '.git')


def settings():
    """The sandbox of one agent, for ClaudeAgentOptions."""
    root = places.ROOT
    game.CACHE.mkdir(parents=True, exist_ok=True)
    fixed = [p for p in rules.PROTECTED if p != '.studio']
    # Conversations are the studio's; the tools write beside them.
    fixed += [p.relative_to(root).as_posix()
              for p in [places.LOCAL / 'agents.json',
                        *places.LOCAL.glob('*.jsonl')]
              if p.is_relative_to(root) and p.exists()]
    return {
        'enabled': True, 'failIfUnavailable': True,
        'autoAllowBashIfSandboxed': True,
        # Leaving it is possible for a commit, and always asks (rules.py).
        'allowUnsandboxedCommands': True,
        'network': {
            'allowedDomains': PACKAGES, 'strictAllowlist': True,
            # The virtual screen is a socket. The session's own sockets,
            # which could start programs outside, are hidden below.
            'allowAllUnixSockets': True},
        'filesystem': {
            'allowWrite': [str(game.CACHE), str(HOME / '.cache/uv')],
            'denyWrite': [git_folder(), *(str(root / p) for p in fixed)],
            'denyRead': [str(HOME), f'/run/user/{os.getuid()}'],
            'allowRead': [str(root), str(places.LOCAL), git_folder(),
                          str(game.CACHE), rules.SCRATCH,
                          *(str(HOME / p) for p in READABLE
                            if (HOME / p).exists())]}}


class Screen:
    """A virtual screen for all agents. Xvfb cannot start inside the sandbox:
    it wants a file in /tmp."""

    def __init__(self):
        self.process, self.name = None, ''

    def start(self):
        """Its name (":99"), or '' if there is no Xvfb."""
        if self.process and self.process.poll() is None:
            return self.name
        self.name = ''
        out, mine = os.pipe()
        try:
            self.process = subprocess.Popen(
                ['Xvfb', '-displayfd', str(mine), '-screen', '0', SCREEN,
                 '-nolisten', 'tcp', '-ac'], pass_fds=[mine],
                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        except FileNotFoundError:
            return ''
        finally:
            os.close(mine)
            if not self.process:
                os.close(out)
        with open(out) as f:
            if select.select([f], [], [], SCREEN_WAIT)[0]:
                number = f.readline().strip()
                self.name = f':{number}' if number else ''
        return self.name

    def stop(self):
        if self.process and self.process.poll() is None:
            self.process.terminate()
            self.process.wait(SCREEN_WAIT)
