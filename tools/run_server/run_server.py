#!/usr/bin/env python3
"""Cadavire skate RUN receiver (T 2026-12-14: "add a ghost function that you could tap the data from",
"should show device played on", "not to player to backend").

The game (SkateRun, scripts/skate/skate_run.gd) POSTs one JSON chunk per minute of play (and one per
app switch) to /runs. This server stores each chunk as a file and lets a reader with a token list and
fetch them. Standard library only (Python 3.8+). Run it behind your HTTPS web server (Caddy / nginx):
the web build is served over HTTPS, so a plain-http receiver would be blocked by the browser.

Endpoints
  POST /runs                  a chunk (Content-Type text/plain, JSON body, "key" must match RUNS_KEY)
  GET  /runs?since=&limit=    the list of stored chunks (needs  Authorization: Bearer <RUNS_READ_TOKEN>)
  GET  /runs/<day>/<file>     one chunk (same token)
  GET  /health                "ok"

Settings (environment variables)
  RUNS_DIR         where chunks go             default /var/lib/cadavire-runs
  RUNS_BIND        listen address              default 127.0.0.1 (the web server proxies to it)
  RUNS_PORT        listen port                 default 8787
  RUNS_ORIGIN      the page allowed to POST    default https://metaridley-jpg.github.io
  RUNS_KEY         the game's public tag       default cadavire-skate-v1 (not a secret)
  RUNS_READ_TOKEN  the reader's secret         no default: reads are OFF until you set it
  RUNS_MAX_BYTES   largest chunk               default 2000000
  RUNS_PER_MIN     POSTs per client per minute default 30

Privacy: no IP address is stored (the rate limit keeps it in memory for one minute only).
"""
import hmac
import json
import os
import re
import sys
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlparse

RUNS_DIR = os.environ.get("RUNS_DIR", "/var/lib/cadavire-runs")
BIND = os.environ.get("RUNS_BIND", "127.0.0.1")
PORT = int(os.environ.get("RUNS_PORT", "8787"))
ORIGIN = os.environ.get("RUNS_ORIGIN", "https://metaridley-jpg.github.io")
KEY = os.environ.get("RUNS_KEY", "cadavire-skate-v1")
READ_TOKEN = os.environ.get("RUNS_READ_TOKEN", "")
MAX_BYTES = int(os.environ.get("RUNS_MAX_BYTES", "2000000"))
PER_MIN = int(os.environ.get("RUNS_PER_MIN", "30"))

SESSION_RE = re.compile(r"^[0-9a-f]{1,40}$")
MAP_RE = re.compile(r"^[a-z]{1,16}$")
DAY_RE = re.compile(r"^\d{4}-\d{2}-\d{2}$")
FILE_RE = re.compile(r"^[0-9a-f]{1,40}_\d{4,6}\.json$")

_hits = {}
_hits_lock = threading.Lock()


def _rate_ok(client):
    now = time.time()
    with _hits_lock:
        recent = [t for t in _hits.get(client, []) if now - t < 60.0]
        if len(recent) >= PER_MIN:
            _hits[client] = recent
            return False
        recent.append(now)
        _hits[client] = recent
        if len(_hits) > 10000:                      # forget idle clients
            for k in [k for k, v in _hits.items() if not v or now - v[-1] > 60.0]:
                del _hits[k]
        return True


def validate(d):
    """A chunk is kept only if it has the game's shape. Returns an error string or None."""
    if not isinstance(d, dict):
        return "not an object"
    if not hmac.compare_digest(str(d.get("key", "")), KEY):
        return "bad key"
    if not SESSION_RE.match(str(d.get("session", ""))):
        return "bad session"
    seq = d.get("seq")
    if not isinstance(seq, int) or not 0 <= seq <= 999999:
        return "bad seq"
    if not MAP_RE.match(str(d.get("map", ""))):
        return "bad map"
    if not isinstance(d.get("rows", []), list) or not isinstance(d.get("events", []), list):
        return "bad rows"
    return None


