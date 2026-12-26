"""A tiny site for the simulator: one show, twelve episodes, one video."""
import http.server, os, re, socketserver, sys

HERE = os.path.dirname(os.path.abspath(__file__))
VIDEO = os.path.join(HERE, 'v.mp4')
BASE = 'http://127.0.0.1:8765'


class Site(http.server.BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'

    def page(self, body):
        data = f'<!doctype html><html><head><meta charset="utf-8"></head><body>{body}</body></html>'.encode()
        self.send_response(200)
        self.send_header('Content-Type', 'text/html; charset=utf-8')
        self.send_header('Content-Length', str(len(data)))
        self.end_headers()
        if self.command != 'HEAD':
            self.wfile.write(data)

    def do_HEAD(self):
        self.do_GET()

    def do_GET(self):
        path = self.path.split('?')[0]
        if path == '/search':
            return self.page('<div class="item"><a href="/show">Lab Show</a></div>')
        if path == '/show':
            links = ''.join(f'<li><a href="/play/{i}">Episode {i}</a></li>' for i in range(1, 13))
            return self.page(f'<ul class="road">{links}</ul><ul class="road">{links}</ul>')
        if path.startswith('/play/'):
            return self.page(f'<video src="{BASE}/v.mp4" autoplay muted playsinline></video>')
        if path != '/v.mp4':
            self.send_response(404)
            self.send_header('Content-Length', '0')
            return self.end_headers()
        size = os.path.getsize(VIDEO)
        first, last, code = 0, size - 1, 200
        asked = re.match(r'bytes=(\d*)-(\d*)', self.headers.get('Range', ''))
        if asked:
            code = 206
            if asked[1]:
                first = int(asked[1])
                last = min(last, int(asked[2])) if asked[2] else last
            else:
                first = max(0, size - int(asked[2]))
        self.send_response(code)
        self.send_header('Content-Type', 'video/mp4')
        self.send_header('Accept-Ranges', 'bytes')
        self.send_header('Content-Length', str(last - first + 1))
        if code == 206:
            self.send_header('Content-Range', f'bytes {first}-{last}/{size}')
        self.end_headers()
        if self.command == 'HEAD':
            return
        with open(VIDEO, 'rb') as f:
            f.seek(first)
            left = last - first + 1
            try:
                while left > 0:
                    chunk = f.read(min(65536, left))
                    if not chunk:
                        break
                    self.wfile.write(chunk)
                    left -= len(chunk)
            except (BrokenPipeError, ConnectionResetError):
                pass


class Server(socketserver.ThreadingMixIn, http.server.HTTPServer):
    daemon_threads = True


Server(('127.0.0.1', 8765), Site).serve_forever()
