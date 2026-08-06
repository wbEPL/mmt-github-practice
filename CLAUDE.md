## Communication with user and chat

**The user does not have time to read prose and long chats, you must communicate efficiently.**
**Be extremely concise. Sacrifice grammar for the sake of concision.**
**Be direct and to the point. Use short bullet points and communicate in a structured way.**
**Disclose details progressively, if a user asks for the details to be disclosed.**
**Use simple, non-software-developers' vocabulary, you are communicating with economists.**

## Running Stata code in Claude Code

Load the **`stata-run`** skill and follow it by running Stata using an MCP server, that either exists or needs to be started. 
`scripts/run_stata.py` is the fallback.
Pick one and stay on it for the whole task.
Leverage multiple simultaneous server or refresh existing ones if needed.

## Writing stata code 

Always load **`stata`** skill.

## Markdown / Quarto / Text style

One sentence per line: never break sentences across multiple lines.


## Data provenance

Data sits in three tiers and flows in one direction only.

| Tier     | Global                       | Where it lives                          | Versioned by              | May the code write to it?    |
| -------- | ---------------------------- | --------------------------------------- | ------------------------- | ---------------------------- |
| Raw      | `$gdRaw`, under `$gdArchive` | OneDrive / SharePoint, outside the repo | SharePoint                | **Never**                    |
| Inputs   | `$gdInputs`                  | `inputs/`, inside the repo              | git                       | By hand, not by the pipeline |
| Produced | `$gdRun`, under `$gdRuns`    | `runs/<username>/`, gitignored          | Nothing, it is disposable | Pipeline only                |

All three roots are set in one place, `code/00_init.do` lines 22-26, keyed on `c(username)`.
Never hard-code a path anywhere else: derive it from a `$gd*` global or add the global there.

**The stage chain**, all inside `runs/<username>/`:

```
$gdRaw --01_presim.do--> $gdPresim   (01-presim/)
                              |
       --02_sim.do-------> $gdSim     (02-sim/)
                              |
       --03_postsim.do---> $gdPostsim (03-postsim/) + $gdOut (outputs/)
```

Each stage also has a scratch twin, `$gdPresimTemp`, `$gdSimTemp`, `$gdPostsimTemp`, pointing at `NN-stage-temp/`.

**Rules for any new read or write:**

- **One step back only.** A stage reads its predecessor's product folder and nothing else. Only `01_presim.do` may touch `$gdRaw`.
- **`$gdRaw` is read-only.** It is a shared archive; writing to it corrupts other people's work.
- **`-temp` is private scratch.** It is wiped every run, and no other stage may read it.
- **Wipe before write.** `00_master.do` runs `mml_clean` on each stage's folders before the stage, so a stale file cannot survive a re-run. `mml_clean` refuses any path outside `$gdRun`.
- **Fail loud on a missing input.** Open a stage with `cap confirm file` and exit with a named cause, as in `code/02_sim.do:33` and `code/03_postsim.do:31`.
- **The stage is in the folder name, not the file name.** No `_presim` suffixes, no date stamps, no version numbers.
- **Parameters travel with the outputs.** `03_postsim.do` writes scenario, growth rate and multiplier as columns and into the figure subtitle, so a stray file says what produced it.
- **Git is the record.** `inputs/` is committed, `runs/` is gitignored, raw data lives outside the repo entirely. `git log inputs/` is the audit trail.

**Use the helper commands in `code/ado/` rather than writing your own**, each has a `.sthlp`:
`mml_mkdir` creates folders and copes with the space in `OneDrive - WBG`, `mml_clean` wipes a folder inside `$gdRun`, `mml_check_dir` and `mml_check_global` are the fail-loud guards, `mml_csv_to_globals` turns `inputs/parameters.csv` into `$p_*` globals.

**Known gaps in the template, fix them when wiring up a real country:**

- `$gdRaw` is still the literal placeholder `${gdArchive}/{COUNTRY}/{SURVEYSUBFOLDER}` at `code/00_init.do:53`; Stata leaves the braces as text, so any real read fails until it is edited.
- The archive check at `code/00_init.do:49` only warns, so a run with a missing or unsynced OneDrive folder proceeds silently.
- `01_presim.do` says it reads `$gdRaw` but generates synthetic data; replace that block with the real ingest.