def store(d):
    day = time.strftime("%Y-%m-%d", time.gmtime())
    folder = os.path.join(RUNS_DIR, day)
    os.makedirs(folder, exist_ok=True)
    d = dict(d)
    d.pop("key", None)
    d["received_at"] = int(time.time())
    name = "%s_%04d.json" % (d["session"], d["seq"])
    tmp = os.path.join(folder, "." + name + ".tmp")
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(d, f, separators=(",", ":"))
    os.replace(tmp, os.path.join(folder, name))     # never a half-written file
    return "%s/%s" % (day, name)


def listing(since=0, limit=200):
    out = []
    if not os.path.isdir(RUNS_DIR):
        return out
    for day in sorted(os.listdir(RUNS_DIR), reverse=True):
        if not DAY_RE.match(day):
            continue
        folder = os.path.join(RUNS_DIR, day)
        for name in os.listdir(folder):
            if not FILE_RE.match(name):
                continue
            st = os.stat(os.path.join(folder, name))
            if st.st_mtime >= since:
                out.append({"path": "%s/%s" % (day, name), "size": st.st_size, "mtime": int(st.st_mtime)})
    out.sort(key=lambda r: r["mtime"], reverse=True)
    return out[:limit]


class Handler(BaseHTTPRequestHandler):
    server_version = "cadavire-runs/1"

    def log_message(self, fmt, *args):          # no IPs in the log
        sys.stderr.write("%s %s\n" % (time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()), fmt % args))

    def _cors(self):
        self.send_header("Access-Control-Allow-Origin", ORIGIN)
        self.send_header("Access-Control-Allow-Methods", "POST, GET, OPTIONS")
        self.send_header("Access-Control-Allow-Headers", "Content-Type, Authorization")
        self.send_header("Access-Control-Max-Age", "86400")
        self.send_header("Vary", "Origin")

    def _send(self, code, body=b"", ctype="application/json"):
        self.send_response(code)
        self._cors()
        if body:
            self.send_header("Content-Type", ctype)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        if body:
            self.wfile.write(body)

    def _client(self):
        fwd = self.headers.get("X-Forwarded-For", "")
        return fwd.split(",")[0].strip() if fwd else self.client_address[0]

    def _reader(self):
        if not READ_TOKEN:
            return False
        auth = self.headers.get("Authorization", "")
        return auth.startswith("Bearer ") and hmac.compare_digest(auth[7:], READ_TOKEN)

    def do_OPTIONS(self):
        self._send(204)

    def do_POST(self):
        if urlparse(self.path).path.rstrip("/") != "/runs":
            return self._send(404)
        if not _rate_ok(self._client()):
            return self._send(429)
        try:
            n = int(self.headers.get("Content-Length", "-1"))
        except ValueError:
            n = -1
        if n < 0:
            return self._send(411)
        if n > MAX_BYTES:
            return self._send(413)
        try:
            d = json.loads(self.rfile.read(n).decode("utf-8"))
        except (ValueError, UnicodeDecodeError):
            return self._send(400, b'{"error":"not json"}')
        err = validate(d)
        if err:
            return self._send(400, json.dumps({"error": err}).encode())
        path = store(d)
        self._send(201, json.dumps({"stored": path}).encode())

    def do_GET(self):
        u = urlparse(self.path)
        parts = [p for p in u.path.split("/") if p]
        if parts == ["health"]:
            return self._send(200, b"ok", "text/plain")
        if not parts or parts[0] != "runs":
            return self._send(404)
        if not self._reader():
            return self._send(401)
        if len(parts) == 1:
            q = parse_qs(u.query)
            since = float(q.get("since", ["0"])[0] or 0)
            limit = max(1, min(5000, int(q.get("limit", ["200"])[0] or 200)))
            return self._send(200, json.dumps(listing(since, limit)).encode())
        if len(parts) == 3 and DAY_RE.match(parts[1]) and FILE_RE.match(parts[2]):
            f = os.path.join(RUNS_DIR, parts[1], parts[2])
            if os.path.isfile(f):
                with open(f, "rb") as fh:
                    return self._send(200, fh.read())
        return self._send(404)


def main():
    os.makedirs(RUNS_DIR, exist_ok=True)
    srv = ThreadingHTTPServer((BIND, PORT), Handler)
    sys.stderr.write("cadavire runs on %s:%d -> %s (reads %s)\n" % (BIND, PORT, RUNS_DIR, "on" if READ_TOKEN else "OFF"))
    srv.serve_forever()


if __name__ == "__main__":
    main()
