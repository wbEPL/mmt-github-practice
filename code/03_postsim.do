*# 03_postsim.do: EXAMPLE post-simulation + output stage ----------------------
*# Template placeholder: replace the body with the real indicator computation
*# and export (sim files -> indicators -> one table + one figure).
*#
*# READS  : ${gdSim} ONLY. Not presim, not raw.
*# WRITES : ${gdPostsimTemp}/example_postsim_step1.dta (intermediate, disposable)
*#          ${gdPostsim}/example_indicators.dta        (the stage's product)
*#          ${gdOut}/example_indicators.csv            (THE output table)
*#          ${gdOut}/example_figure.png                (THE output figure)
*# ----------------------------------------------------------------------------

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

*# --- read: sim only ---------------------------------------------------------
cap confirm file "${gdSim}/example_sim.dta"
if _rc {
    di as error "03_postsim: ${gdSim}/example_sim.dta not found — run 02_sim first."
    exit 601
}
qui use "${gdSim}/example_sim.dta", clear

*# --- intermediate -> temp ---------------------------------------------------
qui collapse (mean) baseline = income simulated = income_sim [pw = weight]
qui save "${gdPostsimTemp}/example_postsim_step1.dta", replace

*# --- parameters: label the results with the assumptions that made them ------
*# The scenario LABEL comes from the table in frame `params' (inputs/
*# parameters.do); the growth rate from inputs/parameters.csv. Both are carried
*# into the exported table AND the figure, so a stray .csv or .png on someone's
*# desktop still says which assumptions produced it.
mml_check_global p_scenario p_growth_rate p_growth_pct p_adult_equivalence ///
    p_base_year, fail ///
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
*# rate times the scenario multiplier, so labelling the plot with the raw 5%
*# while the bars move by 10% is how a figure ends up contradicting itself.
local gr_eff = ${p_growth_pct} * `mult'

*# --- product -> postsim/indicators ------------------------------------------
*# ${gdPostsim} was emptied by the master seconds ago; mml_clean keeps the
*# folder itself standing, so this save works on a re-run.
qui use "${gdPostsimTemp}/example_postsim_step1.dta", clear
qui gen str16 indicator = "mean income"
qui gen str8  scenario  = "${p_scenario}"
qui gen double growth_rate       = ${p_growth_rate}
qui gen double scenario_multiplier = `mult'
qui gen double growth_effective  = ${p_growth_rate} * `mult'
qui gen double adult_equivalence = ${p_adult_equivalence}
qui order indicator scenario
qui save "${gdPostsim}/example_indicators.dta", replace

*# --- outputs: exactly ONE table and ONE figure ------------------------------
qui export delimited using "${gdOut}/example_indicators.csv", replace

qui graph bar baseline simulated, ///
    bargap(20) blabel(bar, format(%9.1f)) ///
    legend(order(1 "Baseline" 2 "Simulated") rows(1)) ///
    ytitle("Mean income") ///
    title("Mean income: baseline vs simulated") ///
    subtitle("`slab' — effective growth `gr_eff'% — base year ${p_base_year}") ///
    note("EXAMPLE figure produced by 03_postsim.do" ///
         " — parameters from inputs/parameters.csv and inputs/parameters.do")
qui graph export "${gdOut}/example_figure.png", replace width(1600)
qui graph drop _all

di as text "  -> ${gdOut}/example_indicators.csv"
di as text "  -> ${gdOut}/example_figure.png"
