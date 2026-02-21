#!/bin/zsh
# description: Discover services from Tailscale peers
set -euo pipefail

# SKILL_DIR from zenix dispatcher, fallback to SERVICE_DIR from shell env
: "${SKILL_DIR:=$SERVICE_DIR}"
CACHE_DIR="${ZENIX_SERVICE_DATA:-${ZENIX_ROOT:-$HOME/.zenix}/data/service}/cache"
CACHE_FILE="$CACHE_DIR/services.yaml"
PORT="${ZENIX_SERVICE_PORT:-8900}"
TIMEOUT=3  # seconds per host

source "${ZENIX_ROOT:-$HOME/.zenix}/skills/system/zenix/lib/output-format.sh" 2>/dev/null || {
    ok() { echo "[ok] $*"; }
    warn() { echo "[warn] $*"; }
    err() { echo "[error] $*" >&2; }
}

mkdir -p "$CACHE_DIR"

# Get all Tailscale peers
if ! command -v tailscale &>/dev/null; then
    err "tailscale not installed"
    exit 1
fi

echo "Scanning Tailscale peers for services..."

# Get peer list
peers_json=$(tailscale status --json 2>/dev/null)
if [[ -z "$peers_json" ]]; then
    err "Failed to get Tailscale status"
    exit 1
fi

# Extract self and peer hostnames
self_host=$(echo "$peers_json" | jq -r '.Self.HostName // empty')
peer_hosts=$(echo "$peers_json" | jq -r '.Peer | to_entries[] | select(.value.Online == true) | .value.HostName // empty' 2>/dev/null)

all_hosts="$self_host"
if [[ -n "$peer_hosts" ]]; then
    all_hosts="$all_hosts"$'\n'"$peer_hosts"
fi

# Temporary file for results
temp_file=$(mktemp)
trap "rm -f $temp_file" EXIT

echo "scanned_at: $(date -Iseconds)" > "$temp_file"
echo "services:" >> "$temp_file"

# Scan each host
for host in $all_hosts; do
    [[ -z "$host" ]] && continue

    echo -n "  Scanning $host... "

    # Measure latency and fetch services
    start_time=$(python3 -c "import time; print(int(time.time() * 1000))")

    response=$(curl -s --connect-timeout "$TIMEOUT" --max-time "$TIMEOUT" \
        "http://${host}:${PORT}/services" 2>/dev/null) || response=""

    end_time=$(python3 -c "import time; print(int(time.time() * 1000))")
    latency_ms=$((end_time - start_time))

    if [[ -z "$response" ]]; then
        echo "no response"
        continue
    fi

    # Parse response and add to cache
    skills=$(echo "$response" | jq -r '.skills[]?.name // empty' 2>/dev/null)

    if [[ -z "$skills" ]]; then
        echo "no skills"
        continue
    fi

    skill_count=$(echo "$skills" | wc -l | tr -d ' ')
    echo "$skill_count skill(s)"

    # Add each skill to cache
    for skill in $skills; do
        skill_data=$(echo "$response" | jq ".skills[] | select(.name == \"$skill\")" 2>/dev/null)
        mode=$(echo "$skill_data" | jq -r '.mode // "fastest"')
        accounts=$(echo "$skill_data" | jq -c '.accounts // null')
        commands=$(echo "$skill_data" | jq -c '.commands // {}')

        # Check if skill section exists
        if ! grep -q "^  $skill:$" "$temp_file" 2>/dev/null; then
            echo "  $skill:" >> "$temp_file"
            echo "    mode: $mode" >> "$temp_file"
            echo "    hosts:" >> "$temp_file"
        fi

        # Add host entry
        echo "      $host:" >> "$temp_file"
        echo "        latency_ms: $latency_ms" >> "$temp_file"
        echo "        accounts: $accounts" >> "$temp_file"
        echo "        commands: $commands" >> "$temp_file"
    done
done

# Validate and save
if grep -q "^  [a-z]" "$temp_file" 2>/dev/null; then
    mv "$temp_file" "$CACHE_FILE"
    ok "Cache updated: $CACHE_FILE"

    # Summary
    skill_count=$(grep -c "^  [a-z].*:$" "$CACHE_FILE" 2>/dev/null || echo 0)
    echo "  Found $skill_count service(s)"
else
    warn "No services found"
    # Still save empty cache
    echo "scanned_at: $(date -Iseconds)" > "$CACHE_FILE"
    echo "services: {}" >> "$CACHE_FILE"
fi
