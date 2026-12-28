"""Finds the modules and talks to them.

A module is a folder `module/` in a skill:

  module.toml   title, agent (who works with it), order, requires (Python
                packages), live (files the module reloads by itself)
  module.py     GET and POST: {name: function}. A function gets a dict (the
                query or the JSON sent) and returns something for JSON, or
                (bytes, content type). ValueError explains a mistake.
  page.js       export default (root, studio) => ...: draws the module

Each module.py runs in its own process (host.py), on a socket. It starts when
it is first used and again after its skill's code changes, so an agent can
work on its own tool without ending anybody's conversation. A job has a copy
of the project, and its modules run from there: they show the job's work.
"""
import http.client
import json
import os
import socket
import subprocess
import sys
import tempfile
import threading
import time
import tomllib
from pathlib import Path

import places

START_LIMIT = 120                               # seconds; the first time it
#                                                 may have to fetch packages
ANSWER_LIMIT = 900                              # seconds for one request


class Module:
    def __init__(self, folder):
        self.folder = folder
        self.name = folder.parent.name
        about = tomllib.loads((folder / 'module.toml').read_text())
        self.title = about['title']
        self.agent = about.get('agent', '')
        self.order = about.get('order', 100)
        self.requires = about.get('requires', [])
        self.live = about.get('live', [])
        self.process = None
        self.stamp = None
        self.lock = threading.Lock()
        self.sockets = None
        self.used = 0

    def view(self):
        return {'name': self.name, 'title': self.title, 'agent': self.agent}

    def code(self):
        """What the process was started from: a change means a new one."""
        skill = self.folder.parent
        live = {p for pattern in self.live for p in skill.glob(pattern)}
        found = [*skill.glob('scripts/**/*.py'), *self.folder.glob('*.py'),
                 self.folder / 'module.toml']
        return {str(p): p.stat().st_mtime_ns for p in found if p not in live}

    def start(self):
        """Makes sure that the process runs, with today's code."""
        with self.lock:
            self.used = time.time()
            stamp = self.code()
            if self.process and self.process.poll() is None \
                    and stamp == self.stamp:
                return
            self.stop()
            self.sockets = self.sockets or tempfile.TemporaryDirectory(
                prefix='studio-')
            address = f'{self.sockets.name}/{time.monotonic_ns()}'
            command = [sys.executable] if not self.requires else [
                'uv', 'run', '-q', '--no-project',
                *(x for r in self.requires for x in ('--with', r)), 'python']
            root = self.folder.parents[3]
            host = root / '.claude/skills/studio/scripts/host.py'
            log = places.LOCAL / f'logs/{root.name}-{self.name}.log'
            log.parent.mkdir(parents=True, exist_ok=True)
            with open(log, 'w') as out:
                self.process = subprocess.Popen(
                    [*command, str(host if host.exists()
                                   else places.HERE / 'host.py'),
                     str(self.folder / 'module.py'), address],
                    stdin=subprocess.PIPE, stdout=out, stderr=out,
                    cwd=root,
                    env=dict(os.environ, PYTHONDONTWRITEBYTECODE='1',
                             STUDIO_HOME=str(places.HOME)))
            end = time.time() + START_LIMIT
            while not Path(address).exists():
                if self.process.poll() is not None or time.time() > end:
                    self.stop()
                    raise ValueError(f'The module {self.title} does not '
                                     f'start:\n{log.read_text()[-1500:]}')
                time.sleep(.05)
            self.address, self.stamp = address, stamp

    def stop(self):
        if self.process:
            self.process.stdin.close()          # host.py ends with it
            try:
                self.process.wait(5)
            except subprocess.TimeoutExpired:
                self.process.kill()
                self.process.wait()
        self.process = None

    def ask(self, method, name, data):
        """(status, content type, bytes) of the module's answer."""
        self.start()
        link = Link(self.address)
        try:
            link.request(method, f'/{name}', json.dumps(data))
            r = link.getresponse()
            return r.status, r.headers['Content-Type'], r.read()
        except (OSError, http.client.HTTPException) as e:
            raise ValueError(f'The module {self.title} does not answer: '
                             f'{e}') from None
        finally:
            link.close()


class Link(http.client.HTTPConnection):
    """HTTP over a socket file."""

    def __init__(self, address):
        super().__init__('localhost', timeout=ANSWER_LIMIT)
        self.address = address

    def connect(self):
        self.sock = socket.socket(socket.AF_UNIX)
        self.sock.settimeout(self.timeout)
        self.sock.connect(self.address)


def find(skills=None):
    """{name: Module} in the order of the tabs."""
    found = [Module(p.parent) for p in
             (skills or places.SKILLS).glob('*/module/module.toml')]
    return {m.name: m for m in sorted(found, key=lambda m: (m.order, m.name))}
