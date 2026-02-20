#!/bin/zsh
# description: Restart the service daemon
set -euo pipefail

# SKILL_DIR from zenix dispatcher, fallback to SERVICE_DIR from shell env
: "${SKILL_DIR:=$SERVICE_DIR}"

"$SKILL_DIR/scripts/stop.sh"
sleep 1
"$SKILL_DIR/scripts/start.sh"
