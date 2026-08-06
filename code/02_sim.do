*# 02_sim.do: SIMULATION — bring the three pre-simulation tables together -----
*# This file is SHARED. All three people edit it, in the same block, so it is
*# where the merge conflicts happen. Resolving them is the point of the exercise.
*#
*# The stage does two things and nothing else:
*#   1. MERGE the three household-level tables into one analysis file;
*#   2. DERIVE the handful of variables that need more than one table — per
*#      capita figures, budget shares, and the consumption decile everything
*#      downstream is grouped by.
*#
*# READS  : ${gdPresim} ONLY. Not the raw archive, not the temp folders — the
*#          hand-off between stages is the previous stage's product folder, so
*#          a stage can always be re-run on its own from what is on disk.
*# WRITES : ${gdSimTemp}/hh_merged.dta   (intermediate, disposable)
*#          ${gdSim}/hh_analysis.dta     (the stage's product)
*# ----------------------------------------------------------------------------

version 18

*# Initialization script. Do not change --------------------------------------
if ("${init_success}" != "1") {
    foreach f in "code/00_init.do" "00_init.do" "../code/00_init.do" {
        cap confirm file "`f'"
        if (!_rc & "${init_success}" != "1") do "`f'"
    }
}

if ("${init_success}" != "1") {
    di as error "00_init.do did not run — cd to the project root or code/ first."
    exit 601
}
*# End of initialization script. Do not change -------------------------------

di as text "----- 02_sim -----"

