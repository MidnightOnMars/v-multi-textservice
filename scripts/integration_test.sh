#!/usr/bin/env bash
# V-MULTI Phase B: Integration Test Script
# Runs as a tool node. CWD is the workspace directory.
#
# This script:
# 1. Checks port 9876 is available
# 2. Starts the FastAPI server in the background
# 3. Polls /health until the server is ready (30s timeout)
# 4. Runs API-level golden I/O tests via curl
# 5. Runs CLI client tests
# 6. Kills the server
# 7. Reports pass/fail
#
# Exit codes: 0 = all tests pass, 1 = one or more tests failed
#
# IMPORTANT: Uses bash trap to ensure server process is killed on any exit,
# including failures, signals, and unexpected errors.

set -uo pipefail
# Note: NOT using set -e because we need to continue after individual test failures

PORT=9876
SERVER_PID=""
PASS_COUNT=0
FAIL_COUNT=0
RESULTS=""

# --- Cleanup ---
cleanup() {
    if [ -n "${SERVER_PID}" ] && kill -0 "${SERVER_PID}" 2>/dev/null; then
        echo "Killing server (PID ${SERVER_PID})..."
        kill "${SERVER_PID}" 2>/dev/null
        wait "${SERVER_PID}" 2>/dev/null || true
    fi
}
trap cleanup EXIT

# --- Helpers ---
record_pass() {
    local test_id="$1"
    PASS_COUNT=$((PASS_COUNT + 1))
    RESULTS="${RESULTS}  PASS: ${test_id}\n"
    echo "  PASS: ${test_id}"
}

record_fail() {
    local test_id="$1"
    local reason="$2"
    FAIL_COUNT=$((FAIL_COUNT + 1))
    RESULTS="${RESULTS}  FAIL: ${test_id} -- ${reason}\n"
    echo "  FAIL: ${test_id} -- ${reason}"
}

# Compare JSON strings (normalized: compact, sorted keys)
json_equal() {
    local actual="$1"
    local expected="$2"
    # Use python for reliable JSON comparison (handles key ordering)
    server/.venv/bin/python3 -c "
import json, sys
try:
    a = json.loads(sys.argv[1])
    b = json.loads(sys.argv[2])
    sys.exit(0 if a == b else 1)
except Exception as e:
    print(f'JSON comparison error: {e}', file=sys.stderr)
    sys.exit(1)
" "$actual" "$expected"
}

echo "=== V-MULTI Phase B: Integration Test ==="
echo "Workspace: $(pwd)"

# --- Step 1: Check port availability ---
echo ""
echo "Step 1: Checking port ${PORT}..."
if command -v ss &>/dev/null; then
    if ss -tlnp 2>/dev/null | grep -q ":${PORT} "; then
        echo "ERROR: Port ${PORT} is already in use"
        exit 1
    fi
elif command -v lsof &>/dev/null; then
    if lsof -i ":${PORT}" &>/dev/null; then
        echo "ERROR: Port ${PORT} is already in use"
        exit 1
    fi
fi
echo "Port ${PORT} is available."

# --- Step 2: Start server ---
echo ""
echo "Step 2: Starting server..."
server/.venv/bin/uvicorn server.main:app \
    --host 127.0.0.1 \
    --port ${PORT} \
    --log-level warning \
    --no-access-log &
SERVER_PID=$!
echo "Server started (PID ${SERVER_PID})"

# --- Step 3: Wait for server ready ---
echo ""
echo "Step 3: Waiting for server to be ready..."
READY=false
for i in $(seq 1 30); do
    if curl -sf "http://127.0.0.1:${PORT}/health" >/dev/null 2>&1; then
        READY=true
        echo "Server ready after ${i}s"
        break
    fi
    sleep 1
done

