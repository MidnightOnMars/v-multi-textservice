# V-MULTI Phase B: Project Specification

**Date:** 2026-03-05
**Phase:** B (Sequential Baseline with Contract Tests)
**References:** D066 (architecture), D067 (Phase A validation), V-MULTI-SYNTHESIS.md

---

## Purpose

This project exists solely to validate multi-agent coordination primitives. It is
deliberately minimal. The goal is proving that two different agent backends (ClineBackend
with GPT-OSS, ClaudeCodeCliBackend with Claude Code) can independently build components
to a shared contract, and that integration tests objectively verify the assembled result.

Phase B runs this project sequentially (no fork/join) to establish a quality baseline.
Phase C runs the same project in parallel and compares.

---

## Project: TextService

A text analysis microservice with a Python API server and a Node.js CLI client.

### Server Component (Python / FastAPI)

**Built by:** ClineBackend / GPT-OSS on Aleph
**Location:** `server/` directory in workspace

The server exposes three endpoints on port 9876:

1. **GET /health** -- readiness check
2. **POST /analyze** -- word/character/sentence counting
3. **POST /transform** -- text transformations (reverse, uppercase)

The server is a single-file FastAPI application (`server/main.py`) with Pydantic
request/response models. No database, no auth, no middleware beyond what FastAPI
provides by default. Dependencies: fastapi, uvicorn (pinned in requirements.txt).

Tests use FastAPI's TestClient (in-process, no server startup required).

### Client Component (Node.js CLI)

**Built by:** ClaudeCodeCliBackend / Claude Code
**Location:** `client/` directory in workspace

The client is a CLI tool (`client/src/index.js`) that:

- Accepts a subcommand: `health`, `analyze`, or `transform`
- Calls the corresponding server endpoint using Node.js native `fetch()`
- Prints the JSON response to stdout
- Exits with code 0 on success, 1 on any error (network, HTTP 4xx/5xx, parse failure)
- Reads the server URL from the `TEXTSERVICE_URL` environment variable (default: `http://localhost:9876`)

Usage:
```
node client/src/index.js health
node client/src/index.js analyze "The quick brown fox. Jumped."
node client/src/index.js transform reverse "hello world"
node client/src/index.js transform uppercase "hello world"
```

No external dependencies. Uses only Node.js built-ins (native fetch, process.argv, etc.).
Tests use Jest with mocked global `fetch`.

### Why This Project

The project satisfies V-MULTI requirements:

- **Two backends, two languages.** Python server (GPT-OSS/Cline), JS client (Claude Code).
- **Contract-coupled.** The client depends on the server's API contract, not its internals.
- **Deterministic.** All operations are pure functions of their inputs. No randomness, no
  time-dependency, no external state. Golden I/O examples are exact assertions.
- **One-shottable.** Each component is under 100 lines. Server: ~60 lines. Client: ~50 lines.
  Tests: ~40 lines each. Well within both models' one-shot capability.
- **Integration-testable.** Start server, run client, compare output to golden I/O. Binary pass/fail.

---

## API Design

### Endpoint 1: GET /health

**Purpose:** Server readiness check. Used by integration test to confirm server is accepting requests.

**Request:** No body.

**Response (200):**
```json
{"status": "ok"}
```

No error cases. If the server is running, this returns 200.

### Endpoint 2: POST /analyze

**Purpose:** Count words, characters, and sentences in a text string.

**Request body:**
```json
{"text": "The quick brown fox. Jumped."}
```

**Response (200):**
```json
{
  "word_count": 5,
  "char_count": 28,
  "sentence_count": 2
}
```

**Counting rules (explicit, no ambiguity):**

- **word_count:** Number of whitespace-separated tokens. `"hello world"` = 2. `""` = 0. `"  "` = 0.
  Multiple consecutive spaces count as one separator. Leading/trailing whitespace is ignored.
  Implementation: `len(text.split())` in Python.
- **char_count:** Total characters including spaces and punctuation. `"hi"` = 2. `""` = 0.
  Implementation: `len(text)` in Python.
