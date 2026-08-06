# stata-run — Reference

Detailed reference for the `stata-run` skill.
Windows only.

The skill describes a transport ladder.
Rung 1 is the connected `stata-mcp` MCP tools, rung 2 is the REST API driven by `scripts/run_stata.py`, and rung 3 is a standalone server you launch yourself and then drive as rung 2.
Section 3 covers rung 1, sections 4 and 5 cover rungs 2 and 3, and everything else is shared.

## 1. Path discovery (no hardcoded username, publisher or version)

`scripts/common.ps1` discovers everything at runtime.

### `Get-StataMcpSearchRoot`

Returns the IDE extension directories that are searched, in priority order:

| # | Directory |
|---|-----------|
| 1 | `%USERPROFILE%\.vscode\extensions` |
| 2 | `%USERPROFILE%\.vscode-insiders\extensions` |
| 3 | `%USERPROFILE%\.vscode-server\extensions` |
| 4 | `%USERPROFILE%\.cursor\extensions` |
| 5 | `%USERPROFILE%\.windsurf\extensions` |
| 6 | `%USERPROFILE%\.positron\extensions` |
| 7 | `%USERPROFILE%\.positron-server\extensions` |

Directories that do not exist are skipped silently, since most machines have only one or two IDEs installed.

### `Find-StataMcpExtension [-Roots <string[]>]`

Returns the extension folder that ships a Stata MCP server.

Folder names encode a publisher and a version, and both vary between machines:

```
...\.vscode\extensions\deepecon.stata-mcp-0.5.3
...\.positron\extensions\deepecon.stata-mcp-0.5.3
...\.positron\extensions\ntluong95.positron-stata-0.1.2-universal
```

Matching on the name is therefore unreliable in both directions.
It misses publishers you have not seen, and it matches Stata extensions that ship no server at all — `kylebarron.stata-enhanced` and `randrescastaneda.stataglow` are common examples.

So the filter is behavioural rather than nominal: a folder is a candidate only if it contains `stata_mcp_server.py`.
Among the candidates, the ordering is `deepecon.stata-mcp` first (the implementation this skill is written and tested against), then highest version, then search-root order.

`-Roots` overrides the searched directories.
Use it for an unusual install location, or to test one IDE's layout on a machine that has another.
`start_server.ps1 -ExtensionPath <path>` is the matching escape hatch for launching: it skips discovery and uses the folder you name, throwing if that folder does not exist.

Both failure modes throw with the full list of directories that were searched:

- no search root exists at all → `No IDE extension directories found. Looked in: ...`
- roots exist but none contains a server → `No Stata MCP server found. Searched for stata_mcp_server.py under: ...`

### `Find-StataMcpServerScript -ExtensionPath <path>`

Returns the path to `stata_mcp_server.py` inside an extension folder, or `$null`.

