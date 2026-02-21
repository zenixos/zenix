#!/bin/zsh
# description: List cached services
set -euo pipefail

# SKILL_DIR from zenix dispatcher, fallback to SERVICE_DIR from shell env
: "${SKILL_DIR:=$SERVICE_DIR}"
CACHE_DIR="${ZENIX_SERVICE_DATA:-${ZENIX_ROOT:-$HOME/.zenix}/data/service}/cache"
CACHE_FILE="$CACHE_DIR/services.yaml"

source "${ZENIX_ROOT:-$HOME/.zenix}/skills/system/zenix/lib/output-format.sh" 2>/dev/null || {
    ok() { echo "[ok] $*"; }
    warn() { echo "[warn] $*"; }
}

# Check for --json flag
json_output=false
if [[ "${1:-}" == "--json" ]]; then
    json_output=true
fi

if [[ ! -f "$CACHE_FILE" ]]; then
    if $json_output; then
        echo '{"error": "no_cache", "message": "Run: zenix service scan"}'
    else
        warn "No service cache found. Run: zenix service scan"
    fi
    exit 1
fi

if $json_output; then
    yq -o json "$CACHE_FILE"
    exit 0
fi

# Human-readable output
scanned_at=$(yq '.scanned_at // "unknown"' "$CACHE_FILE")
echo "=== Cached Services ==="
echo "Last scan: $scanned_at"
echo ""

# Get services
services=$(yq -o json '.services // {}' "$CACHE_FILE")

if [[ "$services" == "{}" ]] || [[ "$services" == "null" ]]; then
    echo "(no services cached)"
    exit 0
fi

# Format output
python3 << 'PYTHON' - "$services"
import json
import sys

services = json.loads(sys.argv[1])

for skill_name, skill_data in services.items():
    mode = skill_data.get('mode', 'fastest')
    hosts = skill_data.get('hosts', {})

    print(f"{skill_name} (mode: {mode})")

    for host_name, host_data in hosts.items():
        latency = host_data.get('latency_ms', '?')
        accounts = host_data.get('accounts')

        if accounts is None:
            acc_str = "shared"
        elif isinstance(accounts, list):
            acc_str = ", ".join(accounts) if accounts else "no accounts"
        else:
            acc_str = str(accounts)

        print(f"  {host_name}: {latency}ms [{acc_str}]")

    print()
PYTHON
