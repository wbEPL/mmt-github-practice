*# 03_postsim.do: POST-SIMULATION — indicators, tables and figures -------------
*# GIVEN CODE. Nobody edits this file during the exercise. It is written against
*# the variable contract in README.md and nothing else, so it runs untouched the
*# moment the three pre-simulation files and the merge in 02_sim.do are right —
*# and fails, naming the variable, when they are not.
*#
*# READS  : ${gdSim} ONLY. Not presim, not raw.
*# WRITES : ${gdPostsimTemp}/summary_raw.dta (intermediate, disposable)
*#          ${gdPostsim}/indicators.dta      (the stage's product)
*#          ${gdPostsim}/deciles.dta
*#          ${gdOut}/tab_summary.csv         (headline indicators)
*#          ${gdOut}/tab_deciles.csv         (everything by consumption decile)
*#          ${gdOut}/fig_ ... .png           (seven figures, named at the bottom)
*# ----------------------------------------------------------------------------
*#
*# NOTE ON COMMENTS. Never write a slash followed by a star in a comment, not
*# even inside a path such as a folder followed by a wildcard. Stata reads it as
*# the start of a BLOCK comment wherever it appears, and with no closing pair the
*# rest of the file is silently swallowed: the stage runs, prints nothing, writes
*# nothing, and reports no error. That is what the wildcard on this line used to
*# do, and it cost a debugging session.

version 19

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

di as text "----- 03_postsim -----"

*# --- a weighted Gini ---------------------------------------------------------
*# Defined here rather than in code/ado/ because it is used by this file only.
*# The covariance-free form: sort by x, take cumulative population and cumulative
*# income shares, and the Gini is one minus the trapezoid area under the Lorenz
*# curve. Works for any weight, including a weight of one for the unweighted case.
cap program drop _pg_gini
program define _pg_gini, rclass
    version 16
    args y w
    preserve
    qui keep if !missing(`y', `w') & `w' > 0
    qui sort `y'
    tempvar cw cy sw sy dw ss prod
    qui gen double `cw' = sum(`w')
    qui gen double `cy' = sum(`w' * `y')
    qui su `cw', meanonly
    local W = r(max)
    qui su `cy', meanonly
    local Y = r(max)
    qui gen double `sw' = `cw' / `W'
    qui gen double `sy' = `cy' / `Y'
    qui gen double `dw' = `sw' - cond(_n == 1, 0, `sw'[_n-1])
    qui gen double `ss' = `sy' + cond(_n == 1, 0, `sy'[_n-1])
    qui gen double `prod' = `dw' * `ss'
    qui su `prod', meanonly
    local g = 1 - r(sum)
    restore
    return scalar gini = `g'
end

*# --- read: sim only ---------------------------------------------------------
cap confirm file "${gdSim}/hh_analysis.dta"
if _rc {
    di as error "03_postsim: ${gdSim}/hh_analysis.dta not found — run 02_sim first."
    exit 601
}
qui use "${gdSim}/hh_analysis.dta", clear

*# --- the contract, checked from the consuming end ----------------------------
*# The same list the pre-simulation files promise, asserted by the file that
*# actually needs it. A name that got through 01 and 02 misspelled is named here
*# instead of surfacing as "variable not found" inside a graph command.
mml_check_vars hhid region urban stratum psu hhweight ///
    n_members n_male n_female ///
    n_age_0_14 n_age_15_24 n_age_25_44 n_age_45_64 n_age_65p ///
    n_working_age n_dependents dep_ratio ///
    n_earners inc_total inc_job1 inc_job2 inc_agri inc_manu inc_serv ///
    inc_formal inc_informal inc_total_year inc_total_sim ///
    c_total c_food c_nonfood c_housing ///
    c_cereals c_meatfish c_fruitveg c_clothing c_transport c_rentutil ///
    c_pc inc_pc ln_c_pc share_food share_nonfood share_housing ///
    share_agri share_job2 dec_c_pc poor, fail ///
    msg("02_sim.do did not deliver the contract. The full list is in README.md.")

*# --- parameters: label the results with the assumptions that made them ------
mml_check_global p_scenario p_growth_rate p_growth_pct p_base_year ///
    p_poverty_line, fail ///
    msg("They come from inputs/parameters.csv and inputs/parameters.do.")

cap frame params: qui count
if _rc {
    di as error "03_postsim: frame params not found — did inputs/parameters.do run?"
    exit 111
}
frame params {
    qui levelsof label if scenario == "${p_scenario}", local(slab) clean
    qui su multiplier if scenario == "${p_scenario}", meanonly
    local mult = r(mean)
}

