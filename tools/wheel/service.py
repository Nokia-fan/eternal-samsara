"""Public game identity and collection. Run behind the local nginx gateway."""
import hashlib, hmac, json, os, re, secrets, sqlite3, time
from pathlib import Path
from http.cookies import SimpleCookie
from http.server import BaseHTTPRequestHandler, HTTPServer

root = Path(__file__).resolve().parent
state = Path(os.environ.get('STATE_DIRECTORY', '.'))
keyfile = state/'key'
if not keyfile.exists():
    with keyfile.open('xb') as f:
        f.write(secrets.token_bytes(32))
key = keyfile.read_bytes()
assert len(key) == 32
db = sqlite3.connect(state/'game.db')
db.executescript("""
CREATE TABLE IF NOT EXISTS players(id TEXT PRIMARY KEY, lookup BLOB UNIQUE, album TEXT DEFAULT '{}', rev INTEGER DEFAULT 0, decks TEXT DEFAULT '{}');
CREATE TABLE IF NOT EXISTS sessions(token BLOB PRIMARY KEY, player TEXT, expires INTEGER);
""")
try:
    db.execute("ALTER TABLE players ADD COLUMN decks TEXT DEFAULT '{}'")
except sqlite3.OperationalError:
    pass
cookie = '__Secure-ew'
origin = 'https://homekey.top'
def digest(token):
    return hashlib.sha256(token.encode()).digest()

class Handler(BaseHTTPRequestHandler):
    def log_message(self,*args): pass
    def send(self,status,body='',kind='text/plain',session=None,checked_player=None):
        self.send_response(status)
        self.send_header('Cache-Control','no-store')
        self.send_header('Content-Type',kind+'; charset=utf-8')
        if checked_player:
            # Only /check (an internal nginx subrequest) sets this header.
            self.send_header('X-Wheel-Player',checked_player)
        if session is not None:
            age = 2592000 if session else 0
            self.send_header('Set-Cookie',f'{cookie}={session}; Max-Age={age}; Path=/wheel/; Secure; HttpOnly; SameSite=Strict')
        self.end_headers()
        self.wfile.write(body.encode())
    def player(self):
        jar = SimpleCookie(self.headers.get('Cookie',''))
        self.token = digest(jar[cookie].value if cookie in jar else '')
        return db.execute('SELECT id,album,rev,decks FROM players JOIN sessions ON id=player WHERE token=? AND expires>?',(self.token,time.time())).fetchone()
    def do_GET(self):
        if self.path == '/check':
            jar = SimpleCookie(self.headers.get('Cookie',''))
            token = digest(jar[cookie].value if cookie in jar else '')
            who = db.execute('SELECT player FROM sessions JOIN players ON id=player WHERE token=? AND expires>?',(token,time.time())).fetchone()
            return self.send(204 if who else 401,checked_player=who[0] if who else None)
        p = self.player()
        if self.path != '/wheel/': return self.send(404)
        if not p: return self.send(200,(root/'login.html').read_text(),'text/html')
        data = json.dumps(p).replace('<',r'\u003c')
        script = (root/'sync.js').read_text().replace('PLAYER_DATA',data)
        html = (root/'game/index.html').read_text()
        return self.send(200,html.replace('<script src="index.js">','<script>'+script+'</script><script src="index.js">'),'text/html')
    def do_POST(self):
        if self.headers.get('Origin') != origin or self.headers.get('Content-Type') != 'application/json':
            return self.send(403)
        n = int(self.headers.get('Content-Length','0'))
        if not 0 < n <= 65536: return self.send(413)
        try: data = json.loads(self.rfile.read(n))
        except (ValueError,RecursionError): return self.send(400)
        if type(data) != dict: return self.send(400)
        p = self.player()
        if self.path == '/wheel/login':
            phrase = data.get('phrase')
            if type(phrase)!=str or not 12 <= len(phrase.strip()) <= 128 or phrase != phrase.strip():
                return self.send(400,'密语须为 12 到 128 个字符，首尾不留空格。')
            # Keyed lookup, with memory-hard derivation before matching.
            slow = hashlib.scrypt(phrase.encode(),salt=key,n=2**17,r=8,p=1,maxmem=192*1024**2)
            lookup = hmac.digest(key,slow,'sha256')
            token = secrets.token_urlsafe(32)
            with db:
                db.execute('DELETE FROM sessions WHERE expires<=? OR token=?',(time.time(),self.token))
                db.execute('INSERT OR IGNORE INTO players(id,lookup) VALUES(?,?)',(secrets.token_hex(16),lookup))
                db.execute('INSERT INTO sessions SELECT ?,id,? FROM players WHERE lookup=?',(digest(token),time.time()+2592000,lookup))
            return self.send(204,session=token)
        if not p: return self.send(401)
        if self.path == '/wheel/logout':
            with db: db.execute('DELETE FROM sessions WHERE token=?',(self.token,))
            return self.send(204,session='')
        if self.path != '/wheel/save': return self.send(404)
        if data.get('id') != p[0]: return self.send(409)
        if data.get('read') is True:
            snapshot = {'rev': p[2], 'decks': json.loads(p[3] or '{}'), 'album': json.loads(p[1] or '{}')}
            return self.send(200,json.dumps(snapshot,ensure_ascii=False),'application/json')
        if data.get('rev') != p[2]: return self.send(409)
        has_album = 'album' in data
        has_decks = 'decks' in data
        if not has_album and not has_decks: return self.send(400)
        new_album = p[1]
        new_decks = p[3] if len(p) > 3 and p[3] else '{}'
        if has_album:
            album = data.get('album')
            if type(album)!=dict or len(album)>3000 or not all(re.fullmatch('[A-Za-z0-9-]{1,32}',k) and type(v)==int and 0<v<=10000000 for k,v in album.items()):
                return self.send(400)
            new_album = json.dumps(album)
        if has_decks:
            decks = data.get('decks')
            if type(decks)!=dict or len(decks)>40:
                return self.send(400)
            for dk, dv in decks.items():
                if type(dk)!=str or not 1 <= len(dk) <= 64 or dk.startswith('__') or type(dv)!=dict:
                    return self.send(400)
                m = dv.get('main', [])
                e = dv.get('extra', [])
                sd = dv.get('side', [])
                if type(m)!=list or type(e)!=list or type(sd)!=list or len(m)>60 or len(e)>25 or len(sd)>15:
                    return self.send(400)
                if not all(type(x)==str and re.fullmatch('[A-Za-z0-9_-]{1,32}',x) for x in m+e+sd):
                    return self.send(400)
            new_decks = json.dumps(decks, ensure_ascii=False)
        with db: db.execute('UPDATE players SET album=?,decks=?,rev=rev+1 WHERE id=?',(new_album,new_decks,p[0]))
        self.send(204)

if __name__ == '__main__':
    HTTPServer(('127.0.0.1',18863),Handler).serve_forever()