if [ "${READY}" != "true" ]; then
    echo "ERROR: Server did not become ready within 30s"
    # Check if process is still alive
    if ! kill -0 "${SERVER_PID}" 2>/dev/null; then
        echo "Server process has exited. Checking for errors..."
    fi
    exit 1
fi

# --- Step 4: API golden I/O tests ---
echo ""
echo "Step 4: API golden I/O tests..."

BASE_URL="http://127.0.0.1:${PORT}"

# Test: health_check
RESPONSE=$(curl -sf "${BASE_URL}/health" 2>&1) || true
if json_equal "${RESPONSE}" '{"status":"ok"}'; then
    record_pass "health_check"
else
    record_fail "health_check" "Expected {\"status\":\"ok\"}, got: ${RESPONSE}"
fi

# Test: analyze_basic
RESPONSE=$(curl -sf -X POST "${BASE_URL}/analyze" \
    -H "Content-Type: application/json" \
    -d '{"text":"The quick brown fox. Jumped."}' 2>&1) || true
if json_equal "${RESPONSE}" '{"word_count":5,"char_count":28,"sentence_count":2}'; then
    record_pass "analyze_basic"
else
    record_fail "analyze_basic" "got: ${RESPONSE}"
fi

# Test: analyze_empty
RESPONSE=$(curl -sf -X POST "${BASE_URL}/analyze" \
    -H "Content-Type: application/json" \
    -d '{"text":""}' 2>&1) || true
if json_equal "${RESPONSE}" '{"word_count":0,"char_count":0,"sentence_count":0}'; then
    record_pass "analyze_empty"
else
    record_fail "analyze_empty" "got: ${RESPONSE}"
fi

# Test: analyze_punctuation
RESPONSE=$(curl -sf -X POST "${BASE_URL}/analyze" \
    -H "Content-Type: application/json" \
    -d '{"text":"Wait... really?"}' 2>&1) || true
if json_equal "${RESPONSE}" '{"word_count":2,"char_count":15,"sentence_count":4}'; then
    record_pass "analyze_punctuation"
else
    record_fail "analyze_punctuation" "got: ${RESPONSE}"
fi

# Test: analyze_whitespace_only
RESPONSE=$(curl -sf -X POST "${BASE_URL}/analyze" \
    -H "Content-Type: application/json" \
    -d '{"text":"   "}' 2>&1) || true
if json_equal "${RESPONSE}" '{"word_count":0,"char_count":3,"sentence_count":0}'; then
    record_pass "analyze_whitespace_only"
else
    record_fail "analyze_whitespace_only" "got: ${RESPONSE}"
fi

# Test: transform_reverse
RESPONSE=$(curl -sf -X POST "${BASE_URL}/transform" \
    -H "Content-Type: application/json" \
    -d '{"text":"hello world","operation":"reverse"}' 2>&1) || true
if json_equal "${RESPONSE}" '{"result":"dlrow olleh"}'; then
    record_pass "transform_reverse"
else
    record_fail "transform_reverse" "got: ${RESPONSE}"
fi

# Test: transform_uppercase
RESPONSE=$(curl -sf -X POST "${BASE_URL}/transform" \
    -H "Content-Type: application/json" \
    -d '{"text":"hello world","operation":"uppercase"}' 2>&1) || true
if json_equal "${RESPONSE}" '{"result":"HELLO WORLD"}'; then
    record_pass "transform_uppercase"
else
    record_fail "transform_uppercase" "got: ${RESPONSE}"
fi

# Test: transform_reverse_empty
RESPONSE=$(curl -sf -X POST "${BASE_URL}/transform" \
    -H "Content-Type: application/json" \
    -d '{"text":"","operation":"reverse"}' 2>&1) || true
if json_equal "${RESPONSE}" '{"result":""}'; then
    record_pass "transform_reverse_empty"
else
    record_fail "transform_reverse_empty" "got: ${RESPONSE}"
fi

