#!/bin/zsh
# Client-side service proxy for transparent remote skill invocation
#
# Usage (sourced by zenix dispatcher):
#   source lib/proxy.sh
#   if is_remote_skill "$skill"; then
#       invoke_remote "$skill" "$command" "$@"
#   fi

CACHE_DIR="${ZENIX_SERVICE_DATA:-${ZENIX_ROOT:-$HOME/.zenix}/data/service}/cache"
CACHE_FILE="$CACHE_DIR/services.yaml"
PORT="${ZENIX_SERVICE_PORT:-8900}"

# Get current user's Tailscale identity
get_current_user() {
    if command -v tailscale &>/dev/null; then
        tailscale status --json 2>/dev/null | jq -r '.Self.UserProfile.LoginName // empty'
    fi
    # Fallback
    echo "${USER:-unknown}"
}

# Check if skill is available remotely (and not locally)
is_remote_skill() {
    local skill="$1"

    # Check if skill exists locally
    local local_run
    for category in system core community local; do
        local_run="${ZENIX_ROOT:-$HOME/.zenix}/skills/$category/$skill/run"
        if [[ -x "$local_run" ]]; then
            return 1  # Local skill exists, not remote
        fi
    done

    # Check if skill exists in cache
    if [[ -f "$CACHE_FILE" ]]; then
        if yq -e ".services.$skill" "$CACHE_FILE" &>/dev/null; then
            return 0  # Remote skill found
        fi
    fi

    return 1  # Not found anywhere
}

# Get hosts for a skill from cache
get_skill_hosts() {
    local skill="$1"
    local user="$2"

    if [[ ! -f "$CACHE_FILE" ]]; then
        return
    fi

    # Get skill data
    local skill_data
    skill_data=$(yq -o json ".services.$skill // {}" "$CACHE_FILE")

    if [[ "$skill_data" == "{}" ]]; then
        return
    fi

    local mode
    mode=$(echo "$skill_data" | jq -r '.mode // "fastest"')

    # Get hosts, filter by user account
    local hosts
    hosts=$(echo "$skill_data" | jq -r '.hosts | to_entries[] | .key' 2>/dev/null)

    local filtered_hosts=""
    for host in $hosts; do
        local accounts
        accounts=$(echo "$skill_data" | jq -r ".hosts[\"$host\"].accounts // null")

        # If accounts is null (shared), include host
        if [[ "$accounts" == "null" ]]; then
            filtered_hosts="$filtered_hosts $host"
            continue
        fi

        # Check if user in accounts list
        if echo "$accounts" | jq -e "index(\"$user\")" &>/dev/null; then
            filtered_hosts="$filtered_hosts $host"
        fi
    done

    echo "$filtered_hosts" | xargs
}

# Get best host based on mode and latency
get_best_host() {
    local skill="$1"
    local user="$2"
    local mode="$3"

    local hosts
    hosts=$(get_skill_hosts "$skill" "$user")

    if [[ -z "$hosts" ]]; then
        return 1
    fi

    if [[ "$mode" == "aggregate" ]]; then
        # Return all hosts for aggregate mode
        echo "$hosts"
    else
        # Return fastest host
        local best_host=""
        local best_latency=999999

        for host in $hosts; do
            local latency
            latency=$(yq ".services.$skill.hosts.$host.latency_ms // 999999" "$CACHE_FILE")
            if [[ "$latency" -lt "$best_latency" ]]; then
                best_latency="$latency"
                best_host="$host"
            fi
        done

        echo "$best_host"
    fi
}

# Get timeout for a skill command
get_command_timeout() {
    local skill="$1"
    local command="$2"
    local host="$3"

    if [[ ! -f "$CACHE_FILE" ]]; then
        echo 5000
        return
    fi

    # Try command-specific timeout
    local timeout
    timeout=$(yq ".services.$skill.hosts.$host.commands.$command.timeout_ms // 0" "$CACHE_FILE" 2>/dev/null)

    if [[ "$timeout" -gt 0 ]]; then
        echo "$timeout"
        return
    fi

    # Fallback to default
    echo 5000
}

