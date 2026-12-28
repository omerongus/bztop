"""Runs one module.py and answers its page: host.py MODULE.PY SOCKET.

Started by modules.py. It ends when its input is closed, so it never outlives
the studio.
"""
import importlib.util
import json
import os
import socketserver
import sys
import threading
import traceback
from http.server import BaseHTTPRequestHandler
from pathlib import Path


def load(path):
    path = Path(path)
    # A module uses the code of its skill, and the studio's.
    sys.path[:0] = [str(path.parent), str(path.parents[1] / 'scripts'),
                    str(Path(__file__).parent)]
    spec = importlib.util.spec_from_file_location('module', path)
    module = importlib.util.module_from_spec(spec)
    sys.modules['module'] = module
    spec.loader.exec_module(module)
    return module


class Server(socketserver.ThreadingMixIn, socketserver.UnixStreamServer):
    daemon_threads = True


def handler(module):
    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *args):
            pass

        def address_string(self):
            return 'studio'

        def answer(self, functions):
            size = int(self.headers.get('Content-Length', 0))
            status, kind = 200, 'application/json'
            try:
                data = json.loads(self.rfile.read(size) or '{}')
                name = self.path.lstrip('/')
                if name not in functions:
                    raise ValueError(f'The module has no "{name}".')
                body = functions[name](data)
                if isinstance(body, tuple):
                    body, kind = body
                else:
                    body = json.dumps(body).encode()
            except Exception as e:
                if not isinstance(e, ValueError):
                    traceback.print_exc()
                status = 400
                body = json.dumps({'error': f'{e}' if isinstance(e, ValueError)
                                   else f'{type(e).__name__}: {e}'}).encode()
            self.send_response(status)
            self.send_header('Content-Type', kind)
            self.send_header('Content-Length', str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def do_GET(self):
            self.answer(getattr(module, 'GET', {}))

        def do_POST(self):
            self.answer(getattr(module, 'POST', {}))
    return Handler


def end_with_input():
    sys.stdin.buffer.read()
    os._exit(0)


if __name__ == '__main__':
    threading.Thread(target=end_with_input, daemon=True).start()
    module = load(sys.argv[1])
    address = sys.argv[2]
    server = Server(address + '.new', handler(module))
    os.rename(address + '.new', address)        # only when it is ready
    server.serve_forever()