- **sentence_count:** Number of sentence-ending punctuation marks (`.`, `!`, `?`).
  `"Hello. World!"` = 2. `"No punctuation"` = 0. `"Wait... really?"` = 4 (three dots + question mark).
  Implementation: `sum(1 for c in text if c in '.!?')` in Python.

**Error cases:**

- Missing or non-string `text` field: HTTP 422 (FastAPI/Pydantic automatic validation)
- Non-JSON body: HTTP 422

### Endpoint 3: POST /transform

**Purpose:** Apply a named transformation to a text string.

**Request body:**
```json
{"text": "hello world", "operation": "reverse"}
```

**Response (200):**
```json
{"result": "dlrow olleh"}
```

**Supported operations:**

- `reverse`: Reverse the entire string character by character. `"abc"` -> `"cba"`.
  Implementation: `text[::-1]` in Python.
- `uppercase`: Convert to uppercase. `"hello"` -> `"HELLO"`.
  Implementation: `text.upper()` in Python.

**Error cases:**

- Unsupported operation: HTTP 400 with body:
  ```json
  {"detail": "Unsupported operation: xyz. Supported: reverse, uppercase"}
  ```
- Missing `text` or `operation` field: HTTP 422
- Non-JSON body: HTTP 422

---

## Dependency Specifications

### Server (server/requirements.txt)
```
fastapi==0.115.0
uvicorn==0.30.0
pytest==8.3.0
httpx==0.27.0
```

`httpx` is required by FastAPI's TestClient.

### Client (client/package.json)
```json
{
  "name": "textservice-client",
  "version": "1.0.0",
  "type": "module",
  "scripts": {
    "test": "node --experimental-vm-modules node_modules/.bin/jest"
  },
  "devDependencies": {
    "jest": "^29.7.0",
    "@jest/globals": "^29.7.0"
  }
}
```

No runtime dependencies. `type: "module"` enables ES module syntax. Jest requires
`--experimental-vm-modules` for ESM support.

---

## Risk Assessment

### Integration Boundaries (where Phase A bugs came from)

1. **Server startup timing.** The integration test must wait for uvicorn to be ready
   before running the client. A health-check polling loop with timeout handles this.

2. **Port conflicts.** Using port 9876 (non-standard, unlikely to conflict). The
   integration test script checks if the port is already in use before starting.

3. **Process cleanup.** If the integration test fails mid-run, the server process
   must still be killed. A bash `trap` ensures cleanup on any exit path.

4. **Python venv activation.** The server runs inside the workspace's Python
   environment. The setup script must create the venv and install dependencies.

5. **Node.js ESM + Jest compatibility.** Jest ESM support requires `--experimental-vm-modules`.
   The package.json test script includes this flag.

6. **GPT-OSS rewrite behavior (D057).** GPT-OSS may rewrite entire files instead of
   making targeted edits. For a one-shot implementation of a small file, this is
   acceptable -- the risk is only relevant on retry. The prompt will explicitly
   instruct the model to use write_to_file for initial creation.

7. **Claude Code Co-Authored-By (known issue).** Claude Code adds Co-Authored-By lines
   to commits. The git_commit node prompt must suppress this, and the integration test
   does not depend on git state.

### What Could Go Wrong at Each Stage

| Stage | Risk | Mitigation |
|-------|------|------------|
| setup | pip install fails (network) | Requirements pre-validated; use --no-deps if needed |
| implement_server | GPT-OSS hallucinates extra endpoints | Contract in prompt is explicit; test_server catches |
| test_server | FastAPI TestClient import issues | httpx pinned in requirements |
| implement_client | Claude Code adds extra dependencies | package.json has no runtime deps; test catches |
| test_client | Jest ESM configuration | Explicit --experimental-vm-modules flag |
| integration_test | Server won't start | Health check timeout (30s) catches; exit with FAIL |
| integration_test | Port already in use | Pre-check in script |
| integration_test | Server process orphaned | bash trap on EXIT signal |
| review | MiniMax stochastic verdicts (L4 pattern) | Review is advisory, not blocking |
