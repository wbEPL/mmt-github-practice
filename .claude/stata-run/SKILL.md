---
name: stata-run
description: Run, troubleshoot, or build-and-execute Stata code through the best available transport to a Stata MCP server — connected MCP tools first, the server's REST API as the fallback, discovering and launching the server itself when neither is set up. Use whenever the user asks to run Stata code, a .do file, debug/troubleshoot Stata code, or build Stata code and execute it; also when they ask whether Stata works here, to test or verify the Stata setup, or what Stata execution options this machine has. Windows only.
---

# stata-run

This skill assumes nothing is set up yet.
It covers finding the Stata MCP server on this machine, starting it if it is not running, and choosing how to talk to it.

Stata itself has no HTTP interface.
What you actually talk to is a small Python server that a Stata IDE extension ships, which holds a live Stata process and exposes it over `localhost:4000`.
There is only ever one such server per port, so the question is never *which Stata* you reach — only *which transport* reaches it.

Windows only.
Lifecycle is managed by the PowerShell scripts in this skill's `scripts/` folder.

## Checking whether any of this works here

When you are asked whether Stata runs on this machine, whether this skill works, or what execution options exist — run the bundled test harness rather than reasoning about it:

```powershell
powershell -ExecutionPolicy Bypass -File <this skill>\tests\run_tests.ps1
```

It takes a couple of minutes, is safe on a shared machine, and ends with a **capability report** that marks each rung and feature `AVAILABLE`, `UNAVAILABLE` with the reason, or `MANUAL`.
Report those verdicts, not the raw pass/fail list.

Two things it needs from you:

- **Rung 1 is marked `MANUAL`**, because PowerShell cannot call MCP tools. The report prints the four calls to make, so make them and state the verdict.
- **The plot is a path, not a picture.** The report prints the absolute path of a PNG the suite generated; open it with your image reader (the `Read` tool in Claude Code) so the user sees the graph.

Full details are in [tests/README.md](tests/README.md).

## The transport ladder

Use a rung only when every rung above it is unavailable.

| # | Condition | Do this |
| --- | --- | --- |
| 1 | The host has the `stata-mcp` MCP server connected | Use the MCP tools **solely** |
| 2 | Rung 1 is unavailable, unstartable, failing, or misbehaving | Fall back to `scripts/run_stata.py` against the REST API |
| 3 | The host is **not permitted** to run or register MCP servers | Launch a standalone server with `scripts/start_server.ps1`, then drive it via rung 2 |

**Falling back is a decision, not a silent retry.**
When you drop a rung, say in your response which rung failed and why.
A silent fallback hides a broken host from the user, and they will hit it again tomorrow.

### Why there is no longer a "never use MCP" rule

An older version of this skill said *never use MCP tools*.
That was aimed at one narrow thing: the Stata IDE extension's own built-in editor tools, which run inside the editor's private session where you cannot see or reset the state.
It was written as a blanket ban on MCP, which is a different and much larger category, and that ban ruled out the best transport available.

The distinction that actually matters is kept: do not use the **editor's built-in** Stata tools.
Do use a properly registered MCP server (rung 1), or a standalone server you start yourself (rung 3).

### Pick one rung and stay on it

Within one task, do not interleave MCP calls and `run_stata.py` calls.
The sessions do not line up, and the way they fail to line up is worse than simply being separate, because it is conditional.

- Rung 1's tools always use the server's `default` session, so state carries from one MCP call to the next.
- Rung 2 with a fresh `--session-id` gets a clean Stata, with no globals or data from rung 1.
- Rung 2 with `--session-id` **omitted** lands in that same `default` session, so state leaks across the rung boundary.

A half-migrated workflow therefore either loses your macros or silently inherits stale ones, depending on a flag you may not have thought about.
Choosing a rung and staying there removes the question.

## Finding the server on this machine

Rung 1 needs none of this.
Rungs 2 and 3 need a path to the extension that ships the server, and to the Python interpreter that can run it.
`scripts/common.ps1` does this discovery for you — read this section so you can tell whether its answer is right, and so you can fix it when it is not.

Extension folders live under the user profile, one directory per IDE.
These are searched in order:

```
%USERPROFILE%\.vscode\extensions
%USERPROFILE%\.vscode-insiders\extensions
%USERPROFILE%\.vscode-server\extensions
%USERPROFILE%\.cursor\extensions
%USERPROFILE%\.windsurf\extensions
%USERPROFILE%\.positron\extensions
%USERPROFILE%\.positron-server\extensions
```

**Do not match on the folder name.**
The name carries a publisher and a version, and both differ between machines:

```
...\.vscode\extensions\deepecon.stata-mcp-0.5.3
...\.positron\extensions\deepecon.stata-mcp-0.5.3
...\.positron\extensions\ntluong95.positron-stata-0.1.2-universal
```

