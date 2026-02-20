#!/bin/zsh
# Housekeeping script for zenix skill conventions
# Run: bash ~/.zenix/skills/system/zenix/scripts/housekeeping.sh

set -euo pipefail

SKILLS_DIR="$HOME/.zenix/skills"
AGENT_DIR="$SKILLS_DIR/system/agent"
ZENIX_DIR="$SKILLS_DIR/system/zenix"

echo "=== Zenix Housekeeping ==="
echo ""

# 1. Rename agent scripts to follow convention
echo "[1/5] Renaming agent scripts..."

cd "$AGENT_DIR/scripts"

# Rename existing scripts (skip if already renamed)
[[ -f "once.sh" ]] && mv once.sh agent-once.sh && echo "  once.sh → agent-once.sh"
[[ -f "list.sh" ]] && mv list.sh agent-skills.sh && echo "  list.sh → agent-skills.sh"

echo "  Done"

# 2. Update agent/run
echo ""
echo "[2/5] Updating agent/run..."

if [[ -f "$AGENT_DIR/run.new" ]]; then
    mv "$AGENT_DIR/run" "$AGENT_DIR/run.bak"
    mv "$AGENT_DIR/run.new" "$AGENT_DIR/run"
    echo "  run.new → run (backup: run.bak)"
fi

echo "  Done"

# 3. Make all scripts executable
echo ""
echo "[3/5] Setting executable permissions..."

chmod +x "$ZENIX_DIR/run"
chmod +x "$ZENIX_DIR/lib/skill-hooks.sh"
chmod +x "$AGENT_DIR/run"
find "$ZENIX_DIR/scripts" -name "*.sh" -exec chmod +x {} \;
find "$AGENT_DIR/scripts" -name "*.sh" -exec chmod +x {} \;

echo "  Done"

# 4. Verify zenix structure
echo ""
echo "[4/5] Verifying zenix structure..."

echo "  zenix/lib/:"
ls "$ZENIX_DIR/lib/"

echo ""
echo "  zenix/scripts/:"
ls "$ZENIX_DIR/scripts/"

# 5. Verify agent structure
echo ""
echo "[5/5] Verifying agent structure..."

echo "  agent/scripts/:"
ls "$AGENT_DIR/scripts/"

echo ""
echo "=== Done ==="
echo ""
echo "Test commands:"
echo "  zenix --help"
echo "  zenix list"
echo "  agent --help"
echo "  agent skills"
