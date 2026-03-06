#!/usr/bin/env bash
# V-MULTI Phase B: Pre-flight infrastructure checks
# Run on Prism (192.168.50.81) from the factory repo root.
# Usage: bash pipelines/v-multi-b/preflight.sh

set -uo pipefail

REPO_ROOT="/mnt/main/Code/github/straylight-factory"
cd "${REPO_ROOT}"

PASS=0
FAIL=0
WARN=0

check_pass() { echo "  PASS: $1"; PASS=$((PASS + 1)); }
check_fail() { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }
check_warn() { echo "  WARN: $1"; WARN=$((WARN + 1)); }

echo "=== V-MULTI Phase B Pre-Flight Checks ==="
echo ""

# --- 1. GITHUB_TOKEN in .env ---
echo "1. GitHub token for git_commit handler"
if [ -f .env ] && grep -q "GITHUB_TOKEN" .env; then
    check_pass ".env has GITHUB_TOKEN set"
else
    check_fail ".env missing or GITHUB_TOKEN not set"
    echo "         Fix: echo 'GITHUB_TOKEN=ghp_...' >> ${REPO_ROOT}/.env"
fi

# --- 2. Temporal server reachable ---
echo "2. Temporal server"
if curl -sf http://localhost:8233 >/dev/null 2>&1; then
    check_pass "Temporal Web UI reachable at :8233"
else
    check_fail "Temporal Web UI not reachable at :8233"
fi

# --- 3. Cline CLI installed ---
echo "3. Cline CLI (for ClineBackend)"
if command -v cline &>/dev/null; then
    CLINE_VER=$(cline --version 2>&1 || echo "unknown")
    check_pass "cline installed: ${CLINE_VER}"
else
    check_fail "cline not found on PATH"
    echo "         Fix: npm install -g cline"
fi

# --- 4. Claude Code CLI installed ---
echo "4. Claude Code CLI (for ClaudeCodeCliBackend)"
if command -v claude &>/dev/null; then
    CLAUDE_VER=$(claude --version 2>&1 | head -1 || echo "unknown")
    check_pass "claude installed: ${CLAUDE_VER}"
else
    check_fail "claude not found on PATH"
fi

# --- 5. GPT-OSS endpoint reachable (Aleph) ---
echo "5. GPT-OSS endpoint (Aleph 192.168.50.45:8627)"
if curl -sf http://192.168.50.45:8627/v1/models >/dev/null 2>&1; then
    check_pass "GPT-OSS endpoint reachable"
else
    check_fail "GPT-OSS endpoint NOT reachable"
    echo "         Is llama.cpp running on Aleph?"
fi

# --- 6. Pipeline files exist ---
echo "6. Pipeline files"
PIPELINE_DIR="${REPO_ROOT}/pipelines/v-multi-b"
EXPECTED_FILES=(
    pipeline.dot
    scripts/setup.sh
    scripts/integration_test.sh
    scripts/prompt_server.md
    scripts/prompt_client.md
    contract/openapi.yaml
    contract/golden-io.json
    contract/README.md
    contract/ownership.json
    scaffold/server/requirements.txt
    scaffold/client/package.json
)
ALL_PRESENT=true
for f in "${EXPECTED_FILES[@]}"; do
    if [ ! -f "${PIPELINE_DIR}/${f}" ]; then
        check_fail "Missing: pipelines/v-multi-b/${f}"
        ALL_PRESENT=false
    fi
done
if [ "${ALL_PRESENT}" = true ]; then
    check_pass "All 11 pipeline files present"
fi

# --- 7. Scripts executable ---
echo "7. Script permissions"
if [ -x "${PIPELINE_DIR}/scripts/setup.sh" ] && [ -x "${PIPELINE_DIR}/scripts/integration_test.sh" ]; then
    check_pass "setup.sh and integration_test.sh are executable"
else
    check_warn "Scripts not executable (will fix)"
    chmod +x "${PIPELINE_DIR}/scripts/setup.sh" "${PIPELINE_DIR}/scripts/integration_test.sh"
fi

# --- 8. Workspace root writable ---
echo "8. Workspace directory"
WORKSPACE_ROOT="/mnt/main/tmp/straylight-workspaces"
if [ -d "${WORKSPACE_ROOT}" ] && [ -w "${WORKSPACE_ROOT}" ]; then
    check_pass "Workspace root exists and is writable: ${WORKSPACE_ROOT}"
else
    check_warn "Workspace root missing or not writable; creating..."
    mkdir -p "${WORKSPACE_ROOT}"
fi

# --- 9. Worker status ---
echo "9. Worker process"
if pgrep -f "straylight.temporal.worker" >/dev/null 2>&1; then
    WORKER_PID=$(pgrep -f "straylight.temporal.worker" | head -1)
    check_warn "Worker running (PID ${WORKER_PID}) -- will need restart for latest code"
else
    check_pass "No worker running (clean start)"
fi

# --- Summary ---
echo ""
echo "=== Summary: ${PASS} passed, ${FAIL} failed, ${WARN} warnings ==="

if [ "${FAIL}" -gt 0 ]; then
    echo ""
    echo "Fix the FAIL items before launching. Then:"
    echo "  1. Kill any existing worker"
    echo "  2. ./run-worker.sh &"
    echo "  3. .venv/bin/python -m straylight.temporal.submit pipelines/v-multi-b/pipeline.dot --workflow-id v-multi-b-v1"
    exit 1
else
    echo ""
    echo "Ready to launch. Run:"
    echo "  1. Kill any existing worker: pkill -f 'straylight.temporal.worker' 2>/dev/null; sleep 2"
    echo "  2. Start worker: ./run-worker.sh &"
    echo "  3. Submit: .venv/bin/python -m straylight.temporal.submit pipelines/v-multi-b/pipeline.dot --workflow-id v-multi-b-v1"
    exit 0
fi