Several popular Stata extensions are syntax highlighters that ship no server at all, so a name match will also give you false positives.
The reliable test is behavioural: keep only the extension folders that actually contain a file called `stata_mcp_server.py`.
Publishers disagree about where that file goes — `deepecon` puts it in `src\`, `ntluong95` puts it in `python\` — so check both before falling back to a bounded recursive search.
`requirements.txt` lives beside the server script, so derive it from wherever the script was found rather than assuming `src\`.

When more than one candidate survives, the tie-break is: prefer `deepecon.stata-mcp` (the implementation this skill is written and tested against), then the highest version, then search-root order.

The venv interpreter is `<extension>\.venv\Scripts\python.exe` for every publisher seen so far.

To resolve all of this, dot-source `common.ps1` and call the functions on **separate lines**.
The inline `(. x; y)` form is a parse error in some agent harnesses.
Use an absolute path to `common.ps1`, because the working directory is not this skill's folder.

```powershell
. "<abs path to this skill>\scripts\common.ps1"
$ext          = Find-StataMcpExtension
$serverScript = Find-StataMcpServerScript -ExtensionPath $ext
$venvPython   = Get-VenvPython -ExtensionPath $ext
```

`Get-VenvPython` takes a **mandatory** `-ExtensionPath`, so it is always paired with `Find-StataMcpExtension`.

If discovery picks the wrong extension, or the machine keeps its extensions somewhere unusual, override the search rather than editing the script:

```powershell
$ext = Find-StataMcpExtension -Roots @("D:\some\other\extensions")
```

`start_server.ps1` takes the same escape hatch as `-ExtensionPath`, which skips discovery entirely:

```powershell
powershell -ExecutionPolicy Bypass -File scripts/start_server.ps1 `
  -ExtensionPath "$env:USERPROFILE\.positron\extensions\ntluong95.positron-stata-0.1.2-universal"
```

Both failure messages name every directory that was searched, so read the error before guessing.

## What every rung shares

These three behaviours belong to the server, not to the transport.
All three were observed identically on rungs 1 and 2 (2026-08-03, extension 0.5.3).
Each will cost you a debugging session if you meet it cold.

### 1. The working directory is the do-file's own directory

`working_dir` is accepted by the REST API and sent by `run_stata.py`, but it did not change `c(pwd)` in testing, and the MCP tools do not offer the parameter at all.
Whatever you pass, Stata runs with its working directory set to the folder the `.do` file lives in.

So do not try to control the working directory from the outside.
Control it from **inside the do-file**, which works on every rung and for a do-file stored anywhere — repo root, a `code/` folder, a temp directory:

```stata
cd "C:/abs/path/to/intended/workdir"
do "C:/abs/path/to/the/real/script.do"
```

The `cd` persists for the rest of the session, and a nested `do` inherits it.
This is the portable way to run a script that expects a particular working directory, such as one that resolves an init file by a relative path, from a wrapper you generated in a scratch folder.

### 2. `cap log close _all` blinds the transport — use a named log

The server captures Stata's output through a log of its own.
`log close _all` closes that log too, so everything after it is invisible: the call returns an empty result and looks exactly like a crash.
This is the real cause of "stata-run threw away my log" reports, and it has nothing to do with errors.

```stata
* Blinds the transport. Output comes back EMPTY:
cap log close _all
log using "run.log", replace

* Correct — name your log and close only that name:
cap log close mylog
log using "run.log", replace text name(mylog)
...
log close mylog
```

Always give your log a `name()`, and always `cap log close <thatname>` before opening it.
The `cap` matters because a previous run that died before its `log close` leaves the log open, and a bare `log using` then fails with `r(604) log file already open`.
On rung 1 you cannot escape that by taking a fresh session, so the `cap` is the only thing saving you.

### 3. Errors come back with the log intact

Both a captured and an uncaught error return the log.

| Do-file | What you get back |
| --- | --- |
| `cap noi sysuse nosuchdataset` | the full log, execution continues past the error |
| `sysuse nosuchdataset` (uncaught) | `Error:` + the log up to the failure + `r(601);`, execution stops |

Prefer `cap noi` for anything you expect might fail.
You keep the log *and* the run continues, so one invocation tells you about every failure instead of only the first.

Output is wrapped at Stata's `linesize`, which the server sets to 79.
Long paths and wide tables will be broken across lines or truncated, so display a substring such as ``substr("`p'", -20, .)`` when you need to read the tail of a long value.

## Rung 1 — the MCP tools

Three tools are exposed: `stata_run_file` (`file_path`, `timeout`), `stata_run_selection` (`selection`), and `stata_session` (`list` / `destroy`).

Why it is the default when available:

- **No terminal approvals at all.** Rungs 2 and 3 need a pre-approved allowlist for PowerShell, the venv python and the scripts; rung 1 needs none.
- **Multi-line code with double quotes just works.** Arguments arrive as JSON, so there is no PowerShell word-splitting and no `--code` quoting trap.
- **No discovery and no lifecycle.** The whole "Finding the server" section above is someone else's problem.

What it cannot do, and when to start on rung 2 instead:

