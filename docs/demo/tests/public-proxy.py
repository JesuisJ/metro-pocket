#!/usr/bin/env python3
"""Serve the page checks next to the *public* showcase page, on one local origin.

Browsers do not let a local checker page read a page from another site, so this small
proxy (standard library only, 127.0.0.1) serves:
  /__test/<file>  -> docs/demo/tests/<file> from this repository
  anything else   -> fetched live from the public base URL (status, type and bytes unchanged)
It prints the port, then serves until killed. Used by: sh scripts/test-demo-page.sh url <https-url>
"""
import http.server
import os
import sys
import urllib.error
import urllib.request

BASE = sys.argv[1].rstrip('/') + '/'
TESTS = os.path.dirname(os.path.abspath(__file__))
if not BASE.startswith('https://'):
    sys.exit('base must be an https URL')


class Handler(http.server.BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def send(self, code, ctype, body):
        self.send_response(code)
        self.send_header('Content-Type', ctype)
        self.send_header('Content-Length', str(len(body)))
        self.send_header('Cache-Control', 'no-store')
        self.end_headers()
        try:
            self.wfile.write(body)
        except (BrokenPipeError, ConnectionResetError):
            pass  # the browser closed the connection (e.g. page unloaded)

    def do_GET(self):
        path = self.path.split('?')[0].split('#')[0]
        if path.startswith('/__test/'):
            name = os.path.basename(path)
            f = os.path.join(TESTS, name)
            if name.endswith('.html') and os.path.isfile(f):
                return self.send(200, 'text/html; charset=utf-8', open(f, 'rb').read())
            return self.send(404, 'text/plain', b'not found')
        try:
            with urllib.request.urlopen(BASE + path.lstrip('/'), timeout=30) as r:
                self.send(r.status, r.headers.get('Content-Type', 'application/octet-stream'), r.read())
        except urllib.error.HTTPError as e:
            self.send(e.code, 'text/plain', b'upstream error')


srv = http.server.ThreadingHTTPServer(('127.0.0.1', 0), Handler)
print(srv.server_address[1], flush=True)
srv.serve_forever()
