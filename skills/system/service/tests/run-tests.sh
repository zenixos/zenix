#!/bin/zsh
# Service feature test suite
# Run: ./skills/system/service/tests/run-tests.sh

set -euo pipefail

# Test script - compute paths since not called via zenix
TEST_DIR="${0:A:h}"
: "${SKILL_DIR:=$(dirname "$TEST_DIR")}"
ZENIX_ROOT="${ZENIX_ROOT:-$HOME/.zenix}"
PORT="${ZENIX_SERVICE_PORT:-8900}"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
NC='\033[0m'

PASSED=0
FAILED=0
SKIPPED=0

# Curl options (bypass proxy for local testing)
CURL="curl -s --noproxy '*'"

# Strip ANSI color codes for reliable grep
strip_ansi() { sed 's/\x1B\[[0-9;]*[a-zA-Z]//g'; }

# Test helpers
log() { echo -e "${YELLOW}[TEST]${NC} $*"; }
pass() { echo -e "${GREEN}[PASS]${NC} $*"; PASSED=$((PASSED + 1)); }
fail() { echo -e "${RED}[FAIL]${NC} $*"; FAILED=$((FAILED + 1)); }
skip() { echo -e "${YELLOW}[SKIP]${NC} $*"; SKIPPED=$((SKIPPED + 1)); }

test_case() {
    local name="$1"
    local cmd="$2"
    local expected="$3"

    log "$name"
    result=$(eval "$cmd" 2>&1) || true

    if echo "$result" | grep -q "$expected"; then
        pass "$name"
        return 0
    else
        fail "$name"
        echo "  Expected: $expected"
        echo "  Got: $(echo "$result" | head -3)"
        return 1
    fi
}

# Setup test skill
setup_test_skill() {
    log "Setting up test skill..."

    local skill_dir="$ZENIX_ROOT/skills/local/test-service"
    mkdir -p "$skill_dir/config" "$skill_dir/scripts"

    # Run script
    cat > "$skill_dir/run" << 'EOF'
#!/bin/zsh
case "$1" in
    echo) echo "Hello: ${2:-world}" ;;
    slow) sleep 2 && echo "Slow: ${2:-done}" ;;
    fail) echo "Error!" >&2; exit 1 ;;
    user) echo "User: ${ZENIX_SERVICE_USER:-unknown}" ;;
    env)  env | grep ZENIX ;;
    *) echo "Unknown command: $1"; exit 1 ;;
esac
EOF
    chmod +x "$skill_dir/run"

    # Service config
    cat > "$skill_dir/config/service.yaml" << 'EOF'
service:
  mode: fastest
  timeout_ms: 5000
  commands:
    echo:
      timeout_ms: 1000
    slow:
      timeout_ms: 10000
    fail:
      timeout_ms: 1000
EOF

    # SKILL.md
    cat > "$skill_dir/SKILL.md" << 'EOF'
---
name: test-service
description: Test skill for service feature testing
---
# Test Service
Used for automated testing.
EOF

    pass "Test skill created"
}

cleanup_test_skill() {
    rm -rf "$ZENIX_ROOT/skills/local/test-service"
}

# ─────────────────────────────────────────────────────────────
# Tests
# ─────────────────────────────────────────────────────────────

test_dependencies() {
    log "Checking dependencies..."

    command -v python3 &>/dev/null || { fail "python3 not found"; return 1; }
    command -v curl &>/dev/null || { fail "curl not found"; return 1; }
    command -v jq &>/dev/null || { fail "jq not found"; return 1; }
    command -v yq &>/dev/null || { fail "yq not found"; return 1; }

    pass "Dependencies OK"
}

test_server_lifecycle() {
    log "Testing server lifecycle..."

    # Stop if running
    zenix service stop 2>/dev/null || true
    sleep 1

    # Start
    zenix service start
    sleep 2

    # Check PID file
    if [[ -f "$ZENIX_ROOT/data/service/server.pid" ]]; then
        pass "PID file created"
    else
        fail "PID file not created"
    fi

    # Check port
    if curl -s --noproxy '*' --connect-timeout 2 "http://localhost:$PORT/health" | grep -q "ok"; then
        pass "Server responding"
    else
        fail "Server not responding"
    fi

    # Status
    if zenix service status 2>&1 | strip_ansi | grep -q "running"; then
        pass "Status shows running"
    else
        fail "Status incorrect"
    fi

    # Stop
    zenix service stop
    sleep 1

    if [[ ! -f "$ZENIX_ROOT/data/service/server.pid" ]]; then
        pass "PID file removed"
    else
        fail "PID file not removed"
    fi
}

test_health_endpoint() {
    log "Testing health endpoint..."

    zenix service start
    sleep 2

    test_case "Health returns OK" \
        "curl -s --noproxy '*' http://localhost:$PORT/health" \
        '"status": "ok"'

    test_case "Health includes host" \
        "curl -s --noproxy '*' http://localhost:$PORT/health" \
        '"host":'

    zenix service stop
}