- **No `session_id`.** Everything runs in `default`, and `stata_session destroy` refuses to destroy `default`, so you cannot get a clean Stata on rung 1. Reset in-band instead:
  ```stata
  clear all
  macro drop _all
  ```
  Run this at the **start** of a do-file, never in the middle of one.
  `macro drop _all` drops *local* macros as well as globals, so anything you had stashed in a `local` is gone from that point on — including the paths you were about to use.
  If the state is worse than a reset can fix — a hung Stata, or a log you cannot close — drop to rung 2 with a fresh `--session-id`, and say that you did.
- **No `working_dir`.** This costs nothing, since it has no effect on any rung; use the `cd` wrapper above.
- **Absolute paths only** for `file_path`.

`stata_session list` is still useful on rung 1.
It reports every session's `state` and `is_busy`, which is how you tell "Stata is thinking" from "Stata is wedged".

## Rung 2 — REST via `run_stata.py`

The server exposes exactly **two** endpoints:

- `GET  /run_file?file_path=<path>[&timeout=600&session_id=&working_dir=]`
- `POST /run_selection?selection=<urlencoded code>[&session_id=&working_dir=]`

The health check is `GET /openapi.json`, which returns 200 once the server is ready.
`GET /` returns 404, so never use `/` for health.

1. **Check the server is up.** Fetch `http://localhost:4000/openapi.json`, or run `& $venvPython scripts/run_stata.py --health` (prints `HEALTHY`, exit 0; exit 1 means down).
2. **Start it if it is down.** Run `scripts/start_server.ps1`, which is idempotent — it prints `Stata MCP server already healthy at ...` and returns immediately if one is running.
3. **Resolve the paths.** See "Finding the server on this machine" above.
4. **Run a `.do` file.** This is the path for any real script.
   ```powershell
   & $venvPython scripts/run_stata.py --file "C:/abs/path/to/script.do" `
     --timeout 600 --session-id <fresh-label>
   ```
   Use a **fresh `--session-id` per run** so you get a clean Stata; omitting it silently shares the `default` session with rung 1.
   Set the working directory with a `cd` inside the do-file, not with `--working-dir`.
5. **Run inline code**, for quote-free single-line snippets only.
   ```powershell
   & $venvPython scripts/run_stata.py --code "display 6*7" --session-id smoke
   ```
   **Never use `--code` for code containing double-quotes** such as variable labels, `display "..."`, or file paths.
   PowerShell word-splits the argument before `run_stata.py` can URL-encode it.
   Write a temp `.do` file and use `--file` instead.
6. **Read the returned log** and report the results or errors.

> **`fetch` tool limitation**: the agent's `fetch` tool is fine for the health check and for do-files that finish in a few seconds, but it silently cancels on anything longer such as package installs, large datasets, or simulations, returning `Error: Execution cancelled`.
> Use the terminal and `run_stata.py` for real scripts.

## Rung 3 — start your own server

When the host may not register or run MCP servers, the server is still yours to launch as an ordinary background process.
Only the MCP *plumbing* is off limits, not the Python program.

```powershell
powershell -ExecutionPolicy Bypass -File scripts/start_server.ps1
```

It discovers the extension, the server script, the venv and the Stata install, launches the server detached, and waits until it answers.
Then drive it exactly as in rung 2.

`start_server.ps1` is uv-first: it reuses the extension's existing `.venv`, and rebuilds with `uv venv` plus `uv pip install` — or `python -m venv` plus `pip` when `uv` is absent — if the venv is missing or broken.

```powershell
# Different port, explicit Stata path, or edition:
powershell -ExecutionPolicy Bypass -File scripts/start_server.ps1 -Port 4001 -Edition mp

# Stop, or recover a hung server (kills the process holding the port):
powershell -ExecutionPolicy Bypass -File scripts/stop_server.ps1 -Port 4001
```

Use a spare port when a shared server is already running on 4000 and you do not want to disturb other people's sessions.

## Recovering a hung session

1. **Rung 2 or 3 — take a fresh session.** Add `--session-id <newName>`; the server is multi-session, so no restart is needed.
2. **Rung 1 — you cannot.** `default` is not destroyable, so try `clear all` and `macro drop _all` first, and drop to rung 2 if that is not enough.
3. **The server itself is unresponsive**, meaning the health check times out. Run `scripts/stop_server.ps1`, then `scripts/start_server.ps1`.
4. **The environment is broken.** Run `start_server.ps1 -Reinstall` to force a clean venv rebuild.

## Commands to allow / bypass approval

Rung 1 needs no terminal approvals.
For rungs 2 and 3, pre-approve `uv`, the extension venv `python.exe`, `scripts/start_server.ps1`, `scripts/stop_server.ps1`, `scripts/run_stata.py`, and `Invoke-RestMethod` / `Invoke-WebRequest` / `curl` targeting `localhost:4000`.
Exact `settings.json` entries are under "Commands to allow" in [REFERENCE.md](REFERENCE.md).

## Notes

- Graphs are written only when the Stata code exports them with `graph export "name.png", replace`.
  They land in Stata's working directory, which is the do-file's folder unless the do-file `cd`s elsewhere.
- Detailed endpoint parameters, `run_stata.py` flags, server command-line options and troubleshooting are in [REFERENCE.md](REFERENCE.md).
