# Testing the stata-run skill

Run this when someone asks whether Stata works here, whether this skill works, or what can actually be executed on this machine.
It answers those questions with evidence instead of assumption, and it takes a couple of minutes.

## Run it

```powershell
powershell -ExecutionPolicy Bypass -File <skill>\tests\run_tests.ps1
```

Useful parameters:

| Parameter | Default | Use it when |
|---|---|---|
| `-Port` | `4000` | A server is expected on a different port |
| `-SparePort` | `4002` | Port 4002 is taken; this is the scratch port for cold-start tests |
| `-ResultsPath` | temp file | You want the transcript written somewhere specific |

The harness is safe to run against a shared machine.
It health-checks the main server but never restarts it, and every cold-start test happens on `-SparePort` and stops what it started.
Working files go to a fresh temp directory, and nothing is written into the skill or the repo.

Exit code is `0` when everything passed and `1` when anything failed.

## What comes out

First a `PASS`/`FAIL` line per check, then a **capability report** — the part to actually read and act on:

```
CAPABILITY REPORT - what this machine can and cannot do
==============================================================================
Server discovery                   AVAILABLE    deepecon.stata-mcp-0.5.3
Rung 1  MCP tools                  MANUAL       not reachable from PowerShell
Rung 2  REST / run_stata.py        AVAILABLE    server healthy on port 4000
Rung 3  self-started server        AVAILABLE    cold start+run+stop verified on port 4002
Console analysis output            AVAILABLE    summarize + regress tables returned intact
Graph export (PNG)                 AVAILABLE    <path>\suite_plot.png
Alternate extension override       AVAILABLE    start_server.ps1 -ExtensionPath works
```

Each line is `AVAILABLE`, `UNAVAILABLE` with the reason, or `MANUAL`.
Report these verdicts to the user rather than the raw `PASS`/`FAIL` list, because the verdicts are what determine which rung of the ladder you may use.

**Showing the plot.** The report prints the PNG's absolute path.
Open it with your image reader — in Claude Code that is the `Read` tool — so the user sees the graph rather than a path to it.
This is also the proof that graph export works end to end on this machine.

## Finish the job: the rung-1 checks

PowerShell cannot call MCP tools, so `run_tests.ps1` marks rung 1 `MANUAL` and prints the four calls to make.
Make them yourself, then state the verdict.

| # | Call | Expect |
|---|---|---|
| 1 | `stata_run_selection` with `display 6*7` | `42` |
| 2 | `stata_run_file` on the `stata_suite.do` path the report prints | `SUITE_COMPLETE` |
| 3 | `stata_session` with `action=list` | a JSON list of sessions |
| 4 | `stata_session` with `action=destroy`, `session_id=default` | `Cannot destroy default session` |

Checks 1–3 passing means rung 1 is available, and it is then the rung to use.
Check 4 is expected to *fail that way* — it is what proves you cannot get a clean session on rung 1, which is the reason to drop to rung 2 when you need isolation.
If the `stata_*` tools are not in your tool list at all, rung 1 is unavailable; say so and use rung 2.

## What the tests cover

`run_tests.ps1` — discovery across all seven IDE roots, both documented failure messages, `run_stata.py` flags and exit codes, the REST surface (`/openapi.json` 200, `/` 404, exactly two endpoints), server lifecycle (idempotent start, cold start, stop), and the `-ExtensionPath` override.

`stata_suite.do` — the Stata-side behaviour the skill documents: the working directory is the do-file's own folder, a `cd` inside the file redirects it, a named log survives while `log close _all` would not, a captured error returns its log and execution continues, a `summarize` and `regress` come back readable, `graph export` writes a real PNG, and `clear all` + `macro drop _all` wipes locals as well as globals.

The suite is self-locating — it uses `c(pwd)`, which the server sets to the file's own directory — so it runs from anywhere with no editing.

## When something fails

A `FAIL` row names the check, and the transcript path is printed at the end.
Work down the ladder: if discovery fails, nothing below it can pass, so fix that first.
If discovery picked the wrong extension, re-run the discovery functions with `-Roots`, or launch explicitly with `start_server.ps1 -ExtensionPath`.
See SKILL.md, "Finding the server on this machine".
