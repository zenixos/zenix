#!/bin/zsh
# description: Start the service daemon
set -euo pipefail

# SKILL_DIR from zenix dispatcher, fallback to SERVICE_DIR from shell env
: "${SKILL_DIR:=$SERVICE_DIR}"
DATA_DIR="${ZENIX_ROOT:-$HOME/.zenix}/data/service"
PID_FILE="$DATA_DIR/server.pid"
LOG_FILE="$DATA_DIR/server.log"
PORT="${ZENIX_SERVICE_PORT:-8900}"

source "${ZENIX_ROOT:-$HOME/.zenix}/skills/system/zenix/lib/output-format.sh" 2>/dev/null || {
    ok() { echo "[ok] $*"; }
    warn() { echo "[warn] $*"; }
    err() { echo "[error] $*" >&2; }
}

mkdir -p "$DATA_DIR"

# Check if already running
if [[ -f "$PID_FILE" ]]; then
    pid=$(cat "$PID_FILE")
    if kill -0 "$pid" 2>/dev/null; then
        warn "zenix-service already running (PID: $pid)"
        exit 0
    fi
    rm -f "$PID_FILE"
fi

# Check dependencies
if ! command -v python3 &>/dev/null; then
    err "python3 not found"
    exit 1
fi

if ! command -v tailscale &>/dev/null; then
    warn "tailscale not found - running in local mode"
fi

# Start server
echo "Starting zenix-service on port $PORT..."
nohup python3 "$SKILL_DIR/lib/server.py" --port "$PORT" > "$LOG_FILE" 2>&1 &
server_pid=$!

# Wait a moment and check
sleep 1
if kill -0 "$server_pid" 2>/dev/null; then
    echo "$server_pid" > "$PID_FILE"
    ok "zenix-service started (PID: $server_pid)"
    echo "  Port: $PORT"
    echo "  Log: $LOG_FILE"
else
    err "Failed to start zenix-service"
    cat "$LOG_FILE"
    exit 1
fi
