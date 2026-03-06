# V-MULTI Phase B: Design Summary

**Date:** 2026-03-05
**Status:** Design complete, ready for implementation review
**Next step:** Human review of this design, then implementation session

---

## Artifacts Produced

| File | Purpose |
|------|---------|
| `project-spec.md` | Complete project specification with API design, risk assessment |
| `contract/openapi.yaml` | OpenAPI 3.1 spec for TextService API (3 endpoints) |
| `contract/ownership.json` | File ownership map per component |
| `contract/golden-io.json` | 14 golden I/O test cases (10 API, 4 CLI) -- all verified |
| `contract/README.md` | Human/agent-readable contract summary |
| `scaffold/server/requirements.txt` | Python dependencies (fastapi, uvicorn, pytest, httpx) |
| `scaffold/client/package.json` | Node.js project config (jest for testing, ESM mode) |
| `scripts/setup.sh` | Workspace setup: dirs, contract, venv, npm install |
| `scripts/integration_test.sh` | Start server, validate golden I/O, run CLI, kill server |
| `scripts/prompt_server.md` | GPT-OSS implementation prompt (ClineBackend) |
| `scripts/prompt_client.md` | Claude Code implementation prompt (ClaudeCodeCliBackend) |
| `pipeline.dot` | Phase B sequential DOT pipeline |

---

## Design Decisions Made

### D068-candidate: V-MULTI Phase B Project and Contract Design

1. **Project: TextService.** Deliberately minimal: 3 endpoints (health, analyze, transform),
   pure functions, deterministic assertions. ~60 lines server, ~50 lines client. Well within
   both models' one-shot capability (V-CC-JS was 52s for a comparable scope).

2. **Contract is the coordination mechanism (D066-2).** The contract bundle contains four
   artifacts: OpenAPI spec (formal), ownership map (boundaries), golden I/O (assertions),
   README (agent-readable summary). Both agents receive the contract as read-only workspace
   files. Neither agent receives the other agent's output.

3. **Counting rules are implementation-specified.** The analyze endpoint's counting logic is
   defined as Python expressions (`len(text.split())`, `sum(1 for c in text if c in '.!?')`)
   to eliminate ambiguity. The Node.js client doesn't reimplement counting -- it just displays
   whatever the server returns.

4. **Integration test is a shell script, not a tool node inline command.** The integration
   test is complex (background server, health polling, 14 assertions, process cleanup).
   Putting this in a tool_command attribute would be unreadable. Instead, the setup script
   copies integration_test.sh into the workspace, and the tool node runs `bash integration_test.sh`.

5. **Node.js native fetch, no dependencies.** The client uses Node.js built-in fetch() (stable
   since v21). Zero runtime dependencies. This avoids npm version issues and keeps the
   client component minimal.

6. **Jest with ESM via --experimental-vm-modules.** The client uses ES module syntax
   (`type: "module"` in package.json). Jest requires `--experimental-vm-modules` for ESM
   support. This flag is pre-configured in the package.json test script.

7. **Server venv inside server/ directory.** The Python virtual environment lives at
   `server/.venv/`. This keeps the venv co-located with server code. The engine's
   .gitignore (from D067) excludes `.venv` patterns. uvicorn runs from the workspace root
   as `server/.venv/bin/uvicorn server.main:app`.

8. **Advisory review, not blocking.** Per D066-4 and D059, the review node is advisory.
   The integration test is the hard gate (goal_gate=true). LLM review discovers risk
   but does not block the pipeline.

9. **Integration test failure routes to implement_server.** When the integration test fails,
   it's ambiguous whether the server or client is at fault. Routing to implement_server
   (the earlier component) is conservative -- if the server is correct, the server tests
   will pass quickly and the pipeline proceeds to re-examine the client.

---

## Verification Items for Implementation Session

These items need validation before or during the first pipeline run:

### Engine/Handler Verification

1. **Tool handler context output key.** The implement prompts reference
   `$context.test_server.notes` for retry context. Verify what key the tool handler
   actually stores stdout under. Check `tool.py` handler's `context_updates` return.
   If the key is different (e.g., `$context.test_server.output`), update the DOT prompts.

