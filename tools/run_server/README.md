# Cadavire run receiver (your Ubuntu server)

T (2026-12-14): "add a ghost function that you could tap the data from", "should show device played on", "not to player to backend".

The skate test sends one JSON **chunk** per minute of play to this server. Each chunk holds the ride, the events and the **device** it was played on. The player never sees the device info or the upload. The data shape is in `docs/skate-runs.md`.

```
iPhone (GitHub Pages, HTTPS)                 your server
  SkateRun --POST text/plain JSON--> Caddy / nginx (HTTPS, /runs) --> 127.0.0.1:8787 run_server.py
                                                                         |
                                                     /var/lib/cadavire-runs/<day>/<session>_<seq>.json
Claude / you --GET + Bearer token--> same path ----------------------------+
```

## 1. Install (one command)

What it does: it makes a `cadruns` system user, gets `run_server.py` from this repo, makes the data folder and a secret read token, then starts a systemd service on 127.0.0.1:8787. It is safe to run again: that updates the program, and keeps the token and the runs.

```
curl -fsSL https://raw.githubusercontent.com/MetaRidley-jpg/Cadbeta/main/tools/run_server/install.sh | sudo bash
```

It prints the **read token** at the end. Keep it secret: it reads every stored run, including the device info.

## 2. Point your HTTPS web server at it

The web build is HTTPS, so the browser blocks a plain-http receiver. Add ONE of these blocks to the site that already serves HTTPS.

**Caddy** (inside your site block; `/runs*` keeps the `/runs` prefix, which the receiver needs; Caddy sets `X-Forwarded-For` itself):
```
reverse_proxy /runs* 127.0.0.1:8787
```
Then reload it with `sudo systemctl reload caddy`.

**nginx** (inside your `server { ... }` block with `listen 443 ssl`; `proxy_pass` with no path keeps `/runs`):
```
location /runs {
    proxy_pass http://127.0.0.1:8787;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    client_max_body_size 2m;
}
```
Then check and reload it with `sudo nginx -t && sudo systemctl reload nginx`.

## 3. Tell the game the URL

Send Claude the URL (for example `https://your.domain/runs`). Claude sets `SkateRun.RUNS_URL` and pushes. To test before that, add it to the page address: `?skate&circuit&runs=https://your.domain/runs`.

## Anatomy

- `install.sh`
  - `set -euo pipefail`: stop on any error, any unset variable, or a failed step inside a pipe.
  - `useradd --system --no-create-home --shell /usr/sbin/nologin`: a user that cannot log in. If the receiver has a bug, the attacker gets this user, not root.
  - `py_compile` before `mv`: a broken download never replaces a working program.
  - `install -d -o cadruns -m 750`: only the service can write the data folder.
  - `umask 077` + `chmod 600` on `/etc/cadavire-runs.env`: only root can read the token file. systemd reads it as root, then starts the program as `cadruns`.
  - A plain system user, not systemd's `DynamicUser`: `DynamicUser` keeps the data behind a `/var/lib/private` symlink, which breaks some tools (Arch, NixOS reports).
- The unit
  - `ProtectSystem=strict` + `ReadWritePaths=`: the whole file system is read-only to the service, except the data folder.
  - `ProtectHome=yes`, `PrivateTmp=yes`, `NoNewPrivileges=yes`: no home folders, its own `/tmp`, no `setuid`.
  - `RUNS_BIND=127.0.0.1`: only the web server on this machine can reach it. Port 8787 is never open to the internet.
- `run_server.py` (standard library only)
  - `POST /runs`: it checks the size (2 MB), a rate limit (30 a minute per client, held in memory only) and the chunk shape, plus the game's public `key`. It writes to a temporary file, then renames it, so no reader ever sees half a file.
  - `GET /runs` and `GET /runs/<day>/<file>`: these need `Authorization: Bearer <token>`. Reads stay off until a token exists.
  - CORS allows only `https://metaridley-jpg.github.io`. The game sends `text/plain`, so the browser sends no pre-flight request.
  - No IP address is stored or logged.

## Look under the hood

- `systemctl status cadavire-runs`: is it running, and its last log lines.
- `journalctl -u cadavire-runs -f`: watch requests arrive live (`POST /runs ... 201`).
- `ss -ltnp | grep 8787`: the socket listens on 127.0.0.1 only.
- `curl -s http://127.0.0.1:8787/health`: answers `ok`.
- `curl -s -H "Authorization: Bearer $(sudo cut -d= -f2- /etc/cadavire-runs.env)" https://your.domain/runs | head`: the newest chunks, through HTTPS.
- `sudo ls /var/lib/cadavire-runs/$(date -u +%F)`: today's files.

## Honest limits

- The `key` ships inside the web page, so anyone can read it. It filters out random junk, not a person who wants to send fake runs. The rate limit and the size cap bound the damage.
- Chunks pile up forever. Clean up by hand: `sudo find /var/lib/cadavire-runs -name '*.json' -mtime +90 -delete` removes files older than 90 days.
