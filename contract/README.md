# TextService Contract

This directory contains the immutable contract for the TextService project.
**Do not modify any file in this directory.**

## What This Contract Defines

### API (openapi.yaml)

The server exposes three endpoints on port 9876:

**GET /health**
- Returns: `{"status": "ok"}`
- No request body

**POST /analyze**
- Request: `{"text": "some string"}`
- Response: `{"word_count": N, "char_count": N, "sentence_count": N}`
- word_count = number of whitespace-separated tokens (Python `len(text.split())`)
- char_count = total characters including spaces (Python `len(text)`)
- sentence_count = count of `.` `!` `?` characters (Python `sum(1 for c in text if c in '.!?')`)
- 422 on missing/invalid text field

**POST /transform**
- Request: `{"text": "some string", "operation": "reverse"}`
- Response: `{"result": "transformed string"}`
- Operations: `reverse` (Python `text[::-1]`), `uppercase` (Python `text.upper()`)
- 400 on unsupported operation: `{"detail": "Unsupported operation: X. Supported: reverse, uppercase"}`
- 422 on missing fields
- **IMPORTANT:** The `operation` field must be typed as a plain `str` in the Pydantic model, NOT as `Literal["reverse", "uppercase"]` or an enum. The server must accept any string value and check it in application code. Using Pydantic enum/Literal validation would return 422 instead of the required 400 for unsupported operations.

### File Ownership (ownership.json)

- `server/main.py`, `server/test_main.py` -- server implementer creates these
- `client/src/index.js`, `client/test/client.test.js` -- client implementer creates these
- `contract/*` -- read only, do not modify
- `server/requirements.txt`, `client/package.json` -- read only, created by setup

### Golden I/O (golden-io.json)

Exact request/response pairs for every endpoint and every CLI command.
Integration tests assert exact matches against these examples.
Your implementation MUST produce exactly these outputs for exactly these inputs.

## For the Server Implementer

Create `server/main.py` with:
- A FastAPI app
- Pydantic models for request/response validation
- The three endpoints matching openapi.yaml exactly
- The unsupported operation error for /transform returning HTTP 400

Create `server/test_main.py` with:
- pytest tests using FastAPI TestClient
- At least one test per endpoint
- At least one error case test

Dependencies are pre-installed in `server/requirements.txt`. Do not add new dependencies.

## For the Client Implementer

Create `client/src/index.js` with:
- A CLI that reads process.argv for subcommand and arguments
- Uses native Node.js fetch() to call the server
- Reads server URL from TEXTSERVICE_URL env var (default: http://localhost:9876)
- Prints JSON response to stdout (compact, no pretty-printing)
- Exits 0 on success, 1 on any error

Create `client/test/client.test.js` with:
- Jest tests that mock global fetch
- At least one test per subcommand
- At least one error handling test

Usage:
```
node client/src/index.js health
node client/src/index.js analyze "text to analyze"
node client/src/index.js transform reverse "text to reverse"
node client/src/index.js transform uppercase "text to uppercase"
```

No runtime dependencies. Jest is the only dev dependency (pre-installed in package.json).
