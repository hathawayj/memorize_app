"""Serve MemoryVerse and private weekly links. Put behind HTTPS for remote use."""
import argparse
import hashlib
import json
import secrets
import sqlite3
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlsplit

ROOT = Path(__file__).resolve().parent
PUBLIC = {'/', '/index.html', '/app.js', '/style.css', '/schedule.mjs', '/shares.mjs', '/sharing.js'}


class Handler(SimpleHTTPRequestHandler):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, directory=str(ROOT), **kwargs)

    def do_GET(self):
        path = urlsplit(self.path).path
        if path == '/api/week':
            return self.week('read')
        if path not in PUBLIC and path not in {'/assets/' + f.name for f in (ROOT/'assets').iterdir() if f.is_file()}:
            return self.send_error(404)
        super().do_GET()

    def do_HEAD(self):
        if urlsplit(self.path).path not in PUBLIC:
            return self.send_error(404)
        super().do_HEAD()

    def do_POST(self):
        self.week('create')

    def do_PUT(self):
        self.week('update')

    def do_DELETE(self):
        self.week('remove')

    def reply(self, status, value):
        body = json.dumps(value).encode()
        self.send_response(status)
        self.send_header('Content-Type', 'application/json')
        self.send_header('Cache-Control', 'no-store')
        self.send_header('Content-Length', str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def week(self, action):
        if self.path != '/api/week':
            return self.send_error(404)
        data = None
        if action in ('create', 'update'):
            try:
                length = int(self.headers.get('Content-Length', 0))
                if not 0 < length <= 2_000_000:
                    return self.send_error(413)
                data = json.loads(self.rfile.read(length))
                if data['level'] != 'week' or data['format'] != 'everleaf-share' or not isinstance(data['cards'], list):
                    raise ValueError()
                allowed = {'id','ref','text','number','chapter','bookName','edition'}
                if any(not isinstance(c,dict) or set(c)-allowed for c in data['cards']):
                    raise ValueError()
            except (KeyError, TypeError, ValueError):
                return self.send_error(400)
        with sqlite3.connect(self.server.store) as db:
            if action == 'create':
                reader, writer = secrets.token_urlsafe(32), secrets.token_urlsafe(32)
                db.execute('INSERT INTO shares VALUES(?,?,?)', (digest(reader), digest(writer), json.dumps(data)))
                return self.reply(201, {'reader':reader,'writer':writer})
            header = self.headers.get('Authorization','')
            if not header.startswith('Bearer '):
                return self.send_error(401)
            token = digest(header[7:])
            if action == 'read':
                row = db.execute('SELECT payload FROM shares WHERE reader=?',(token,)).fetchone()
                if row:
                    return self.reply(200, json.loads(row[0]))
            elif action == 'remove':
                if db.execute('DELETE FROM shares WHERE writer=?',(token,)).rowcount:
                    return self.reply(200, {})
            elif db.execute('UPDATE shares SET payload=? WHERE writer=?',(json.dumps(data),token)).rowcount:
                return self.reply(200, {})
            self.send_error(404)


def digest(token):
    return hashlib.sha256(token.encode()).hexdigest()


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--bind',default='127.0.0.1')
    parser.add_argument('--port',default=4173,type=int)
    parser.add_argument('--store',default=str(ROOT/'.weekly-shares.sqlite3'))
    args = parser.parse_args()
    with sqlite3.connect(args.store) as db:
        db.execute('CREATE TABLE IF NOT EXISTS shares(reader TEXT PRIMARY KEY, writer TEXT UNIQUE, payload TEXT NOT NULL)')
    server = ThreadingHTTPServer((args.bind,args.port),Handler)
    server.store = args.store
    server.serve_forever()
