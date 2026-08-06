# Solution notes

This branch holds the worked answer.
`main` holds the problem.
Read this only after you have tried the exercise yourself.

## What was actually hard

Nothing in the Stata was difficult.
Three things in the **data** give a wrong answer with no error message, and one thing in **Stata itself** does the same.

### Person A — a missing value is larger than every number

`gen n_age_65p = (age >= 65)` counts everyone with a missing age as elderly.
Age happens to be complete in this survey, so the bug would not show up here — which is exactly why the habit matters.
The fix is `(age >= 65) & !missing(age)`.

The dependency ratio is left **missing**, not zero, when a household has no working-age member.
A household of two pensioners supports itself on no earned income at all.
Calling that a dependency ratio of zero says the opposite of what is true.

### Person B — 310 households have nobody in work

The earnings file holds 9,690 households, not 10,000.
Building `hh_income.dta` from the earnings file therefore loses 310 households, and they are not a random 310: they are disproportionately the poorest.
The fix is to start from the household file, which is the frame, merge the earnings onto it, and set income to zero where the merge found nothing.

Separately, `income_job2` is **missing** for the 82% of earners with only one job.
`collapse (sum)` treats that missing as zero and gives the right answer by luck; `gen total = job1 + job2` gives missing for four earners in five.
The fix is to make the decision explicit — `replace income_job2 = 0 if missing(income_job2)` — once, at the top, rather than leaving it to whichever command happens to see it first.

### Person C — 45 consumption entries are exactly zero

Zero is a real answer: the household spent nothing on that good.
Dropping those rows shrinks the file from 60,000 rows to 59,955 and makes `n_citems` meaningless.
The fix is to keep them in the sums and count them separately.

### Stata — a slash followed by a star inside a comment

`*# WRITES : ${gdPostsimTemp}/*.dta` looks like a comment.
Stata reads the slash-star as the opening of a **block comment**, wherever it appears, and with no closing pair the rest of the file is silently ignored.
`03_postsim.do` then ran, printed nothing, wrote nothing and reported no error at all.
It cost a debugging session, and there is now a warning about it in `README.md` and in the file itself.

## How the four conflicts were resolved

All four shared files conflict the same way: three people added three different lines to the same place.
In every case the resolution is **keep all three sides, in file-name order**.
It is never "take mine".

| File | Resolution |
| --- | --- |
| `code/00_master.do` | Three `do` lines inside the marked pre-sim block, alphabetical, so everyone's diff lands in a predictable place. |
| `code/02_sim.do` | Person A's `use` opens the file, B and C `merge 1:1 hhid` onto it. A must come first: it is the file that carries the survey design variables. |
| `inputs/parameters.csv` | Three rows appended, one per person. Row order does not matter, but all three must survive: `02_sim.do` checks for all of them by name and stops if one is gone. |
| `README.md` | Three rows in the "Outputs produced" table. |

`02_sim.do` is the only one where the **order matters**, and the file says so in the block comment.

## Why the contract check exists

`mml_check_vars` is new in this exercise, and it is the reason parallel work is possible.

Each pre-simulation file lists the variables it promises and refuses to save a file that does not deliver them.
`03_postsim.do` checks the same list again from the consuming end.
Without it, a variable misspelled in `01b` surfaces two stages later as "variable inc_serv not found" inside a graph command, which tells you nothing about who was supposed to create it.

## Design decisions worth knowing

**Every product has 10,000 rows.**
All three pre-simulation files start from the household file rather than from their own topic file.
That single rule turns three separate cleaning problems into three tables that merge with `_merge == 3` everywhere.

**Units are converted once.**
Consumption is annual, earnings are monthly.
`02_sim.do` builds `inc_total_year` and nothing else multiplies by twelve.
A `× 12` applied in two files is the easiest way to be wrong by an order of magnitude and not notice.

**Deciles hold a tenth of the population, not a tenth of the households.**
`dec_c_pc` is weighted by `hhweight × n_members`.
Poor households are larger here, so household-weighted and population-weighted deciles are not the same, and per capita consumption is a statement about people.

**Income shares are missing, not zero, for households with no earner.**
A household with no labour income does not have an agriculture share of zero — it does not have one.

## The numbers this branch produces

| Statistic | Value |
| --- | --- |
| Households / people represented | 4,199,769 / 19,364,350 |
| Urban share, sample / weighted | 43.5% / 34.1% |
| Median annual consumption per capita, unweighted | 249,861 EXS |
| Gini of consumption per capita, unweighted / weighted | 0.420 / 0.414 |
| Gini of labour income per capita, weighted | 0.483 |
| Food share, poorest decile / richest | 0.499 / 0.280 |
| Poverty headcount at 150,000 EXS, unweighted / weighted | 25.3% / 31.7% |
| Households with no earner | 310 |
| Households with at least one zero consumption item | 44 |

Every one of these matches the archive's own `README.md`, which is the answer key.