Publishers disagree about the layout, so `src\` and `python\` are checked first, then the extension root, then a recursive search bounded to depth 3:

| Publisher | Server script | `requirements.txt` |
|-----------|---------------|--------------------|
| `deepecon.stata-mcp` | `<ext>\src\stata_mcp_server.py` | `<ext>\src\requirements.txt` |
| `ntluong95.positron-stata` | `<ext>\python\stata_mcp_server.py` | `<ext>\python\requirements.txt` |

`requirements.txt` always sits beside the server script, so derive its path from the discovered script rather than assuming a subfolder.

### `Get-VenvPython -ExtensionPath <path>`

Returns `<extension>\.venv\Scripts\python.exe`.
The parameter is **mandatory**, so this function is always paired with `Find-StataMcpExtension`.
The layout has been the same for every publisher seen so far.

### `Find-StataInstall`

Returns the newest `Stata*` or `StataNow*` directory under `%ProgramFiles%` or `%ProgramFiles(x86)%`.

### `Test-StataServer [-StataHost] [-Port] [-TimeoutSec]`

Returns `$true` when `GET /openapi.json` answers 200 on the given host and port.

### Usage

Dot-source with an absolute path, and call on separate lines.
The inline `(. x; y)` form is a parse error in some agent harnesses.

```powershell
. "<abs path to this skill>\scripts\common.ps1"
$ext          = Find-StataMcpExtension
$serverScript = Find-StataMcpServerScript -ExtensionPath $ext
$venvPython   = Get-VenvPython -ExtensionPath $ext
```

## 2. Server command-line parameters

`stata_mcp_server.py` key flags, with defaults as shipped by `deepecon.stata-mcp`:

| Flag | Default | Meaning |
|------|---------|---------|
| `--stata-path` | (discovered) | Stata install directory |
| `--stata-edition` | `mp` | `mp` \| `se` \| `be` |
| `--host` | `localhost` | Bind host |
| `--port` | `4000` | Port |
| `--workspace-root` | (cwd) | Workspace root for logs |
| `--log-file` | `stata_mcp_server.log` | Log path |
| `--log-level` | `INFO` | DEBUG/INFO/WARNING/ERROR/CRITICAL |
| `--force-port` | off | Kill whatever holds the port |
| `--result-display-mode` | `compact` | `compact` \| `full` |
| `--max-output-tokens` | `10000` | 0 = unlimited |
| `--no-multi-session` | off | Use a single shared Stata instance |
| `--max-sessions` | `100` | Concurrent sessions |
| `--session-timeout` | `3600` | Idle session timeout (s) |

Other publishers accept a superset of these — `ntluong95.positron-stata` adds `--log-file-location`, `--custom-log-directory` and `--multi-session` — so the flags `start_server.ps1` passes are safe across both.
If you meet a server that rejects a flag, check its own `--help` rather than assuming this table.

## 3. MCP tools (rung 1)

When the host has `stata-mcp` connected (`http://localhost:4000/mcp-streamable`), three tools are exposed.
This is the **same server on the same port** that the REST path talks to; only the transport differs.

| Tool | Parameters | Notes |
|------|-----------|-------|
| `stata_run_file` | `file_path` (absolute), `timeout` (default 600) | No `session_id`, no `working_dir` |
| `stata_run_selection` | `selection` | Multi-line code and double quotes are safe, because arguments arrive as JSON and there is no PowerShell word-splitting |
| `stata_session` | `action` = `list` \| `destroy`, `session_id` (for destroy) | `list` reports `state`, `is_busy`, `created_at` and `last_activity` per session |

Behaviour worth knowing, observed 2026-08-03 against extension 0.5.3:

- Both run tools use the server's `default` session, so state carries between them — a global set by `stata_run_selection` is visible to a later `stata_run_file`.
- `stata_session destroy` refuses `default` with "Cannot destroy default session", so there is no clean slate on rung 1.
  Reset in-band with `clear all` and `macro drop _all`, or fall back to rung 2 with a fresh `--session-id`.
  Put that reset at the start of a do-file: `macro drop _all` drops *local* macros too, not only globals, so running it mid-file silently empties the locals the rest of the file depends on.
- Rung 1 requires **no terminal command approvals**, which is its main practical advantage over rungs 2 and 3, because no approval prompt can block the agent mid-task.

## 4. REST endpoints (rungs 2–3; the only two exposed)

### `GET /run_file`

Query params:

- `file_path` (required) — absolute path to a `.do` file.
- `timeout` (default `600`) — Stata execution timeout in seconds.
- `session_id` (optional) — isolated named session.
  A fresh name gives a clean Stata, and **omitting it lands in the same `default` session the rung-1 MCP tools use**, which is how state leaks across the rung boundary.
- `working_dir` (optional) — accepted, but it did **not** change `c(pwd)` in testing.
  Stata runs in the folder the `.do` file lives in, so set the working directory with a `cd` at the top of the do-file instead.

Usable directly with the agent's **`fetch` tool**, since it is a GET.

### `POST /run_selection`

Query params:

- `selection` (required, URL-encoded) — Stata code, where newlines are fine once encoded.
- `session_id` (optional), `working_dir` (optional, with the same caveat as above).

