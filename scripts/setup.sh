#!/usr/bin/env bash
# V-MULTI Phase B: Workspace Setup Script
# Runs as the setup tool node. CWD is the workspace directory.
# Creates directory structure, copies contract and scaffold files,
# installs Python and Node.js dependencies.

set -euo pipefail

PIPELINE_DIR="/mnt/main/Code/github/straylight-factory/pipelines/v-multi-b"

echo "=== V-MULTI Phase B Setup ==="
echo "Workspace: $(pwd)"
echo "Pipeline dir: ${PIPELINE_DIR}"

# 1. Create directory structure
echo "Creating directory structure..."
mkdir -p server client/src client/test contract

# 2. Copy contract bundle (read-only reference for agents)
echo "Copying contract bundle..."
cp "${PIPELINE_DIR}/contract/openapi.yaml" contract/
cp "${PIPELINE_DIR}/contract/ownership.json" contract/
cp "${PIPELINE_DIR}/contract/golden-io.json" contract/
cp "${PIPELINE_DIR}/contract/README.md" contract/

# 3. Copy scaffold files
echo "Copying scaffold files..."
cp "${PIPELINE_DIR}/scaffold/server/requirements.txt" server/
cp "${PIPELINE_DIR}/scaffold/client/package.json" client/

# 3a. Create Python package marker (needed for 'from server.main import app')
touch server/__init__.py

# 4. Copy integration test script
echo "Copying integration test script..."
cp "${PIPELINE_DIR}/scripts/integration_test.sh" .
chmod +x integration_test.sh

# 4a. Copy prompt files for agent reference
mkdir -p prompts
cp "${PIPELINE_DIR}/scripts/prompt_server.md" prompts/server.md
cp "${PIPELINE_DIR}/scripts/prompt_client.md" prompts/client.md

# 5. Set up Python virtual environment and install server dependencies
echo "Setting up Python environment..."
cd server
python3 -m venv .venv
.venv/bin/pip install --quiet --upgrade pip
.venv/bin/pip install --quiet -r requirements.txt
cd ..

# 6. Install Node.js client dependencies
echo "Installing Node.js dependencies..."
cd client
npm install --silent 2>&1
cd ..

# 7. Git add scaffold files (contract + dependencies)
echo "Committing scaffold..."
git add -A
git commit -m "setup: scaffold workspace with contract bundle and dependencies" --quiet

echo "=== Setup complete ==="
echo "Directory structure:"
find . -maxdepth 3 -not -path './.git/*' -not -path '*/node_modules/*' -not -path '*/.venv/*' -not -path '*/__pycache__/*' | head -30
