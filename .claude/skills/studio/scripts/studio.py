#!/usr/bin/env python3
"""BZTOP Studio: one local page to work with the agents of the game.

  studio.py page                 start it and open the browser
  studio.py page --stand-in      with agents that are not Claude (no tokens)
  studio.py modules              the modules and agents it finds

For an agent in a terminal, who shares the page's questions and notes:

  studio.py ask "Which one?" --option "As now" --option "Bigger|+20 %|b.png"
            --wait               option: TITLE|DETAIL|PICTURE
  studio.py notes                open notes and unanswered questions
  studio.py reply 3 "Done"       answer a note
  studio.py done 3               close a note
  studio.py wait                 until the owner sends a note or an answer
"""
import argparse
import base64
import json
import os
import queue
import shutil
import sys
import threading
import time
import webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, unquote, urlparse

import modules
import places
import talk

PORT = 8020
SDK = 'claude-agent-sdk==0.2.205'
PAGE = places.HERE / 'page'
KINDS = {'.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css'}
BODY_LIMIT = 40_000_000                         # bytes of one message
HEARTBEAT = 15                                  # seconds between signs of life
MODULE_REST = 600                               # seconds until one is ended
WATCH = 1.0                                     # seconds between looks at files


class Studio:
    """What the server knows: agents and modules."""

    def __init__(self, make_client):
        import agents
        self.office = agents.Office(make_client)
        self.modules = modules.find()
        self.copies = {}                        # (job, name) -> Module
        for m in self.modules.values():
            if m.agent in self.office.people:
                about = self.office.people[m.agent]
                about['module'] = about['module'] or m.name
        threading.Thread(target=self.watch, daemon=True).start()
        self.office.advance()                   # plans go on after a restart

    def state(self):
        return {**self.office.view(), 'talk': talk.load(),
                'folder': str(places.ROOT),
                'modules': [m.view() for m in self.modules.values()]}

    def module(self, key):
        """A module by name, or as it is in the copy of a job: NAME@JOB."""
        name, _, job = key.partition('@')
        if name not in self.modules:
            raise ValueError(f'There is no module "{name}".')
        if not job:
            return self.modules[name]
        if job not in self.office.talks:
            return self.modules[name]           # the job is over
        if (job, name) not in self.copies:
            folder = Path(self.office.jobs.find(job)['folder'])
            found = modules.find(folder / '.claude/skills')
            if name not in found:
                raise ValueError(f'This job has no module "{name}".')
            self.copies.setdefault((job, name), found[name])
        return self.copies[job, name]

    def rest(self):
        """Ends the modules of copies that nobody looks at."""
        for (job, name), m in list(self.copies.items()):
            over = job not in self.office.talks
            if over or time.time() - m.used > MODULE_REST:
                m.stop()
                if over:
                    del self.copies[job, name]

    def watch(self):
        """Tells the page about changes made outside of it."""
        def stamps():
            files = {'': places.TALK}
            files |= {m.name: m.folder / 'page.js'
                      for m in self.modules.values()}
            files |= {f'{name}@{job}': m.folder / 'page.js'
                      for (job, name), m in list(self.copies.items())}
            return {k: p.stat().st_mtime_ns if p.exists() else 0
                    for k, p in files.items()}
        def asked():
            return {q['id']: q for q in talk.load()['questions']
                    if not q['answered']}
        old, known = stamps(), asked()
        while True:
            time.sleep(WATCH)
            self.rest()
            new = stamps()
            for name in new:
                if new[name] != old.get(name, new[name]):
                    if name:
                        self.office.tell({'type': 'code', 'module': name})
                    else:
                        self.office.talk_changed()
                        now = asked()
                        for q in [now[n] for n in now.keys() - known.keys()]:
                            who = self.office.title(q['agent'])
                            self.office.desktop.tell(f'{who} asks', q['text'],
                                                     q['agent'])
                        known = now
            old = new

    def close(self):
        self.office.close()
        for m in [*self.modules.values(), *self.copies.values()]:
            m.stop()

    # --- What the page can do -----------------------------------------------

    def post(self, path, q):
        office = self.office
        if path == 'send':
            pictures = [keep_sent(p) for p in q.get('pictures') or []]
            if not q['text'].strip() and not pictures and not q.get('attach'):
                raise ValueError('The message is empty.')
            return {'agent': office.send(q['agent'], q['text'], pictures,
                                         q.get('attach'), q.get('title', ''))}
        elif path == 'accept':
            return office.accept(q['agent'], q['title'])
        elif path == 'plan':
            office.plan(q['id'], q['do'], q.get('items', ()), q.get('n', 0))
        elif path == 'drop':
            office.drop(q['agent'])
        elif path == 'approve':
            office.call(office.talk(q['agent']).approve, q['id'],
                        bool(q['allowed']), bool(q.get('always')),
                        q.get('reason', ''))
        elif path == 'answer':
            office.call(office.answered,
                        talk.answer(q['id'], q['choice'], q['comment']))
        elif path in ('stop', 'fresh'):
            office.do(getattr(office.talk(q['agent']), path)())
        elif path == 'renew':
            office.do(office.talk(q['agent']).renew(), wait=60)
        elif path == 'looking':
            office.desktop.looking(q['page'], bool(q['front']))
            return {}
        elif path == 'set':
            office.do(office.set(q['name'], q['value']), wait=20)
        elif path == 'model':
            office.do(office.talk(q['agent']).set_model(q['model']), wait=20)
        elif path == 'note':
            office.person(q['agent'])           # it exists
            talk.add_note(q['agent'], q['text'], q.get('attach'))
        elif path == 'done':
            talk.change_note(q['id'], done=bool(q['done']))
        elif path == 'send-note':
            note = talk.change_note(q['id'], read=True)
            office.talk_changed()
            return {'agent': office.send(note['agent'], note['text'], (),
                                         note['attach'])}
        else:
            raise ValueError(f'The page cannot do "{path}".')
        office.talk_changed()
        return {}