# Test: transform_unsupported_operation (expects HTTP 400)
HTTP_CODE=$(curl -s -o /tmp/vmulti_response.json -w "%{http_code}" \
    -X POST "${BASE_URL}/transform" \
    -H "Content-Type: application/json" \
    -d '{"text":"hello","operation":"rot13"}' 2>&1) || true
RESPONSE=$(cat /tmp/vmulti_response.json 2>/dev/null || echo "")
if [ "${HTTP_CODE}" = "400" ] && json_equal "${RESPONSE}" '{"detail":"Unsupported operation: rot13. Supported: reverse, uppercase"}'; then
    record_pass "transform_unsupported_operation"
else
    record_fail "transform_unsupported_operation" "HTTP ${HTTP_CODE}, body: ${RESPONSE}"
fi

# Test: analyze_missing_text (expects HTTP 422)
HTTP_CODE=$(curl -s -o /tmp/vmulti_response.json -w "%{http_code}" \
    -X POST "${BASE_URL}/analyze" \
    -H "Content-Type: application/json" \
    -d '{}' 2>&1) || true
if [ "${HTTP_CODE}" = "422" ]; then
    record_pass "analyze_missing_text"
else
    record_fail "analyze_missing_text" "Expected HTTP 422, got ${HTTP_CODE}"
fi

# --- Step 5: CLI client tests ---
echo ""
echo "Step 5: CLI client tests..."
export TEXTSERVICE_URL="${BASE_URL}"

# Test: client_health
CLIENT_OUT=$(node client/src/index.js health 2>/dev/null) || true
CLIENT_EXIT=$?
if [ "${CLIENT_EXIT}" = "0" ] && json_equal "${CLIENT_OUT}" '{"status":"ok"}'; then
    record_pass "client_health"
else
    record_fail "client_health" "exit=${CLIENT_EXIT}, stdout: ${CLIENT_OUT}"
fi

# Test: client_analyze
CLIENT_OUT=$(node client/src/index.js analyze "The quick brown fox. Jumped." 2>/dev/null) || true
CLIENT_EXIT=$?
if [ "${CLIENT_EXIT}" = "0" ] && json_equal "${CLIENT_OUT}" '{"word_count":5,"char_count":28,"sentence_count":2}'; then
    record_pass "client_analyze"
else
    record_fail "client_analyze" "exit=${CLIENT_EXIT}, stdout: ${CLIENT_OUT}"
fi

# Test: client_transform_reverse
CLIENT_OUT=$(node client/src/index.js transform reverse "hello world" 2>/dev/null) || true
CLIENT_EXIT=$?
if [ "${CLIENT_EXIT}" = "0" ] && json_equal "${CLIENT_OUT}" '{"result":"dlrow olleh"}'; then
    record_pass "client_transform_reverse"
else
    record_fail "client_transform_reverse" "exit=${CLIENT_EXIT}, stdout: ${CLIENT_OUT}"
fi

# Test: client_transform_uppercase
CLIENT_OUT=$(node client/src/index.js transform uppercase "hello world" 2>/dev/null) || true
CLIENT_EXIT=$?
if [ "${CLIENT_EXIT}" = "0" ] && json_equal "${CLIENT_OUT}" '{"result":"HELLO WORLD"}'; then
    record_pass "client_transform_uppercase"
else
    record_fail "client_transform_uppercase" "exit=${CLIENT_EXIT}, stdout: ${CLIENT_OUT}"
fi

# --- Step 6: Report ---
echo ""
echo "=== Integration Test Results ==="
echo -e "${RESULTS}"
echo "Total: $((PASS_COUNT + FAIL_COUNT)) tests, ${PASS_COUNT} passed, ${FAIL_COUNT} failed"

if [ "${FAIL_COUNT}" -gt 0 ]; then
    echo ""
    echo "INTEGRATION TEST: FAIL"
    exit 1
else
    echo ""
    echo "INTEGRATION TEST: PASS"
    exit 0
fi