Use `run_stata.py --file` with a temp `.do` file for any code containing double-quotes or multiple lines.
PowerShell word-splits double-quoted arguments before `run_stata.py` receives them, so the Python helper's URL-encoding never gets a chance to fix it.
`--code` is safe only for quote-free single-liners.

### Health

`GET /openapi.json` returns 200 and a JSON body once ready.
`GET /` returns 404, so never use it for health.

**`fetch` tool limitation**: the agent's `fetch` tool works reliably for the health check and for do-files that finish in a few seconds.
For any do-file that installs packages, loads large datasets, or runs a simulation, it returns `"Error: Execution cancelled"` mid-execution.
Always use the terminal and `run_stata.py --file` for real pipeline scripts.

## 5. run_stata.py options (rungs 2–3)

```
--host           default localhost
--port           default 4000
--code  <str>    inline code -> POST /run_selection   (mutually exclusive)
--file  <path>   .do file     -> GET  /run_file        (mutually exclusive)
--health         check health and exit                 (mutually exclusive)
--session-id     isolated named session (fresh name = recover a hung session;
                 omit it and you share the `default` session with rung 1)
--working-dir    sent to the server, but had no effect on c(pwd) — use `cd`
--timeout        Stata exec timeout (run_file), default 600
--http-timeout   HTTP client timeout, default 900
```

Exit codes: `0` ok, `1` health DOWN, `2` server not responding, `3` transport error.

The script uses only the standard library, so any Python 3.8 or newer will run it — the extension's venv python is simply the one guaranteed to exist.

## 6. Recovering a hung session

1. Rung 2 or 3 — take a fresh session with `run_stata.py --code "..." --session-id run2`, which needs no restart.
2. Rung 1 — there is no fresh session, because `default` cannot be destroyed.
   Try `clear all` and `macro drop _all` via `stata_run_selection`, and if that is not enough, fall back to rung 2 and report the fallback.
3. The server is unresponsive — run `stop_server.ps1`, which kills the process holding the port, then `start_server.ps1`.
4. The environment is broken — run `start_server.ps1 -Reinstall` to force a clean venv rebuild.

## 7. Commands to allow / bypass approval

Rung 1 needs none of this, because the MCP tools are not terminal commands and no approval prompt can block the agent.
The rest applies to rungs 2 and 3.

### Session level

When prompted to approve a terminal command, approve these patterns once and choose "always allow" for the session:

- `powershell -File ...start_server.ps1` and `...stop_server.ps1`
- `& "...\.venv\Scripts\python.exe" ...run_stata.py ...`
- `uv venv ...` and `uv pip install ...`
- `Invoke-RestMethod` / `Invoke-WebRequest` / `curl` to `http://localhost:4000/...`

### User level (VS Code `settings.json`)

Add auto-approve entries (regex) so the agent never blocks on these:

```jsonc
{
  "chat.tools.terminal.autoApprove": {
    "/start_server\\.ps1/": true,
    "/stop_server\\.ps1/": true,
    "/run_stata\\.py/": true,
    "/^uv (venv|pip) /": true,
    "/localhost:4000/": true
  }
}
```

> Adjust to your VS Code version's auto-approve schema.
> Keep approvals scoped to these specific scripts and host, and do not blanket-approve all terminal commands.

## 8. Graphs

Stata writes graphs only when the code exports them:

```stata
graph export "myplot.png", replace
```

PNGs are written to Stata's working directory, which is the do-file's own folder unless the do-file `cd`s somewhere else.
Neither `--working-dir` nor `working_dir` moves them.
Open them in the editor with `code "<path>.png"`.

## 9. Logging from inside a do-file

The server captures Stata's output through a log of its own, so `log close _all` closes the transport's log too and the call returns **empty output** on every rung.
Name your log and close only that name:

```stata
cap log close mylog
log using "run.log", replace text name(mylog)
...
log close mylog
```

The leading `cap` matters.
A run that died before its `log close` leaves the log open, and a bare `log using` then fails with `r(604) log file already open`.
On rung 1 you cannot dodge that with a fresh session, so `cap` is the only guard.