# Invoke skill on remote host
invoke_remote_host() {
    local host="$1"
    local skill="$2"
    local command="$3"
    shift 3
    local args=("$@")

    local timeout_ms
    timeout_ms=$(get_command_timeout "$skill" "$command" "$host")
    local timeout_sec=$((timeout_ms / 1000 + 1))

    # Build JSON request
    local args_json
    args_json=$(printf '%s\n' "${args[@]}" | jq -R . | jq -s .)

    local request
    request=$(jq -n --argjson args "$args_json" '{"args": $args}')

    # Make request
    local response
    response=$(curl -s --connect-timeout 5 --max-time "$timeout_sec" \
        -X POST \
        -H "Content-Type: application/json" \
        -d "$request" \
        "http://${host}:${PORT}/${skill}/${command}" 2>/dev/null)

    if [[ -z "$response" ]]; then
        echo '{"ok": false, "error": "no_response", "host": "'"$host"'"}'
        return 1
    fi

    # Add host to response if not present
    if ! echo "$response" | jq -e '.host' &>/dev/null; then
        response=$(echo "$response" | jq --arg host "$host" '. + {host: $host}')
    fi

    echo "$response"
}

# Main remote invocation function
invoke_remote() {
    local skill="$1"
    local command="$2"
    shift 2
    local args=("$@")

    local user
    user=$(get_current_user)

    # Get skill mode
    local mode
    mode=$(yq ".services.$skill.mode // \"fastest\"" "$CACHE_FILE" 2>/dev/null)

    # Get hosts
    local hosts
    hosts=$(get_best_host "$skill" "$user" "$mode")

    if [[ -z "$hosts" ]]; then
        echo "[error] No hosts available for $skill" >&2
        echo "[info] Run: zenix service scan" >&2
        return 1
    fi

    if [[ "$mode" == "aggregate" ]]; then
        # Call all hosts, merge results
        local all_results=()
        local any_success=false

        for host in $hosts; do
            echo "[$host] Calling $skill $command..." >&2
            local result
            result=$(invoke_remote_host "$host" "$skill" "$command" "${args[@]}")
            all_results+=("$result")

            local ok
            ok=$(echo "$result" | jq -r '.ok // false')
            if [[ "$ok" == "true" ]]; then
                any_success=true
            fi
        done

        # Merge outputs
        for result in "${all_results[@]}"; do
            local ok host stdout
            ok=$(echo "$result" | jq -r '.ok // false')
            host=$(echo "$result" | jq -r '.host // "unknown"')
            stdout=$(echo "$result" | jq -r '.stdout // ""')

            if [[ "$ok" == "true" ]] && [[ -n "$stdout" ]]; then
                echo "$stdout"
            elif [[ "$ok" != "true" ]]; then
                local error
                error=$(echo "$result" | jq -r '.error // .stderr // "unknown error"')
                echo "[warn] $host: $error" >&2
            fi
        done

        $any_success && return 0 || return 1
    else
        # Single host (fastest mode)
        local host="$hosts"
        echo "[$host] Calling $skill $command..." >&2

        local result
        result=$(invoke_remote_host "$host" "$skill" "$command" "${args[@]}")

        local ok stdout stderr
        ok=$(echo "$result" | jq -r '.ok // false')
        stdout=$(echo "$result" | jq -r '.stdout // ""')
        stderr=$(echo "$result" | jq -r '.stderr // ""')

        if [[ -n "$stdout" ]]; then
            echo "$stdout"
        fi

        if [[ "$ok" != "true" ]]; then
            [[ -n "$stderr" ]] && echo "$stderr" >&2
            return 1
        fi

        return 0
    fi
}

# Trigger cache refresh on miss
refresh_cache_if_needed() {
    local skill="$1"

    # If skill not in cache, try to scan
    if [[ ! -f "$CACHE_FILE" ]] || ! yq -e ".services.$skill" "$CACHE_FILE" &>/dev/null; then
        echo "[info] Skill '$skill' not in cache, scanning..." >&2
        "${ZENIX_ROOT:-$HOME/.zenix}/skills/system/service/scripts/scan.sh" >&2
    fi
}
