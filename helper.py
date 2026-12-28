#!/usr/bin/env python3
"""Plane Watch helper (Mac/Linux, or Windows with Python). Runs only on this computer."""
import json, os, threading, time, urllib.request, webbrowser
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

PORT = 8757
PAGE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "planewatch.html")
FEED = os.environ.get("PLANEWATCH_FEED", "https://opendata.adsb.fi/api")
lock, last = threading.Lock(), 0.0

class Handler(BaseHTTPRequestHandler):
    def reply(self, code, body, kind):
        self.send_response(code)
        self.send_header("Content-Type", kind)
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        global last
        u = urlparse(self.path)
        if u.path == "/":
            with open(PAGE, "rb") as f:
                return self.reply(200, f.read(), "text/html; charset=utf-8")
        if u.path != "/planes":
            return self.reply(404, b"Not found", "text/plain")
        try:
            q = parse_qs(u.query)
            lat, lon, dist = (float(q[k][0]) for k in ("lat", "lon", "dist"))
            if not (abs(lat) <= 90 and abs(lon) <= 180 and 0 < dist <= 100):
                raise ValueError
        except (KeyError, ValueError):
            return self.reply(400, b"{}", "application/json")
        try:
            with lock:  # the feed allows one request per second
                time.sleep(max(0, 1.2 - (time.time() - last)))
                last = time.time()
                req = urllib.request.Request(f"{FEED}/v3/lat/{lat}/lon/{lon}/dist/{dist:g}",
                                             headers={"User-Agent": "PlaneWatch/1.0 (personal home display)"})
                data = urllib.request.urlopen(req, timeout=12).read()
            json.loads(data)
            self.reply(200, data, "application/json")
        except Exception as e:
            print("Feed problem:", e)
            self.reply(502, b'{"error":"feed"}', "application/json")

    def log_message(self, *a):
        pass

if __name__ == "__main__":
    server = ThreadingHTTPServer(("127.0.0.1", PORT), Handler)
    print(f"Plane Watch is running at http://localhost:{PORT}\nLeave this window open. Close it to stop.")
    webbrowser.open(f"http://localhost:{PORT}")
    server.serve_forever()
