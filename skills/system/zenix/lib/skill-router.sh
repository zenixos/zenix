#!/bin/zsh
#
# skill-router.sh - Auto-route commands to <skill>-<cmd>.sh scripts
#
# Usage in run files:
#   source "$ZENIX_DIR/lib/skill-router.sh"
#   skill_cmd "$@"
#
# Routing logic:
#   skill cmd args  → scripts/skill-router.sh args  (if exists)
#   skill --flag    → scripts/skill.sh --flag    (flags go to default)
#   skill args      → scripts/skill.sh args      (fallback)
#   skill           → scripts/skill.sh           (no args)
#   skill --help    → auto-generated help
#
# Script naming:
#   skill-router.sh    → subcommand (mutually exclusive)
#   _flag.sh        → flag (combinable, e.g., _once.sh → --once)
#
# Script metadata (in first 10 lines):
#   # description: What this does
#   # alias: -r          (optional short flag, for _*.sh only)
#

# Colors (matching list-format.sh style)
_BLUE='\033[0;34m'
_GREEN='\033[0;32m'
_DIM='\033[0;90m'
_NC='\033[0m'

# Get skill description from SKILL.md frontmatter
_get_skill_description() {
    local skill_dir="$1"
    [[ -f "$skill_dir/SKILL.md" ]] || return
    grep "^description:" "$skill_dir/SKILL.md" 2>/dev/null | head -1 | sed 's/^description:[[:space:]]*//'
}

# Get command/flag description from script (first 10 lines)
_get_cmd_description() {
    local script="$1"
    head -10 "$script" 2>/dev/null | grep "^# *description:" | head -1 | sed 's/^# *description:[[:space:]]*//'
}

# Get flag alias from script (first 10 lines)
_get_flag_alias() {
    local script="$1"
    head -10 "$script" 2>/dev/null | grep "^# *alias:" | head -1 | sed 's/^# *alias:[[:space:]]*//'
}

# Show help with auto-discovered commands and flags
_show_skill_help() {
    local skill_dir="$1"
    local skill_name="$2"
    local desc=$(_get_skill_description "$skill_dir")

    echo -e "${_GREEN}${skill_name}${_NC}${desc:+ - $desc}"
    echo ""
    # Don't show "zenix zenix" for zenix itself
    if [[ "$skill_name" == "zenix" ]]; then
        echo -e "${_DIM}Usage:${_NC} $skill_name [command] [args]"
    else
        echo -e "${_DIM}Usage:${_NC} zenix $skill_name [command] [args]"
    fi

    local scripts_dir="$skill_dir/scripts"
    local found_cmds=false
    local found_flags=false

    # Collect commands first
    local cmds=()
    for script in "$scripts_dir/${skill_name}"-*.sh(N); do
        [[ -f "$script" && -x "$script" ]] || continue
        found_cmds=true
        local basename=$(basename "$script" .sh)
        local cmd="${basename#${skill_name}-}"
        local cmd_desc=$(_get_cmd_description "$script")
        cmds+=("${_GREEN}${cmd}${_NC}: ${cmd_desc:-(no description)}")
    done

    # Check for default command
    local default_desc=""
    if [[ -x "$scripts_dir/${skill_name}.sh" ]]; then
        found_cmds=true
        default_desc=$(_get_cmd_description "$scripts_dir/${skill_name}.sh")
    fi

    # Collect flags
    local flags=()
    for script in "$scripts_dir"/_*.sh(N); do
        [[ -f "$script" && -x "$script" ]] || continue
        found_flags=true
        local basename=$(basename "$script" .sh)
        local flag_name="${basename#_}"
        local flag_desc=$(_get_cmd_description "$script")
        local flag_alias=$(_get_flag_alias "$script")

        local flag_display="--${flag_name}"
        [[ -n "$flag_alias" ]] && flag_display="$flag_alias, --${flag_name}"

        flags+=("${_GREEN}${flag_display}${_NC}: ${flag_desc:-(no description)}")
    done

    # Print commands
    if [[ "$found_cmds" == "true" ]]; then
        echo ""
        echo -e "${_BLUE}[Commands]${_NC}"
        for cmd in "${cmds[@]}"; do
            echo -e "$cmd"
        done
        if [[ -n "$default_desc" ]]; then
            echo -e "${_GREEN}(default)${_NC}: $default_desc"
        fi
    fi

    # Print flags
    if [[ "$found_flags" == "true" ]]; then
        echo ""
        echo -e "${_BLUE}[Flags]${_NC}"
        for flag in "${flags[@]}"; do
            echo -e "$flag"
        done
    fi

    if [[ "$found_cmds" == "false" && "$found_flags" == "false" ]]; then
        echo ""
        echo -e "${_DIM}(no commands or flags found)${_NC}"
    fi
}

# Main router function
skill_cmd() {
    local skill_dir="$SKILL_DIR"
    local skill_name=$(basename "$skill_dir")
    local scripts_dir="$skill_dir/scripts"
    local cmd="${1:-}"

    # Help flag: show auto-generated help
    if [[ "$cmd" == "-h" || "$cmd" == "--help" ]]; then
        _show_skill_help "$skill_dir" "$skill_name"
        return 0
    fi

    # Try <skill>-<cmd>.sh first (only if cmd doesn't start with -)
    if [[ -n "$cmd" && "${cmd[1,1]}" != "-" ]]; then
        local script="$scripts_dir/${skill_name}-${cmd}.sh"
        if [[ -x "$script" ]]; then
            shift
            exec "$script" "$@"
        fi
    fi

    # Fallback to <skill>.sh (default command) - handles flags too
    local default_script="$scripts_dir/${skill_name}.sh"
    if [[ -x "$default_script" ]]; then
        exec "$default_script" "$@"
    fi

    # No commands found
    if [[ -z "$cmd" ]]; then
        _show_skill_help "$skill_dir" "$skill_name"
        return 0
    fi

    # Unknown command (not a flag)
    if [[ "${cmd[1,1]}" != "-" ]]; then
        echo "Unknown command: $cmd" >&2
        if [[ "$skill_name" == "zenix" ]]; then
            echo "Run '$skill_name --help' for available commands." >&2
        else
            echo "Run 'zenix $skill_name --help' for available commands." >&2
        fi
        return 1
    fi

    # Flag but no default script
    echo "No default command to handle flags" >&2
    return 1
}