*# Report the EFFECTIVE growth, not the raw ${p_growth_pct}: 02_sim applies the
*# rate times the scenario multiplier, so labelling a plot with the raw 5% while
*# the numbers moved by 10% is how a figure ends up contradicting itself.
local gr_eff : di %4.1f (${p_growth_pct} * `mult')
local stamp  "`slab' — effective growth `gr_eff'% — base year ${p_base_year}"
local warn   "Synthetic data — Republic of Examplandia, EXC-HBS-2024. Not real statistics."

*# The population weight: households represented, times people in each.
qui gen double popw = hhweight * n_members
label var popw "Population weight (households represented x members)"

*# ============================================================================
*# TABLE 1 — headline indicators, weighted and unweighted side by side
*# ============================================================================
*# Both columns on purpose: urban households are oversampled, so the two differ,
*# and seeing them next to each other is the point.
tempname pf
qui postfile `pf' str44 indicator double unweighted double weighted ///
    using "${gdPostsimTemp}/summary_raw.dta", replace

qui count
local n = r(N)
qui su n_members, meanonly
local people = r(sum)
qui su hhweight, meanonly
local hhpop = r(sum)
qui su popw, meanonly
local pop = r(sum)
post `pf' ("Households")  (`n')      (`hhpop')
post `pf' ("People")      (`people') (`pop')

foreach v in n_members dep_ratio urban c_pc inc_pc share_food share_agri ///
             share_job2 n_earners {
    qui su `v', meanonly
    local u = r(mean)
    qui su `v' [aw = hhweight], meanonly
    local w = r(mean)
    local lbl : variable label `v'
    if ("`lbl'" == "") local lbl "`v'"
    post `pf' ("mean: `lbl'") (`u') (`w')
}

*# The poverty headcount is a statement about PEOPLE, so it is weighted by
*# population and not by households — poor households are larger, and weighting
*# by hhweight understates poverty for that reason alone.
qui su poor, meanonly
local u = r(mean)
qui su poor [aw = popw], meanonly
local w = r(mean)
post `pf' ("poverty headcount (line ${p_poverty_line} EXS)") (`u') (`w')

qui su c_pc, detail
local u = r(p50)
_pctile c_pc [pw = popw], p(50)
local w = r(r1)
post `pf' ("median: annual consumption per capita (EXS)") (`u') (`w')

*# Inequality of per capita consumption, per person and per household.
tempvar one
qui gen double `one' = 1
_pg_gini c_pc `one'
local u = r(gini)
_pg_gini c_pc popw
local w = r(gini)
post `pf' ("Gini, consumption per capita") (`u') (`w')

_pg_gini inc_pc `one'
local u = r(gini)
_pg_gini inc_pc popw
local w = r(gini)
post `pf' ("Gini, labour income per capita") (`u') (`w')

*# The scenario, as an indicator rather than a footnote, so a stray csv still
*# says which assumptions produced it.
qui su inc_total_year [aw = hhweight], meanonly
local base = r(mean)
qui su inc_total_sim [aw = hhweight], meanonly
local sim = r(mean)
post `pf' ("mean annual household income, baseline (EXS)")  (`base') (`base')
post `pf' ("mean annual household income, simulated (EXS)") (`sim')  (`sim')

qui postclose `pf'

qui use "${gdPostsimTemp}/summary_raw.dta", clear
qui gen str8   scenario           = "${p_scenario}"
qui gen double growth_rate        = ${p_growth_rate}
qui gen double scenario_multiplier = `mult'
qui gen double growth_effective   = ${p_growth_rate} * `mult'
qui gen int    base_year          = ${p_base_year}
qui order indicator unweighted weighted scenario
qui save "${gdPostsim}/indicators.dta", replace
qui export delimited using "${gdOut}/tab_summary.csv", replace

list indicator unweighted weighted, noobs sep(0) abbrev(12)

*# ============================================================================
*# TABLE 2 — everything by decile of per capita consumption
*# ============================================================================
qui use "${gdSim}/hh_analysis.dta", clear
qui gen double popw = hhweight * n_members

qui collapse (mean) c_pc inc_pc share_food share_nonfood share_housing ///
                    share_agri share_formal share_job2 poor ///
                    n_members n_earners dep_ratio ///
                    n_age_0_14 n_age_15_24 n_age_25_44 n_age_45_64 n_age_65p ///
             [pw = popw], by(dec_c_pc)

qui gen str8   scenario    = "${p_scenario}"
qui gen double growth_rate = ${p_growth_rate}
qui gen int    base_year   = ${p_base_year}
qui save "${gdPostsim}/deciles.dta", replace
qui export delimited using "${gdOut}/tab_deciles.csv", replace

di as text _n "  food share by decile of per capita consumption:"
list dec_c_pc c_pc share_food share_housing dep_ratio, noobs sep(0) abbrev(14)

*# ============================================================================
*# THE SEVEN FIGURES
*# ============================================================================
qui use "${gdSim}/hh_analysis.dta", clear
qui gen double popw = hhweight * n_members

*# --- 1. age structure, urban against rural ----------------------------------
qui graph bar (mean) n_age_0_14 n_age_15_24 n_age_25_44 n_age_45_64 n_age_65p ///
    [pw = hhweight], over(urban) stack ///
    bar(1, color(navy)) bar(2, color(midblue)) bar(3, color(eltblue)) ///
    bar(4, color(sandb)) bar(5, color(cranberry)) ///
    legend(order(1 "0-14" 2 "15-24" 3 "25-44" 4 "45-64" 5 "65+") rows(1) size(small)) ///
    ytitle("Members per household") ///
    title("Household age structure, urban against rural") ///
    subtitle("`stamp'") note("`warn'" " Weighted by hhweight. Produced by 03_postsim.do.")
