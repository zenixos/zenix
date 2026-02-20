#!/usr/bin/env zsh
# description: Install dependencies and configure environment
# setup - Install zenix dependencies and configuration
#
# Usage:
#   zenix setup           Install everything (default)
#   zenix setup --deps    Install only brew dependencies
#   zenix setup --env     Configure only shell environment
#   zenix setup --bins    Sync only bin symlinks

set -euo pipefail

# SKILL_DIR from zenix dispatcher, fallback to ZENIX_DIR from shell env
: "${SKILL_DIR:=$ZENIX_DIR}"
PROJECT_DIR="$ZENIX_ROOT"

source "$SKILL_DIR/lib/output-format.sh"
source "$SKILL_DIR/lib/bins.sh"

show_help() {
    cat <<'HELP'
setup - Install zenix dependencies and configuration

USAGE:
    zenix setup           Install everything (default)
    zenix setup --deps    Install only brew dependencies (fswatch, yq)
    zenix setup --env     Configure only shell environment
    zenix setup --bins    Sync only bin symlinks
    zenix setup --status  Show installation status

COMPONENTS:
    deps    fswatch, yq (via Homebrew)
    env     source env in ~/.zshrc
    bins    bin/ symlinks for skills
HELP
}

# ============================================================
# Status checks
# ============================================================
check_deps() {
    local missing=0
    command -v fswatch >/dev/null 2>&1 || { missing=1; }
    command -v yq >/dev/null 2>&1 || { missing=$((missing + 1)); }
    [ $missing -eq 0 ]
}

check_env() {
    grep -q 'source.*\.zenix/env' ~/.zshrc 2>/dev/null
}

is_bins_synced() {
    # Check if any skill is missing a bin symlink
    for run_file in "$ZENIX_ROOT"/skills/*/*/run; do
        [[ -f "$run_file" && -x "$run_file" ]] || continue
        head -3 "$run_file" | grep -q '^# @ignore' && continue
        local skill_name=$(basename "$(dirname "$run_file")")
        [[ -L "$ZENIX_ROOT/bin/$skill_name" ]] || return 1
    done
    return 0
}

show_status() {
    echo "=== zenix Setup Status ==="
    echo ""

    if check_deps; then
        ok "deps: fswatch, yq installed"
    else
        warn "deps: missing (run: setup --deps)"
    fi

    if check_env; then
        ok "env: sourced in ~/.zshrc"
    else
        warn "env: not configured (run: setup --env)"
    fi

    if is_bins_synced; then
        ok "bins: symlinks in sync"
    else
        warn "bins: out of sync (run: setup --bins)"
    fi

    echo ""
}

# ============================================================
# Installation commands
# ============================================================
install_deps() {
    echo "Installing dependencies..."

    if ! command -v brew >/dev/null 2>&1; then
        err "Homebrew not installed. Install from https://brew.sh"
        exit 1
    fi

    if ! command -v fswatch >/dev/null 2>&1; then
        echo "  Installing fswatch..."
        brew install fswatch
    else
        ok "fswatch already installed"
    fi

    if ! command -v yq >/dev/null 2>&1; then
        echo "  Installing yq..."
        brew install yq
    else
        ok "yq already installed"
    fi

    ok "Dependencies installed"
}

install_env() {
    echo "Configuring shell..."

    local source_line="source \"$PROJECT_DIR/env\""

    if grep -q 'source.*\.zenix/env' ~/.zshrc 2>/dev/null; then
        ok "env already in ~/.zshrc"
    else
        echo "" >> ~/.zshrc
        echo "# zenix" >> ~/.zshrc
        echo "$source_line" >> ~/.zshrc
        ok "Added env to ~/.zshrc"
        warn "Run 'source ~/.zshrc' or restart terminal"
    fi
}

install_bins() {
    echo "Syncing bin symlinks..."
    sync_bins --verbose
}

install_all() {
    echo "=== Installing zenix ==="
    echo ""
    install_deps
    echo ""
    install_env
    echo ""
    install_bins
    echo ""
    ok "Installation complete"
}

# ============================================================
# Main
# ============================================================
case "${1:-}" in
    --status)
        show_status
        ;;
    --deps)
        install_deps
        ;;
    --env)
        install_env
        ;;
    --bins)
        install_bins
        ;;
    -h|--help|help)
        show_help
        ;;
    ""|all)
        install_all
        ;;
    *)
        echo "Unknown option: $1" >&2
        show_help
        exit 1
        ;;
esac