2. **Prompt file reference syntax.** The implement node prompts reference
   `prompts/server.md` in prose (telling the agent to read it). Verify the agentic handler
   passes the workspace path to the CLI so the agent can find these files. Both Cline and
   Claude Code should see the full workspace.

3. **$workspace expansion in tool_command.** The test_server node uses
   `cd $workspace && server/.venv/bin/python...`. Verify that `$workspace` is expanded
   by the tool handler. If not, the CWD may already be the workspace (check tool handler
   implementation).

4. **Multiple unconditional edges from implement nodes.** The edges
   `implement_server -> test_server` and `implement_client -> test_client` are unconditional.
   Verify the engine correctly follows these (step 4/5 in edge selection: weight then lexical).

### Infrastructure Verification

5. **Node.js version on Prism.** Native fetch requires Node.js >= 18 (stable in 21+).
   Check `node --version` on Prism. If < 18, the client implementation needs node-fetch
   as a dependency instead.

6. **Port 9876 availability on Prism.** The integration test uses port 9876. Verify
   nothing else uses this port on Prism. The script checks at runtime but a persistent
   conflict would need a port change.

7. **curl availability in tool nodes.** The integration test uses curl for API assertions.
   Verify curl is available in the Temporal activity environment.

8. **Python 3.x on Prism.** The setup script uses `python3 -m venv`. Verify python3 is
   available and is >= 3.10 (FastAPI 0.115.0 requirement).

### Model-Specific Verification

9. **GPT-OSS CWD handling.** ClineBackend sets `--cwd workspace`. Verify that GPT-OSS
   can read contract/ files from the workspace root. The prompt instructs it to read
   contract/README.md -- if the CWD is wrong, this fails silently and the model hallucinates
   the contract.

10. **Claude Code --cwd and workspace.** ClaudeCodeCliBackend passes `--cwd` to the claude
    CLI. Verify the workspace path is correct and Claude Code can see client/ and contract/.

11. **Claude Code Co-Authored-By suppression.** The prompt tells Claude Code not to add
    Co-Authored-By lines. This is a known issue. Verify the git_commit handler doesn't
    propagate these if they're in the workspace's git config.

---

## Risk Assessment Summary

| Risk | Severity | Likelihood | Mitigation |
|------|----------|------------|------------|
| Golden I/O math error | High | Low | All 14 test cases verified programmatically |
| Server startup timing | Medium | Medium | 30s health-check polling loop in integration_test.sh |
| Port conflict | Medium | Low | Runtime check in integration_test.sh; fallback: change to 19876 |
| Server process orphaned | High | Medium | bash trap on EXIT signal; verified pattern |
| GPT-OSS rewrites instead of patches | Low | High (D057) | Acceptable for one-shot; prompt says write_to_file for new files |
| Jest ESM compatibility | Medium | Medium | Pre-configured in package.json; --experimental-vm-modules flag |
| Tool handler context key mismatch | Medium | Medium | Verify before first run; update DOT prompts if needed |
| MiniMax stochastic review verdicts | Low | High | Review is advisory (not blocking); acceptable |

---

## Comparison: Phase B vs. Phase C

Phase B establishes these baseline measurements:

| Metric | Phase B (Sequential) | Phase C (Parallel) |
|--------|---------------------|--------------------|
| Wall-clock time | Measured | Compare |
| Total tokens consumed | Measured | Compare |
| Number of retries per component | Measured | Compare |
| Integration test pass rate | Measured | Compare |
| Review findings count | Measured | Compare |

Phase C runs the same project with fork/join topology (implement_server and implement_client
in parallel branches). The integration test is identical. The comparison tells us whether
parallel execution adds value or just overhead for this project scope.

---

## File Placement in Factory Repo

These artifacts should be committed to the factory repo at:
```
pipelines/v-multi-b/
  pipeline.dot
  project-spec.md
  design-summary.md (this file)
  contract/
    openapi.yaml
    ownership.json
    golden-io.json
    README.md
  scaffold/
    server/requirements.txt
    client/package.json
  scripts/
    setup.sh
    integration_test.sh
    prompt_server.md
    prompt_client.md
```