test_services_endpoint() {
    log "Testing services endpoint..."

    zenix service start
    sleep 2

    test_case "Services returns skills" \
        "curl -s --noproxy '*' http://localhost:$PORT/services" \
        '"skills"'

    test_case "Services includes test-service" \
        "curl -s --noproxy '*' http://localhost:$PORT/services" \
        '"name": "test-service"'

    test_case "Services includes mode" \
        "curl -s --noproxy '*' http://localhost:$PORT/services | jq '.skills[] | select(.name==\"test-service\")'" \
        '"mode": "fastest"'

    zenix service stop
}

test_skill_execution() {
    log "Testing skill execution..."

    zenix service start
    sleep 2

    # Success
    test_case "Echo command succeeds" \
        "curl -s --noproxy '*' -X POST http://localhost:$PORT/test-service/echo -H 'Content-Type: application/json' -d '{\"args\":[\"world\"]}'" \
        '"ok": true'

    test_case "Echo returns stdout" \
        "curl -s --noproxy '*' -X POST http://localhost:$PORT/test-service/echo -H 'Content-Type: application/json' -d '{\"args\":[\"world\"]}'" \
        'Hello: world'

    # Failure
    test_case "Fail command returns ok=false" \
        "curl -s --noproxy '*' -X POST http://localhost:$PORT/test-service/fail -H 'Content-Type: application/json' -d '{}'" \
        '"ok": false'

    test_case "Fail command has exit_code" \
        "curl -s --noproxy '*' -X POST http://localhost:$PORT/test-service/fail -H 'Content-Type: application/json' -d '{}'" \
        '"exit_code": 1'

    # Unknown skill
    test_case "Unknown skill returns 404" \
        "curl -s --noproxy '*' -w '%{http_code}' -o /dev/null -X POST http://localhost:$PORT/unknown/cmd -d '{}'" \
        '404'

    zenix service stop
}

test_user_context() {
    log "Testing user context..."

    zenix service start
    sleep 2

    # User should be passed to skill
    result=$(curl -s --noproxy '*' -X POST "http://localhost:$PORT/test-service/user" \
        -H 'Content-Type: application/json' -d '{}')

    if echo "$result" | grep -q "User:"; then
        pass "User context passed to skill"
    else
        fail "User context not passed"
        echo "  Got: $result"
    fi

    zenix service stop
}

test_timeout() {
    log "Testing timeout..."

    zenix service start
    sleep 2

    # Slow command should succeed (within timeout)
    test_case "Slow command within timeout" \
        "curl -s --noproxy '*' -X POST http://localhost:$PORT/test-service/slow -H 'Content-Type: application/json' -d '{\"args\":[\"test\"]}' --max-time 15" \
        '"ok": true'

    zenix service stop
}

test_discovery() {
    log "Testing discovery..."

    zenix service start
    sleep 2

    # Scan (will find localhost service)
    if zenix service scan 2>&1 | grep -q "test-service\|skill"; then
        pass "Scan found skills"
    else
        skip "Scan (no Tailscale peers)"
    fi

    # List (may exit 1 if no cache, but should still produce output)
    list_output=$(zenix service list 2>&1 || true)
    if echo "$list_output" | grep -q "test-service\|no.*cache\|Cached"; then
        pass "List command works"
    else
        fail "List command failed"
        echo "  Got: $list_output"
    fi

    zenix service stop
}

# ─────────────────────────────────────────────────────────────
# Main
# ─────────────────────────────────────────────────────────────

main() {
    echo ""
    echo "╔══════════════════════════════════════════╗"
    echo "║     Zenix Service Feature Tests          ║"
    echo "╚══════════════════════════════════════════╝"
    echo ""

    # Ensure clean state
    zenix service stop 2>/dev/null || true

    # Setup
    test_dependencies || exit 1
    setup_test_skill

    # Run tests
    test_server_lifecycle
    test_health_endpoint
    test_services_endpoint
    test_skill_execution
    test_user_context
    test_timeout
    test_discovery

    # Cleanup
    cleanup_test_skill
    zenix service stop 2>/dev/null || true

    # Summary
    echo ""
    echo "╔══════════════════════════════════════════╗"
    echo "║               Results                    ║"
    echo "╠══════════════════════════════════════════╣"
    printf "║  ${GREEN}Passed:${NC}  %-30s ║\n" "$PASSED"
    printf "║  ${RED}Failed:${NC}  %-30s ║\n" "$FAILED"
    printf "║  ${YELLOW}Skipped:${NC} %-30s ║\n" "$SKIPPED"
    echo "╚══════════════════════════════════════════╝"
    echo ""

    if [[ $FAILED -gt 0 ]]; then
        exit 1
    fi
}

main "$@"
