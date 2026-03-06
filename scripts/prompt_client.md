# Task: Implement TextService CLI Client

You are implementing the client component of the TextService project.
Read the contract files carefully before writing any code.

## Contract

Read these files in the workspace:
- `contract/README.md` -- overview of all endpoints and expected behavior
- `contract/openapi.yaml` -- formal API specification
- `contract/golden-io.json` -- exact input/output pairs your implementation must match

## What to Create

### File: client/src/index.js

A Node.js CLI that calls the TextService API. Uses native fetch() (no npm dependencies).

Usage:
```
node client/src/index.js health
node client/src/index.js analyze "The quick brown fox. Jumped."
node client/src/index.js transform reverse "hello world"
node client/src/index.js transform uppercase "hello world"
```

Behavior:
1. Read server URL from TEXTSERVICE_URL env var (default: "http://localhost:9876")
2. Parse process.argv to determine subcommand:
   - argv[2] = subcommand: "health", "analyze", or "transform"
   - For "analyze": argv[3] = text
   - For "transform": argv[3] = operation, argv[4] = text
3. Call the appropriate endpoint using fetch()
4. Print the JSON response body to stdout (compact, using JSON.stringify with no indentation)
5. Exit with code 0 on success (HTTP 2xx)
6. Exit with code 1 on any error:
   - Network error (server not running)
   - HTTP error (4xx, 5xx)
   - Missing or invalid arguments

Error output goes to stderr. Only the JSON response goes to stdout.

If insufficient arguments are provided, print usage to stderr and exit 1:
```
Usage: node client/src/index.js <command> [args...]
Commands:
  health                          Check server health
  analyze <text>                  Analyze text statistics
  transform <operation> <text>    Transform text (reverse, uppercase)
```

### File: client/test/client.test.js

Jest tests with mocked global fetch. Use ES module syntax.

```javascript
import { jest } from '@jest/globals';
```

Mock fetch before importing the module under test. Test:
- health command produces correct output
- analyze command sends correct request body and prints response
- transform command sends correct request body and prints response
- Error handling: non-200 response causes exit code 1

For testability, structure index.js so the main logic can be imported and tested.
One approach: export a `main()` async function and call it at the bottom:
```javascript
export async function main(args) { ... }
// Only run if this is the entry point
if (process.argv[1] && import.meta.url.endsWith(process.argv[1].replace(/\\/g, '/'))) {
  main(process.argv.slice(2));
}
```

Or simpler: just test by spawning the process in tests using child_process.execFile.
The spawning approach is simpler and avoids mocking complexity. Use it.

## Dependencies

Runtime: none (native fetch only).
Dev: jest and @jest/globals (pre-installed in client/package.json).
Do NOT add any runtime dependencies.

## Rules

- Only create files in the client/ directory
- Do NOT modify anything in contract/ (read-only)
- Do NOT modify client/package.json (already configured)
- Do NOT add Co-Authored-By lines to any git commits
- Keep the implementation minimal and focused
- Use ES module syntax (import/export) since package.json has "type": "module"