qui graph export "${gdOut}/fig_age_structure.png", replace width(1600)

*# --- 2. dependency ratio by consumption decile ------------------------------
qui graph bar (mean) dep_ratio [pw = popw], over(dec_c_pc) ///
    bar(1, color(navy)) blabel(bar, format(%4.2f) size(vsmall)) ///
    ytitle("Dependants per working-age member") ///
    b1title("Decile of per capita consumption") ///
    title("Dependency ratio falls as households get richer") ///
    subtitle("`stamp'") note("`warn'" " Population-weighted. Produced by 03_postsim.do.")
qui graph export "${gdOut}/fig_dependency_by_decile.png", replace width(1600)

*# --- 3. income composition by industry, across deciles ----------------------
qui graph bar (mean) share_agri (mean) share_formal [pw = popw], ///
    over(dec_c_pc) ///
    bar(1, color(sandb)) bar(2, color(navy)) ///
    legend(order(1 "Agriculture share" 2 "Formal-job share") rows(1) size(small)) ///
    ytitle("Share of household labour income") ///
    b1title("Decile of per capita consumption") ///
    title("Where household income comes from, by decile") ///
    subtitle("`stamp'") note("`warn'" " Households with no earner are excluded. Produced by 03_postsim.do.")
qui graph export "${gdOut}/fig_income_by_sector.png", replace width(1600)

*# --- 4. main job against second job -----------------------------------------
qui preserve
qui keep if inc_total > 0
qui gen double inc_job1_y = 12 * inc_job1
qui gen double inc_job2_y = 12 * inc_job2
qui graph bar (mean) inc_job1_y (mean) inc_job2_y [pw = hhweight], ///
    over(dec_c_pc, label(labsize(vsmall))) over(urban) stack ///
    bar(1, color(navy)) bar(2, color(cranberry)) ///
    legend(order(1 "Main job" 2 "Second job") rows(1) size(small)) ///
    ytitle("Annual household labour income (EXS)") ///
    title("Main and second jobs, by decile and location") ///
    subtitle("`stamp'") note("`warn'" " Households with at least one earner. Produced by 03_postsim.do.")
qui graph export "${gdOut}/fig_income_job1_job2.png", replace width(1600)
qui restore

*# --- 5. the Engel curve ------------------------------------------------------
*# The food share against log per capita consumption: the oldest empirical
*# regularity in economics, and the one this data was built to reproduce.
qui twoway (scatter share_food ln_c_pc, msize(vtiny) mcolor(navy%15)) ///
           (lowess share_food ln_c_pc, lcolor(cranberry) lwidth(medthick) bwidth(0.4)), ///
    legend(order(2 "Local mean") rows(1) size(small)) ///
    ytitle("Food share of consumption") ///
    xtitle("log annual consumption per capita (EXS)") ///
    title("Engel curve: the food share falls as households get richer") ///
    subtitle("`stamp'") note("`warn'" " One point per household. Produced by 03_postsim.do.")
qui graph export "${gdOut}/fig_engel_curve.png", replace width(1600)

*# --- 6. consumption composition by decile -----------------------------------
qui graph bar (mean) share_food share_nonfood share_housing [pw = popw], ///
    over(dec_c_pc) stack ///
    bar(1, color(sandb)) bar(2, color(midblue)) bar(3, color(navy)) ///
    legend(order(1 "Food" 2 "Non-food" 3 "Housing") rows(1) size(small)) ///
    ytitle("Share of household consumption") ///
    b1title("Decile of per capita consumption") ///
    title("What households spend their money on, by decile") ///
    subtitle("`stamp'") note("`warn'" " Population-weighted. Produced by 03_postsim.do.")
qui graph export "${gdOut}/fig_consumption_composition.png", replace width(1600)

*# --- 7. income against consumption -------------------------------------------
*# Consumption is smoother than income — the cloud is flatter than the 45-degree
*# line — which is what makes consumption the better welfare measure.
qui twoway (scatter ln_c_pc ln_inc_pc if inc_pc > 0, msize(vtiny) mcolor(navy%15)) ///
           (lfit ln_c_pc ln_inc_pc if inc_pc > 0, lcolor(cranberry) lwidth(medthick)), ///
    legend(order(2 "Linear fit") rows(1) size(small)) ///
    ytitle("log consumption per capita") ///
    xtitle("log labour income per capita") ///
    title("Consumption varies less than income") ///
    subtitle("`stamp'") note("`warn'" " Households with at least one earner. Produced by 03_postsim.do.")
qui graph export "${gdOut}/fig_income_vs_consumption.png", replace width(1600)

qui graph drop _all

di as text _n "  -> ${gdOut}/tab_summary.csv"
di as text    "  -> ${gdOut}/tab_deciles.csv"
foreach g in age_structure dependency_by_decile income_by_sector ///
             income_job1_job2 engel_curve consumption_composition ///
             income_vs_consumption {
    di as text "  -> ${gdOut}/fig_`g'.png"
}
