# TODO: name of your project

<!-- New project checklist. Comment it out once it is completed. -->

## New repository checklist

- [ ] Update the project description
- [ ] Add topics to the repository
- [ ] Add a website link if available
- [ ] Populate the readme
  - [ ] About: What? When? Why?
  - [ ] Authors: names and emails
  - [ ] Supervisors: names and emails
  - [ ] Reproducibility instructions: How?
    - [ ] Is the data documented, including where to get it from?
    - [ ] Does the code have a high-level description, and is it clear where to start?
    - [ ] Are the environment and dependencies documented?
    - [ ] Are the results documented and reproducible?
- [ ] Edit `.gitignore`.
- [ ] Comment-out the checklist

<!-- End of the checklist. -->


## About

TODO: short description of your project.

## Authors and supervisors

TODO: report who is responsible for this project, who supervises it and whom to reach out to if there are any questions.

## TODO: Where to start?

TODO: extensive description of the reproducibility of this project, e.g. the data it depends on.

Stata 16 or newer is required: the pipeline keeps parameters in a frame.

Before the first run, open `code/00_init.do` and add a block for your username setting two paths: `gdProject` (this repo) and `gdArchive` (the read-only raw-data archive).
`gdRuns` is optional and commented out: set it to put the run folders on another drive, otherwise they land in `runs/`, which is gitignored.

Then run `code/00_master.do`.
It is the only entry point: it initialises the environment, empties the run folders, and calls each stage in order.

| Script | Reads | Writes |
| --- | --- | --- |
| `code/00_init.do` | `inputs/` | paths, `$suser` run identity, `$p_*` parameters |
| `code/00_ado.do` | — | installs external ado, puts `code/ado/` on the adopath |
| `code/01_presim.do` | nothing yet: it builds synthetic data and carries a TODO to read `$gdRaw` | `$gdPresim` |
| `code/02_sim.do` | `$gdPresim` | `$gdSim` |
| `code/03_postsim.do` | `$gdSim` | `$gdPostsim`, `$gdOut` (one table, one figure) |

Each stage reads **only** its predecessor's product folder, so any stage can be re-run on its own from what is already on disk.
Every script starts with the same self-initialising block, so stages also run standalone.
The `*-temp` folders are scratch space: the master empties them on every run and nothing downstream may read them.

## Helper commands (`code/ado/`)

`00_ado.do` puts `code/ado/` on the adopath, so these are available in every stage.
`help mml_mkdir` and friends document each one.

| Command | What it does |
| --- | --- |
| `mml_mkdir` | Creates a folder and every missing parent above it. |
| `mml_clean` | Erases every file below a folder but keeps the folders; refuses any path outside `$gdRun`. |
| `mml_check_dir` | Reports every missing folder at once, or with `globals` the name of the global holding it; warns by default, `fail` to stop. |
| `mml_check_global` | Reports every global in a list that is not set; warns by default, `fail` to stop. |
| `mml_csv_to_globals` | Turns a `name,value` csv into globals, optionally with `prefix()`. |

Each has a test suite in `tests/`, and `tests/test_pipeline.do` runs the whole pipeline and checks what it wrote.
Run one with `do "tests/test_pipeline.do"` — they are not part of a normal run.

## Analysis inputs (`inputs/`)

Growth rates, elasticities, equivalence scales, poverty lines and scenario definitions are assumptions about the analysis, not data.
They live in `inputs/`, they are **committed to git**, and `git log inputs/` is the record of which assumptions produced which results.
`00_init.do` loads both files below once, so every stage sees the same values.
Both are optional, and a stage that needs a parameter it cannot find stops and names it.

**`inputs/parameters.csv` — flat scalars.** Columns `name,value,description`, and every row becomes a global `${p_<name>}`:

```csv
name,value,description
growth_rate,0.05,Income growth applied to every household in 02_sim
adult_equivalence,2,Divisor turning household income into per-adult-equivalent income
```

**`inputs/parameters.do` — when a parameter needs code.** Use it when the value is *derived* from another parameter, is a *list* rather than a scalar, or is a *table* that a `name,value` file cannot express.
The example sets the active scenario `$p_scenario` and builds a `scenario × multiplier × label` table into the Stata frame `params`, which `02_sim.do` and `03_postsim.do` read.
Switching `p_scenario` from `high` to `low` changes the results without editing a stage.

The `p_` prefix keeps parameters from colliding with the project's own globals; `mml_csv_to_globals` also refuses to define `suser`, the run identity, whatever the csv says.

The example carries the parameters into the exported table and the figure subtitle, so a stray `.csv` or `.png` still says which assumptions produced it.

**Data does not go here.** Raw microdata lives in `$gdRaw`, a read-only archive outside the repository, and is never committed.
Out of the box `$gdRaw` is still the `{COUNTRY}/{SURVEYSUBFOLDER}` placeholder, so the template runs end to end on synthetic data before you point it at an archive.

<!-- DO NOT EDIT BELOW THIS LINE -->

## License

This project is licensed under the MIT License together with the [World Bank IGO Rider](WB-IGO-RIDER.md). The Rider is purely procedural: it reserves all privileges and immunities enjoyed by the World Bank, without adding restrictions to the MIT permissions. Please review both files before using, distributing or contributing.
