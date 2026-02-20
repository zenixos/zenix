#!/bin/zsh
# description: Test connectivity to a service host
set -euo pipefail

# SKILL_DIR from zenix dispatcher, fallback to SERVICE_DIR from shell env
: "${SKILL_DIR:=$SERVICE_DIR}"
PORT="${ZENIX_SERVICE_PORT:-8900}"

source "${ZENIX_ROOT:-$HOME/.zenix}/skills/system/zenix/lib/output-format.sh" 2>/dev/null || {
    ok() { echo "[ok] $*"; }
    warn() { echo "[warn] $*"; }
    err() { echo "[error] $*" >&2; }
}

if [[ -z "${1:-}" ]]; then
    echo "Usage: zenix service ping <host>"
    exit 1
fi

host="$1"

echo "Pinging $host:$PORT..."

# Measure latency
start_time=$(python3 -c "import time; print(int(time.time() * 1000))")

response=$(curl -s --connect-timeout 5 --max-time 5 \
    "http://${host}:${PORT}/health" 2>/dev/null) || response=""

end_time=$(python3 -c "import time; print(int(time.time() * 1000))")
latency_ms=$((end_time - start_time))

if [[ -z "$response" ]]; then
    err "No response from $host:$PORT"
    exit 1
fi

status=$(echo "$response" | jq -r '.status // "unknown"')
remote_host=$(echo "$response" | jq -r '.host // "unknown"')

if [[ "$status" == "ok" ]]; then
    ok "Connected to $remote_host (${latency_ms}ms)"
else
    warn "Unexpected response: $response"
fi

# Fetch services
echo ""
echo "Services:"
services_response=$(curl -s --connect-timeout 5 --max-time 5 \
    "http://${host}:${PORT}/services" 2>/dev/null) || services_response=""

if [[ -n "$services_response" ]]; then
    echo "$services_response" | jq -r '.skills[] | "  \(.name) (\(.mode // "fastest"))"' 2>/dev/null || echo "  (unable to parse)"
else
    echo "  (unable to fetch)"
fi
