#!/bin/zsh
# bins.sh - Manage bin symlinks for skills
#
# All skills with executable run files get bin symlinks by default.
# Use `# @ignore` in first 3 lines to opt-out.
#
# Usage:
#   source bins.sh
#   sync_bins [--dry-run] [--verbose]

ZENIX_ROOT="${ZENIX_ROOT:-$HOME/.zenix}"
BIN_DIR="$ZENIX_ROOT/bin"

# Source output helpers if available
[[ -f "$ZENIX_ROOT/skills/system/zenix/lib/output-format.sh" ]] && source "$ZENIX_ROOT/skills/system/zenix/lib/output-format.sh"

# Fallback if output.sh not sourced
command -v ok &>/dev/null || ok() { echo "[ok] $*"; }
command -v warn &>/dev/null || warn() { echo "[warn] $*"; }
command -v err &>/dev/null || err() { echo "[err] $*" >&2; }

# ─────────────────────────────────────────────────────────────
# has_ignore_marker - check if run file has @ignore in first 3 lines
# ─────────────────────────────────────────────────────────────
has_ignore_marker() {
    local run_file="$1"
    [[ -f "$run_file" ]] && head -3 "$run_file" | grep -q '^# @ignore'
}

# ─────────────────────────────────────────────────────────────
# sync_bins - synchronize bin symlinks
#
# Creates symlinks for ALL skills with executable run files
# Skips skills with @ignore marker
# Removes stale symlinks
# ─────────────────────────────────────────────────────────────
sync_bins() {
    local dry_run=false
    local verbose=false

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --dry-run) dry_run=true; shift ;;
            --verbose|-v) verbose=true; shift ;;
            *) shift ;;
        esac
    done

    mkdir -p "$BIN_DIR"

    local created=0
    local removed=0
    local unchanged=0
    local skipped=0

    # Track which bins should exist (bash 3 compatible - use newline-separated string)
    local expected_bins=""

    # Scan for ALL run files, skip those with @ignore
    for run_file in "$ZENIX_ROOT"/skills/*/*/run; do
        [[ -f "$run_file" ]] || continue
        [[ -x "$run_file" ]] || continue

        local skill_dir=$(dirname "$run_file")
        local skill_name=$(basename "$skill_dir")

        # Skip if has @ignore marker
        if has_ignore_marker "$run_file"; then
            $verbose && echo "  [skip] $skill_name (@ignore)"
            ((skipped++))
            continue
        fi

        expected_bins="$expected_bins$skill_name"$'\n'
        local bin_link="$BIN_DIR/$skill_name"
        local rel_path="../skills/$(basename "$(dirname "$skill_dir")")/$skill_name/run"

        if [[ -L "$bin_link" ]]; then
            # Check if pointing to correct location
            local current_target=$(readlink "$bin_link")
            if [[ "$current_target" == "$rel_path" ]]; then
                $verbose && echo "  [unchanged] $skill_name"
                ((unchanged++))
            else
                $verbose && echo "  [update] $skill_name -> $rel_path"
                if ! $dry_run; then
                    ln -sf "$rel_path" "$bin_link"
                fi
                ((created++))
            fi
        else
            $verbose && echo "  [create] $skill_name -> $rel_path"
            if ! $dry_run; then
                ln -sf "$rel_path" "$bin_link"
            fi
            ((created++))
        fi
    done

    # Remove stale symlinks
    for bin_link in "$BIN_DIR"/*; do
        [[ -L "$bin_link" ]] || continue

        local bin_name=$(basename "$bin_link")

        # Skip if expected (bash 3 compatible check)
        if echo "$expected_bins" | grep -q "^${bin_name}$"; then
            continue
        fi

        # Check if it points to a skill run file (not some other bin)
        local target=$(readlink "$bin_link")
        if [[ "$target" == *"/skills/"*"/run" ]]; then
            $verbose && echo "  [remove] $bin_name (stale)"
            if ! $dry_run; then
                rm -f "$bin_link"
            fi
            ((removed++))
        fi
    done

    # Summary
    if $dry_run; then
        echo "Dry run: would create $created, remove $removed, unchanged $unchanged, skipped $skipped"
    else
        echo "Synced bins: created $created, removed $removed, unchanged $unchanged, skipped $skipped"
    fi

    return 0
}

# ─────────────────────────────────────────────────────────────
# check_bins - check for mismatches (for doctor)
# Returns 0 if all good, 1 if issues found
# ─────────────────────────────────────────────────────────────
check_bins() {
    local issues=0

    # Check for missing bins (skills without @ignore should have bins)
    for run_file in "$ZENIX_ROOT"/skills/*/*/run; do
        [[ -f "$run_file" ]] || continue
        [[ -x "$run_file" ]] || continue

        local skill_dir=$(dirname "$run_file")
        local skill_name=$(basename "$skill_dir")

        # Skip ignored skills
        has_ignore_marker "$run_file" && continue

        local bin_link="$BIN_DIR/$skill_name"
        if [[ ! -L "$bin_link" ]]; then
            warn "Missing bin: $skill_name"
            ((issues++))
        fi
    done

    # Check for stale bins
    for bin_link in "$BIN_DIR"/*; do
        [[ -L "$bin_link" ]] || continue

        local bin_name=$(basename "$bin_link")
        local target=$(readlink "$bin_link")

        # Only check skill bins
        [[ "$target" == *"/skills/"*"/run" ]] || continue

        # Resolve the full path
        local full_target="$BIN_DIR/$target"
        if [[ ! -f "$full_target" ]]; then
            warn "Broken bin: $bin_name -> $target"
            ((issues++))
            continue
        fi

        # Stale if skill now has @ignore
        if has_ignore_marker "$full_target"; then
            warn "Stale bin: $bin_name (has @ignore)"
            ((issues++))
        fi
    done

    return $issues
}

# Run sync_bins if script is executed directly
if [[ "$ZSH_EVAL_CONTEXT" == "toplevel" ]]; then
    sync_bins "$@"
fi