def keep_sent(url):
    """Keeps a picture sent by the browser (a data: URL); returns its name."""
    head, _, body = url.partition(',')
    kind = head.removeprefix('data:').removesuffix(';base64')
    ends = {v: k for k, v in talk.PICTURES.items()}
    if kind not in ends:
        raise ValueError('Send a PNG, JPEG, GIF or WebP picture.')
    path = places.files() / f'sent{ends[kind]}'
    path.write_bytes(base64.b64decode(body))
    name = talk.keep_picture(path)
    path.unlink()
    return name


def handler(studio):
    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *args):
            pass

        def send(self, body, kind='application/json', status=200):
            if not isinstance(body, bytes):
                body = json.dumps(body).encode()
            self.send_response(status)
            self.send_header('Content-Type', kind)
            self.send_header('Content-Length', str(len(body)))
            self.send_header('Cache-Control', 'no-store')
            self.send_header('X-Content-Type-Options', 'nosniff')
            try:
                self.end_headers()
                self.wfile.write(body)
            except (BrokenPipeError, ConnectionResetError):
                self.close_connection = True    # the page went away

        def guarded(self, action):
            # Other web sites must not reach the agents through the browser.
            host = self.headers.get('Host', '')
            origin = self.headers.get('Origin')
            if host.rpartition(':')[0] not in ('localhost', '127.0.0.1') or (
                    origin and urlparse(origin).netloc != host) or (
                    self.command == 'POST'
                    and self.headers.get('X-Studio') != 'yes'):
                return self.send({'error': 'Not from here.'}, status=403)
            try:
                action()
            except (BrokenPipeError, ConnectionResetError):
                pass
            except (ValueError, KeyError, TypeError, OSError) as e:
                self.send({'error': f'{e}'}, status=400)

        def do_GET(self):
            self.guarded(self.get)

        def do_POST(self):
            self.guarded(self.post)

        def module(self, path):
            """(module, name) of /m/MODULE/NAME."""
            _, _, name, what = path.split('/', 3)
            return studio.module(name), what

        def get(self):
            url = urlparse(self.path)
            path = unquote(url.path)
            q = {k: v[0] for k, v in parse_qs(url.query).items()}
            if path == '/':
                self.file(PAGE / 'index.html')
            elif path.startswith('/page/'):
                self.file(PAGE / Path(path).name)
            elif path.startswith('/m/'):
                module, what = self.module(path)
                if what in ('page.js', 'page.css'):
                    self.file(module.folder / what)
                else:
                    status, kind, body = module.ask('GET', what, q)
                    self.send(body, kind, status)
            elif path == '/state':
                self.send(studio.state())
            elif path == '/changes':
                jobs = studio.office.jobs
                self.send(jobs.changes(studio.office.talk(q['agent']).job
                                       or jobs.find(q['agent'])))
            elif path == '/history':
                self.send(studio.office.history(q['agent']))
            elif path == '/picture':
                picture = talk.picture_path(q['name'])
                self.send(picture.read_bytes(),
                          talk.PICTURES[picture.suffix])
            elif path == '/events':
                self.events(q.get('page', ''))
            else:
                self.send({'error': 'Not found.'}, status=404)

        def file(self, path):
            if path.suffix not in KINDS or not path.is_file():
                return self.send({'error': 'Not found.'}, status=404)
            self.send(path.read_bytes(),
                      KINDS[path.suffix] + '; charset=utf-8')

        def events(self, page):
            """Everything that happens, as it happens."""
            mine = queue.Queue()
            with studio.office.guard:
                studio.office.watchers.add(mine)
            try:
                self.send_response(200)
                self.send_header('Content-Type', 'text/event-stream')
                self.send_header('Cache-Control', 'no-store')
                self.end_headers()
                while True:
                    try:
                        data = json.dumps(mine.get(timeout=HEARTBEAT))
                    except queue.Empty:
                        data = '{"type": "alive"}'
                    self.wfile.write(f'data: {data}\n\n'.encode())
                    self.wfile.flush()
            finally:
                with studio.office.guard:
                    studio.office.watchers.discard(mine)
                studio.office.desktop.gone(page)

        def post(self):
            size = int(self.headers.get('Content-Length', 0))
            if size > BODY_LIMIT:
                raise ValueError('That is too much for one message.')
            q = json.loads(self.rfile.read(size))
            path = unquote(urlparse(self.path).path)
            if path.startswith('/m/'):
                module, what = self.module(path)
                status, kind, body = module.ask('POST', what, q)
                self.send(body, kind, status)
            else:
                self.send(studio.post(path.lstrip('/'), q))
    return Handler


