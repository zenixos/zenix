#!/bin/zsh
# description: Start watchers
set -euo pipefail
# SKILL_DIR from zenix dispatcher, fallback to WATCHER_DIR from shell env
: "${SKILL_DIR:=$WATCHER_DIR}"
source "$ZENIX_ROOT/skills/system/zenix/lib/output-format.sh"
source "$SKILL_DIR/lib/yaml-parse.sh"
source "$SKILL_DIR/lib/watcher-utils.sh"

# Resolve action path: ./ relative to yaml, / absolute, else relative to ZENIX_ROOT
resolve_action() {
    local yaml_file="$1" action="$2"
    if [[ "$action" == ./* ]]; then
        echo "$(dirname "$yaml_file")/${action#./}"
    elif [[ "$action" == /* ]]; then
        echo "$action"
    else
        echo "$ZENIX_ROOT/$action"
    fi
}

start_fswatch() {
    local yaml_file="$1" name="$2"
    local pid_file=$(get_pid_file "$name") log_file=$(get_log_file "$name")
    local watch_path=$(yaml_get "$yaml_file" "path") debounce=$(yaml_get "$yaml_file" "debounce")
    debounce=${debounce:-15}

    local fswatch_args=(-0)
    while IFS= read -r e; do [[ -n "$e" ]] && fswatch_args+=(--event "$e"); done < <(yaml_get_array "$yaml_file" "events")
    while IFS= read -r p; do [[ -n "$p" ]] && fswatch_args+=(--exclude "$p"); done < <(yaml_get_array "$yaml_file" "exclude")

    local full_path; [[ "$watch_path" == /* ]] && full_path="$watch_path" || full_path="$ZENIX_ROOT/$watch_path"
    full_path="$(cd "$full_path" && pwd -P)"
    [[ ! -d "$full_path" ]] && { err "Path not found: $full_path"; return 1; }

    (
        exec > >(tee -a "$log_file") 2>&1
        echo -e "\n=== $name started $(date) ===\nWatching: $full_path\nDebounce: ${debounce}s\n"
        PENDING_DIR=$(mktemp -d)
        trap 'rm -rf "$PENDING_DIR"; echo "=== $name stopped $(date) ==="; exit 0' EXIT INT TERM

        (while true; do sleep 2; NOW=$(date +%s)
            for pf in "$PENDING_DIR"/*; do [[ -f "$pf" ]] || continue
                LAST=$(stat -f %m "$pf" 2>/dev/null || stat -c %Y "$pf")
                if [[ $((NOW - LAST)) -ge $debounce ]]; then
                    PATH_=$(head -1 "$pf"); ACTION=$(tail -1 "$pf"); rm -f "$pf"
                    [[ -f "$PATH_" ]] || continue
                    echo "$(date '+%H:%M:%S') [EXEC] $PATH_"
                    local ap=$(resolve_action "$yaml_file" "$ACTION")
                    [[ -x "$ap" ]] && "$ap" "$PATH_" || echo "[ERR] Not executable: $ap"
                fi
            done
        done) &
        CHECKER=$!

        parse_rules() {
            local in_rules=false m="" x="" c="" a="" n=0
            while IFS= read -r line; do
                [[ "$line" =~ ^rules: ]] && { in_rules=true; continue; }
                if $in_rules; then
                    if [[ "$line" =~ ^[[:space:]]*-[[:space:]]*match: ]]; then
                        [[ -n "$m" ]] && echo "RULE:$n:$m:$x:$c:$a" && ((n++))
                        m=$(echo "$line" | sed 's/.*match:[[:space:]]*//' | sed 's/["'\'']//g'); x="" c="" a=""
                    elif [[ "$line" =~ ^[[:space:]]+exclude: ]]; then x=$(echo "$line" | sed 's/.*exclude:[[:space:]]*//' | sed 's/["'\'']//g')
                    elif [[ "$line" =~ ^[[:space:]]+condition: ]]; then c=$(echo "$line" | sed 's/.*condition:[[:space:]]*//' | sed 's/["'\'']//g')
                    elif [[ "$line" =~ ^[[:space:]]+action: ]]; then a=$(echo "$line" | sed 's/.*action:[[:space:]]*//' | sed 's/["'\'']//g')
                    elif [[ "$line" =~ ^[a-zA-Z] ]]; then break; fi
                fi
            done < "$yaml_file"
            [[ -n "$m" ]] && echo "RULE:$n:$m:$x:$c:$a"
        }

        rule_m=() rule_x=() rule_c=() rule_a=()
        while IFS=: read -r _ _ m x c a; do rule_m+=("$m") rule_x+=("$x") rule_c+=("$c") rule_a+=("$a"); done < <(parse_rules)
        echo "Loaded ${#rule_m[@]} rules"

        fswatch "${fswatch_args[@]}" "$full_path" | while IFS= read -r -d $'\0' event; do
            [[ "$event" == *.md && -f "$event" ]] || continue
            REL="${event#$full_path/}"
            for i in {1..${#rule_m[@]}}; do
                echo "$REL" | grep -qE "${rule_m[$i]}" || continue
                [[ -n "${rule_x[$i]}" ]] && echo "$REL" | grep -qE "${rule_x[$i]}" && continue
                [[ -n "${rule_c[$i]}" ]] && ! eval "${rule_c[$i]} \"$event\"" 2>/dev/null && continue
                HASH=$(echo "$event:${rule_a[$i]}" | md5 2>/dev/null || echo "$event:${rule_a[$i]}" | md5sum | cut -d' ' -f1)
                PF="$PENDING_DIR/${HASH[1,16]}"
                [[ -f "$PF" ]] && echo "$(date '+%H:%M:%S') [UPDATE] $REL" || echo "$(date '+%H:%M:%S') [DETECT] $REL (${debounce}s)"
                echo "$event" > "$PF"; echo "${rule_a[$i]}" >> "$PF"
                break
            done
        done
        kill $CHECKER 2>/dev/null
    ) &
    echo $! > "$pid_file"
    ok "Started $name (PID: $!)"
}

start_cron() {
    local yaml_file="$1" name="$2"
    local schedule=$(yaml_get "$yaml_file" "schedule") action=$(yaml_get "$yaml_file" "action")
    [[ -z "$schedule" || -z "$action" ]] && { err "Missing schedule/action: $name"; return 1; }
    local ap=$(resolve_action "$yaml_file" "$action")
    local marker="# watchers:$name"
    crontab -l 2>/dev/null | grep -q "$marker" && { warn "Cron exists: $name"; return 0; }
    (crontab -l 2>/dev/null; echo "$schedule $ap $marker") | crontab -
    ok "Added cron: $name ($schedule)"
}

start_watcher() {
    local f="$1" name=$(get_watcher_name "$1") type=$(yaml_get "$1" "type")
    [[ -z "$name" || -z "$type" ]] && { err "Invalid: $f"; return 1; }
    case "$type" in
        fswatch) is_running "$name" && { warn "$name running"; return 0; }; start_fswatch "$f" "$name" ;;
        cron) start_cron "$f" "$name" ;;
        *) err "Unknown type: $type"; return 1 ;;
    esac
}

name="${1:-}"
if [[ -n "$name" ]]; then
    f=$(find_yaml_by_name "$name") || { err "Not found: $name"; exit 1; }
    start_watcher "$f"
else
    echo -e "${BLUE}[watchers]${NC} Starting all..."
    while IFS= read -r f; do start_watcher "$f"; done < <(discover_watchers)
fi
