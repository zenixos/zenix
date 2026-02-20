# Watcher utilities - discovery, PID management, status

STATE_DIR="$HOME/.local/state/watchers"
PID_DIR="$STATE_DIR/pids"
LOG_DIR="$STATE_DIR/logs"
mkdir -p "$PID_DIR" "$LOG_DIR"

discover_watchers() { find "$ZENIX_ROOT/skills" -path "*/watchers/*.yaml" -type f 2>/dev/null | sort; }
get_watcher_name() { yaml_get "$1" "name"; }
get_pid_file() { echo "$PID_DIR/${1}.pid"; }
get_log_file() { echo "$LOG_DIR/${1}.log"; }

is_running() {
    local pid_file=$(get_pid_file "$1")
    [[ -f "$pid_file" ]] && kill -0 "$(cat "$pid_file")" 2>/dev/null && return 0
    rm -f "$pid_file" 2>/dev/null
    return 1
}

find_yaml_by_name() {
    local name="$1"
    while IFS= read -r f; do
        [[ "$(get_watcher_name "$f")" == "$name" ]] && echo "$f" && return 0
    done < <(discover_watchers)
    return 1
}