*# --- read: presim only ------------------------------------------------------
*# ${gdSim} was emptied by the master seconds ago, so a missing input must be
*# loud: a silent skip would leave an empty folder and no explanation. Every
*# file is named, so one run tells you which pre-simulation stage did not deliver.
local presim_files "hh_demographics hh_income hh_consumption"
local n_missing = 0
foreach f of local presim_files {
    cap confirm file "${gdPresim}/`f'.dta"
    if _rc {
        di as error "02_sim: ${gdPresim}/`f'.dta not found"
        local n_missing = `n_missing' + 1
    }
}
if (`n_missing' > 0) {
    di as text "Run the 01*_presim files first — see 00_master.do."
    exit 601
}

*# ===========================================================================
*# ***  THE MERGE BLOCK — SHARED. ALL THREE OF YOU EDIT THIS.  ***************
*#
*# This is the block that conflicts. Three people add three things to the same
*# twenty lines, so the second and third pull requests will not merge cleanly.
*# When that happens, KEEP ALL THREE SIDES in the order below. It is almost
*# never "take mine".
*#
*# ORDER MATTERS HERE, unlike the other three shared files:
*#
*#   Person A goes FIRST and OPENS the file with `use', because
*#   hh_demographics.dta is the one carrying the survey design variables —
*#   region, urban, stratum, psu and hhweight — for the whole pipeline.
*#
*#   Person B and Person C then `merge 1:1 hhid using ...' onto it.
*#
*# Each of the three blocks is four lines and looks like this:
*#
*#     *# --- Person B: income ---
*#     qui merge 1:1 hhid using "${gdPresim}/hh_income.dta"
*#     tab _merge
*#     assert _merge == 3
*#     qui drop _merge
*#
*# `tab _merge' before `assert' every time. The assert on its own tells you
*# that something did not match; the tab tells you how many and which way.
*# All three products have 10,000 rows keyed on hhid, so `_merge == 3' for
*# every row is the right expectation — if it is not, somebody's pre-simulation
*# file dropped households and that is the bug, not the merge.
*#
*# Person A's block is not a merge but an open, and it is two lines:
*#
*#     *# --- Person A: demographics is the BASE ---
*#     qui use "${gdPresim}/hh_demographics.dta", clear
*#     isid hhid
*#
*# ***  TODO — add your block below  *****************************************
*# ===========================================================================


*# ===========================================================================
*# ***  END OF THE MERGE BLOCK  **********************************************
*# ===========================================================================

qui save "${gdSimTemp}/hh_merged.dta", replace

*# --- parameters: both input forms -------------------------------------------
*# ${p_growth_rate} comes from inputs/parameters.csv; the scenario multiplier
*# comes from the TABLE that inputs/parameters.do put in frame `params'. Both
*# are loaded by 00_init.do.
*# The last three are the rows each person adds to inputs/parameters.csv:
*# p_n_deciles (Person A), p_months_per_year (Person B), p_poverty_line
*# (Person C). All three are used below, so a row left out of the csv stops the
*# run here and says which one.
mml_check_global p_growth_rate p_growth_pct p_scenario ///
    p_n_deciles p_months_per_year p_poverty_line, fail ///
    msg("They come from inputs/parameters.csv and inputs/parameters.do.")

cap frame params: qui count
if _rc {
    di as error "02_sim: frame params not found — did inputs/parameters.do run?"
    exit 111
}
frame params {
    qui su multiplier if scenario == "${p_scenario}", meanonly
    local mult = r(mean)
}
di as text "  scenario ${p_scenario}: growth ${p_growth_pct}% x `mult'"

*# --- product -> sim ----------------------------------------------------------
qui use "${gdSimTemp}/hh_merged.dta", clear

*# UNITS. Consumption is annual, earnings are monthly. Everything downstream
*# compares the two, so the annual figure is built once, here, and the monthly
*# one is kept beside it. A x12 applied twice in two different files is the
*# single easiest way to be wrong by an order of magnitude and not notice.
qui gen double inc_total_year = ${p_months_per_year} * inc_total
label var inc_total_year "Annual household labour income (EXS)"

*# Per capita on the ROSTER count, not on reported hhsize: n_members is what
*# the age bands and the sex counts were built from, so the denominators agree.
qui gen double c_pc   = c_total / n_members
qui gen double inc_pc = inc_total_year / n_members
label var c_pc   "Annual consumption per capita (EXS)"
label var inc_pc "Annual labour income per capita (EXS)"

qui gen double ln_c_pc   = ln(c_pc)
qui gen double ln_inc_pc = ln(inc_pc) if inc_pc > 0
label var ln_c_pc   "log annual consumption per capita"
label var ln_inc_pc "log annual labour income per capita"

*# Budget shares. c_total is strictly positive for every household, so no guard
*# is needed on these three.
qui gen double share_food    = c_food    / c_total
qui gen double share_nonfood = c_nonfood / c_total
qui gen double share_housing = c_housing / c_total
label var share_food    "Food share of consumption"
label var share_nonfood "Non-food share of consumption"
label var share_housing "Housing share of consumption"

*# Income shares. inc_total IS zero for the households with no earner, so these
*# are left missing there rather than dividing by zero — a household with no
*# labour income has no agriculture share, it does not have one of zero.
qui gen double share_agri     = inc_agri / inc_total if inc_total > 0
qui gen double share_formal   = inc_formal / inc_total if inc_total > 0
qui gen double share_job2     = inc_job2 / inc_total if inc_total > 0
label var share_agri   "Agriculture share of household labour income"
label var share_formal "Formal share of household labour income"
label var share_job2   "Second-job share of household labour income"

*# THE RANKING VARIABLE. Every table and figure in 03_postsim is grouped by it.
*# Weighted by hhweight x n_members, so the deciles hold a tenth of the
*# POPULATION each, not a tenth of the households: per capita consumption is a
*# statement about people, and larger households are poorer here, so the two
*# weightings do not give the same answer.
qui xtile dec_c_pc = c_pc [pw = hhweight * n_members], nq(${p_n_deciles})
label var dec_c_pc "Decile of per capita consumption (population-weighted)"

*# Poverty on the same per capita measure. The line is an ASSUMPTION, not data,
*# so it lives in inputs/parameters.csv and travels into the outputs with the
*# rest of them.
qui gen byte poor = (c_pc < ${p_poverty_line})
label var poor "Below the poverty line of ${p_poverty_line} EXS per capita"

*# --- the scenario -----------------------------------------------------------
*# The growth rate times the scenario multiplier, applied to labour income.
*# This is the only place the two are combined; 03_postsim reads the EFFECTIVE
*# rate back out of the parameters rather than recomputing it.
qui gen double inc_total_sim = inc_total_year * (1 + ${p_growth_rate} * `mult')
qui gen double inc_pc_sim    = inc_total_sim / n_members
label var inc_total_sim "Annual household labour income, simulated (EXS)"
label var inc_pc_sim    "Annual labour income per capita, simulated (EXS)"

*# --- checks before hand-off --------------------------------------------------
qui count
assert r(N) == 10000
isid hhid
assert !missing(hhweight, n_members, c_total, inc_total, dec_c_pc)
assert inrange(dec_c_pc, 1, ${p_n_deciles})
assert reldif(share_food + share_nonfood + share_housing, 1) < 1e-9

qui compress
qui save "${gdSim}/hh_analysis.dta", replace

di as text "  -> ${gdSim}/hh_analysis.dta"
