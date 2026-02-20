#!/bin/zsh
# description: Stop the service daemon
set -euo pipefail

# SKILL_DIR from zenix dispatcher, fallback to SERVICE_DIR from shell env
: "${SKILL_DIR:=$SERVICE_DIR}"
DATA_DIR="${ZENIX_ROOT:-$HOME/.zenix}/data/service"
PID_FILE="$DATA_DIR/server.pid"

source "${ZENIX_ROOT:-$HOME/.zenix}/skills/system/zenix/lib/output-format.sh" 2>/dev/null || {
    ok() { echo "[ok] $*"; }
    warn() { echo "[warn] $*"; }
    err() { echo "[error] $*" >&2; }
}

if [[ ! -f "$PID_FILE" ]]; then
    warn "zenix-service not running (no PID file)"
    exit 0
fi

pid=$(cat "$PID_FILE")

if ! kill -0 "$pid" 2>/dev/null; then
    warn "zenix-service not running (stale PID file)"
    rm -f "$PID_FILE"
    exit 0
fi

echo "Stopping zenix-service (PID: $pid)..."
kill "$pid"

# Wait for graceful shutdown
for i in {1..10}; do
    if ! kill -0 "$pid" 2>/dev/null; then
        rm -f "$PID_FILE"
        ok "zenix-service stopped"
        exit 0
    fi
    sleep 0.5
done

# Force kill
warn "Forcing shutdown..."
kill -9 "$pid" 2>/dev/null || true
rm -f "$PID_FILE"
ok "zenix-service stopped (forced)"
