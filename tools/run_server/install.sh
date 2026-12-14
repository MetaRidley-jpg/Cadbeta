#!/usr/bin/env bash
# Install (or update) the Cadavire skate run receiver as a systemd service on Ubuntu.
# Run as root. Safe to run again: it keeps the read token and the stored runs.
#   curl -fsSL https://raw.githubusercontent.com/MetaRidley-jpg/Cadbeta/main/tools/run_server/install.sh | sudo bash
# Then point your HTTPS web server at 127.0.0.1:8787 for the path /runs (tools/run_server/README.md).
set -euo pipefail

SRC_URL="https://raw.githubusercontent.com/MetaRidley-jpg/Cadbeta/main/tools/run_server/run_server.py"
APP=/opt/cadavire-runs
DATA=/var/lib/cadavire-runs
ENVF=/etc/cadavire-runs.env
UNIT=/etc/systemd/system/cadavire-runs.service

[ "$(id -u)" -eq 0 ] || { echo "run as root (sudo)" >&2; exit 1; }

# 1. a system user with no login and no home: the service runs as this, never as root
id -u cadruns >/dev/null 2>&1 || useradd --system --no-create-home --home-dir /nonexistent --shell /usr/sbin/nologin cadruns

# 2. the program (root-owned, read-only to the service) and the data folder (only the service writes)
install -d -m 755 "$APP"
curl -fsSL "$SRC_URL" -o "$APP/run_server.py.new"
python3 -I -m py_compile "$APP/run_server.py.new"
mv "$APP/run_server.py.new" "$APP/run_server.py"
chmod 644 "$APP/run_server.py"
install -d -o cadruns -g cadruns -m 750 "$DATA"

# 3. the reader's secret token, made once (root-only file; systemd reads it before it drops to cadruns)
if [ ! -s "$ENVF" ]; then
  ( umask 077; printf 'RUNS_READ_TOKEN=%s\n' "$(python3 -c 'import secrets; print(secrets.token_hex(24))')" > "$ENVF" )
fi
chmod 600 "$ENVF"

# 4. the service: local port only, a locked-down file system, restart on a crash
cat > "$UNIT" <<'EOF'
[Unit]
Description=Cadavire skate run receiver
After=network-online.target
Wants=network-online.target

[Service]
User=cadruns
Group=cadruns
EnvironmentFile=/etc/cadavire-runs.env
Environment=RUNS_DIR=/var/lib/cadavire-runs RUNS_BIND=127.0.0.1 RUNS_PORT=8787
ExecStart=/usr/bin/python3 -I /opt/cadavire-runs/run_server.py
Restart=on-failure
RestartSec=2
NoNewPrivileges=yes
ProtectSystem=strict
ProtectHome=yes
PrivateTmp=yes
ReadWritePaths=/var/lib/cadavire-runs

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable cadavire-runs >/dev/null
systemctl restart cadavire-runs
sleep 1
curl -fsS http://127.0.0.1:8787/health >/dev/null && echo "cadavire-runs: up on 127.0.0.1:8787"
echo "read token (keep it secret): $(cut -d= -f2- "$ENVF")"
