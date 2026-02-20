#!/bin/zsh
# description: Show service status
set -euo pipefail

# SKILL_DIR from zenix dispatcher, fallback to SERVICE_DIR from shell env
: "${SKILL_DIR:=$SERVICE_DIR}"
DATA_DIR="${ZENIX_ROOT:-$HOME/.zenix}/data/service"
PID_FILE="$DATA_DIR/server.pid"
PORT="${ZENIX_SERVICE_PORT:-8900}"

source "${ZENIX_ROOT:-$HOME/.zenix}/skills/system/zenix/lib/output-format.sh" 2>/dev/null || {
    ok() { echo "[ok] $*"; }
    warn() { echo "[warn] $*"; }
    err() { echo "[error] $*" >&2; }
}

echo "=== zenix-service Status ==="
echo ""

# Check daemon status
if [[ -f "$PID_FILE" ]]; then
    pid=$(cat "$PID_FILE")
    if kill -0 "$pid" 2>/dev/null; then
        ok "daemon: running (PID: $pid)"
    else
        warn "daemon: not running (stale PID file)"
    fi
else
    warn "daemon: not running"
fi

# Check port
if command -v lsof &>/dev/null; then
    if lsof -i ":$PORT" &>/dev/null; then
        ok "port: $PORT in use"
    else
        warn "port: $PORT not bound"
    fi
fi

# Check Tailscale
if command -v tailscale &>/dev/null; then
    if tailscale status &>/dev/null; then
        hostname=$(tailscale status --json 2>/dev/null | jq -r '.Self.HostName // "unknown"')
        ok "tailscale: connected ($hostname)"
    else
        warn "tailscale: not connected"
    fi
else
    warn "tailscale: not installed"
fi

# List hosted skills
echo ""
echo "Hosted skills:"
python3 -c "
import sys
sys.path.insert(0, '$SKILL_DIR/lib')
from server import discover_local_skills
skills = discover_local_skills()
if not skills:
    print('  (none)')
else:
    for s in skills:
        accounts = s.get('accounts')
        acc_str = f\" [{', '.join(accounts)}]\" if accounts else ' [shared]'
        print(f\"  {s['name']}: mode={s['mode']}{acc_str}\")
" 2>/dev/null || echo "  (unable to discover)"
