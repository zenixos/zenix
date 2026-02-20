#!/usr/bin/env zsh
#
# framework.sh - Framework config lookups from provider.yaml
#
# Functions:
#   fw_config <fw> <key> [fallback]   Get a framework config value
#   fw_mode_flags <fw> <mode>         Get mode flag string
#   fw_default                        Get default framework name
#   fw_from_prefix <prefix>           Reverse-lookup: prefix → framework name
#

_FW_CONFIG_FILE="$AGENT_DIR/config/provider.yaml"

# Get a framework config value
# Usage: fw_config claude-code command → "claude"
fw_config() {
    local fw="$1" key="$2" fallback="${3:-}"
    local val
    val=$(sed -n "/^  ${fw}:/,/^  [a-z]/p" "$_FW_CONFIG_FILE" | \
        grep "^    ${key}:" | head -1 | sed "s/.*${key}:[[:space:]]*//" | sed 's/#.*//' | xargs)
    echo "${val:-$fallback}"
}

# Get mode flag string
# Usage: fw_mode_flags claude-code bypass → "--permission-mode bypassPermissions"
fw_mode_flags() {
    local fw="$1" mode="$2"
    sed -n "/^  ${fw}:/,/^  [a-z]/p" "$_FW_CONFIG_FILE" | \
        sed -n "/^    modes:/,/^    [a-z]/p" | \
        grep "^      ${mode}:" | head -1 | sed "s/.*${mode}:[[:space:]]*//" | sed 's/#.*//' | xargs
}

# Get default framework name
fw_default() {
    local val
    val=$(sed -n '/^  default:/p' "$_FW_CONFIG_FILE" | head -1 | sed 's/.*default:[[:space:]]*//' | xargs)
    echo "${val:-claude-code}"
}

# Reverse-lookup: prefix → framework name
# Usage: fw_from_prefix cc → "claude-code"
fw_from_prefix() {
    local prefix="$1"
    sed -n '/^  [a-z].*:/,/^  [a-z]/p' "$_FW_CONFIG_FILE" | \
        awk -v pfx="$prefix" '
            /^  [a-z].*:/ { fw=$1; gsub(/:/, "", fw) }
            /workspace_prefix:/ { gsub(/.*workspace_prefix:[[:space:]]*/, ""); gsub(/#.*/, ""); gsub(/[[:space:]]/, ""); if ($0 == pfx) print fw }
        ' | head -1
}
