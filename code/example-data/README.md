# Synthetic example survey generator

This folder builds a fake-but-realistic household budget survey for teaching and testing.
The country, the survey, the people, the prices and the coordinates are all invented.
Nothing here reads real microdata, and nothing here writes to the SharePoint archive.

## Why it exists

People learning the MML Stata pipeline need data to practise on, and real household surveys cannot be shared.
This generator produces four linked datasets that behave like a real survey: poverty, inequality, Engel curves and Mincer earnings regressions all give sensible answers on it.

## What it produces

The survey is the **Household Budget Survey 2024 of the Republic of Examplandia**, survey id `EXC-HBS-2024`.
It has five regions, urban and rural strata, a two-stage cluster design and about 10,000 households.

| File | Rows | Unit |
| --- | --- | --- |
| `exc_hbs2024_household` | 10,000 | household |
| `exc_hbs2024_individual` | ~45,000 | person |
| `exc_hbs2024_consumption` | 60,000 | household by consumption item |
| `exc_hbs2024_income` | ~19,000 | employed person aged 15-64 |

Each file is written twice, as Stata `.dta` (with variable and value labels) and as `.csv`.
Seven figures and a deposit README with a full data dictionary are written alongside them.

## How to run it

```
Rscript code/example-data/00_run.R
```

Run it from the root of the repository.
It needs R with `dplyr`, `tidyr`, `ggplot2`, `haven` and `data.table`, all of which are already installed on the standard WBG image.
It takes about fifteen seconds.

Everything lands in `example-data-out/EXAMPLE-COUNTRY/`, which is gitignored.
The data is never committed: only these scripts are.
Copying the output folder into the SharePoint archive is a manual step, done by a person, not by this code.

## The three scripts

| Script | What it does |
| --- | --- |
| `00_run.R` | The only entry point. Sets the paths, the seed and the shared helper functions, calls the other two, then writes the deposit README and a single-file copy of the generator. |
| `01_generate.R` | Builds the four datasets, applies Stata labels, writes `.dta` and `.csv`, and computes the achieved statistics. |
| `02_figures.R` | Draws the seven figures. |

`00_run.R` also assembles `generate_example_data.R`, a single self-contained file with the other two scripts inlined, so the deposited folder can be reproduced without this repository.

## How the realism is achieved

Each household is given one hidden permanent-income number first, and everything else is drawn conditional on it.
That is what keeps the four files consistent with each other: richer households consume more, are better educated, work in services rather than agriculture and live in cities.

The parts worth knowing about when reading the code:

- **Cluster design.** Households are grouped into sampling units of ten to fourteen within a stratum, the unit gets a random effect on income and its own point on the map, so the data has a genuine design effect and mapped points cluster like a real sample.
- **Weights.** Urban strata are oversampled, so weighted and unweighted results genuinely differ. This is the teaching point of the weights, not a nuisance.
- **Engel curve.** Budget shares follow a Working-Leser equation in log per capita spending, with Dirichlet noise so shares are not a deterministic function of income.
- **Mincer earnings.** A standard log-wage equation with schooling, experience, sex, formality, industry, region and a large residual.
- **Calibration.** Two intercepts, the wage level and the consumption level, are solved at run time so the medians land on round numbers. Everything else is a fixed parameter in the script.
- **Deliberate imperfections.** Missing education, zero consumption items, earnings outliers and two near-duplicate households, so cleaning exercises have something to find.

## Changing it

The seed is `20260806`, fixed in `00_run.R`.
Re-running reproduces every value exactly; the `.dta` files carry a creation timestamp in their header, so only the `.csv` files are byte-for-byte identical between runs.

Behavioural parameters are all inline in `01_generate.R`, grouped by section and named after what they do.
After changing one, re-run and read the achieved statistics that the script prints: they are compared against the intended targets on the same lines.
The deposit README is regenerated from those same numbers, so it can never drift from the data.

## Rule

The data is synthetic and every output says so.
It must never be cited, published or reported as statistics about any real country.