def serve(port, browser, stand_in):
    import agents
    from stand_in import StandIn
    try:
        server = ThreadingHTTPServer(('127.0.0.1', port), BaseHTTPRequestHandler)
    except OSError:
        raise ValueError(f'Port {port} is in use. Is the studio already open? '
                         f'http://localhost:{port}/') from None
    server.daemon_threads = True
    studio = Studio(StandIn if stand_in else agents.claude)
    server.RequestHandlerClass = handler(studio)
    url = f'http://localhost:{port}/'
    print(f'{url} (Ctrl+C stops it)', flush=True)
    if not stand_in:
        studio.office.desktop.address = url
    if browser:
        webbrowser.open(url)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        studio.close()


# --- Commands ---------------------------------------------------------------

def parser():
    p = argparse.ArgumentParser(
        description=__doc__,
        formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest='command', required=True, metavar='command')

    def command(name, text):
        return sub.add_parser(name, help=text, description=text)
    c = command('page', 'start the studio')
    c.add_argument('--port', type=int, default=PORT)
    c.add_argument('--no-browser', action='store_true')
    c.add_argument('--stand-in', action='store_true',
                   help='agents that are not Claude, to try the page')
    command('modules', 'the modules and agents it finds')
    c = command('ask', 'ask the owner on the page')
    c.add_argument('text')
    c.add_argument('--option', action='append', default=[],
                   metavar='TITLE|DETAIL|PICTURE')
    c.add_argument('--agent', help='who asks',
                   default=os.environ.get('STUDIO_AGENT', 'terminal'))
    c.add_argument('--wait', action='store_true')
    c = command('wait', 'until the owner sends a note or an answer')
    command('notes', 'open notes and unanswered questions')
    c = command('reply', 'answer a note')
    c.add_argument('number', type=int)
    c.add_argument('text')
    c = command('done', 'close a note')
    c.add_argument('number', type=int)
    return p


def with_sdk():
    """The page needs the Agent SDK: starts again through uv, which gets it."""
    try:
        import claude_agent_sdk  # noqa: F401
    except ImportError:
        if not shutil.which('uv'):
            raise ValueError('Install uv first: https://docs.astral.sh/uv/'
                             ) from None
        os.execvp('uv', ['uv', 'run', '-q', '--no-project', '--with', SDK,
                         'python', *sys.argv])


def work(o):
    if o.command == 'page':
        if not o.stand_in:
            if not shutil.which('claude'):
                raise ValueError('Claude Code ("claude") is not installed.')
            with_sdk()
        elif not os.environ.get('STUDIO_STAND_IN'):
            os.environ['STUDIO_STAND_IN'] = 'yes'   # places.py reads it
            os.execv(sys.executable, [sys.executable, *sys.argv])
        serve(o.port, not o.no_browser, o.stand_in)
    elif o.command == 'modules':
        import agents
        for m in modules.find().values():
            print(f'{m.name:10} {m.title}, for the agent "{m.agent}"')
        for path in sorted(places.AGENTS.rglob('*.md')):
            a = agents.read_agent(path)
            print(f'agent {a["name"]}'
                  + (f' (of {a["reports_to"]})' if a['reports_to'] else '')
                  + f': {a["description"]}')
    elif o.command == 'ask':
        options = []
        for text in o.option:
            title, detail, picture = [*text.split('|'), '', ''][:3]
            options.append({'title': title, 'detail': detail,
                            'picture': picture})
        number = talk.add_question(o.agent, o.text, options)
        print(f'Question {number} is on the page.', flush=True)
    elif o.command == 'notes':
        said = talk.load()
        for n in said['notes']:
            if not n['done']:
                print(talk.note_text(n))
        for q in said['questions']:
            if not q['answered']:
                print(f'Question {q["id"]} waits for an answer: {q["text"]}')
    elif o.command == 'reply':
        talk.change_note(o.number, reply=o.text)
    elif o.command == 'done':
        talk.change_note(o.number, done=True)
    if o.command == 'wait' or getattr(o, 'wait', False):
        print('\n'.join(talk.wait()))


def main():
    try:
        work(parser().parse_args())
    except ValueError as e:
        sys.exit(f'studio.py: {e}')
    except KeyboardInterrupt:
        sys.exit(130)


if __name__ == '__main__':
    main()
