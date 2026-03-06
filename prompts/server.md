# Task: Implement TextService Server

You are implementing the server component of the TextService project.
Read the contract files carefully before writing any code.

## Contract

Read these files in the workspace:
- `contract/README.md` -- overview of all endpoints and expected behavior
- `contract/openapi.yaml` -- formal API specification
- `contract/golden-io.json` -- exact input/output pairs your implementation must match

## What to Create

### File: server/main.py

A single-file FastAPI application with:

1. Pydantic models for request and response validation
2. GET /health endpoint returning {"status": "ok"}
3. POST /analyze endpoint:
   - Takes {"text": "..."} 
   - Returns {"word_count": N, "char_count": N, "sentence_count": N}
   - word_count = len(text.split())
   - char_count = len(text)
   - sentence_count = sum(1 for c in text if c in '.!?')
4. POST /transform endpoint:
   - Takes {"text": "...", "operation": "reverse|uppercase"}
   - reverse: text[::-1]
   - uppercase: text.upper()
   - Unsupported operation returns HTTP 400 with {"detail": "Unsupported operation: X. Supported: reverse, uppercase"}

Use `from fastapi import FastAPI, HTTPException` and `from pydantic import BaseModel`.

### File: server/test_main.py

Pytest tests using FastAPI TestClient:

```python
from fastapi.testclient import TestClient
from server.main import app

client = TestClient(app)
```

Tests must cover:
- Health check returns 200 with {"status": "ok"}
- Analyze basic text: "The quick brown fox. Jumped." returns word_count=5, char_count=28, sentence_count=2
- Analyze empty string returns all zeros
- Analyze punctuation: "Wait... really?" returns word_count=2, char_count=15, sentence_count=4
- Transform reverse: "hello world" returns "dlrow olleh"
- Transform uppercase: "hello world" returns "HELLO WORLD"
- Transform unsupported operation returns HTTP 400

## Dependencies

Already installed in server/.venv. Do not install additional packages.
Requirements: fastapi, uvicorn, pytest, httpx

## Rules

- Create files using write_to_file, not replace_in_file (these are new files)
- Only create files in the server/ directory
- Do NOT modify anything in contract/ (read-only)
- Do NOT create any files outside server/
- Keep the implementation minimal -- no logging, no middleware, no extra features
- The server must be runnable with: server/.venv/bin/uvicorn server.main:app --port 9876
