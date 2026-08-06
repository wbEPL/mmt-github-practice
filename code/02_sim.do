*# 02_sim.do: EXAMPLE simulation stage ----------------------------------------
*# Template placeholder: replace the body with the real simulation loop
*# (scenarios x years -> sim files).
*#
*# READS  : ${gdPresim} ONLY. Not the raw archive, not the temp folders — the
*#          hand-off between stages is the previous stage's product folder, so
*#          a stage can always be re-run on its own from what is on disk.
*# WRITES : ${gdSimTemp}/example_sim_step1.dta   (intermediate, disposable)
*#          ${gdSim}/example_sim.dta            (the stage's product)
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

di as text "----- 02_sim -----"

*# --- read: presim only ------------------------------------------------------
*# ${gdSim} was emptied by the master seconds ago, so a missing input must be
*# loud: a silent skip would leave an empty folder and no explanation.
cap confirm file "${gdPresim}/example_presim.dta"
if _rc {
    di as error "02_sim: ${gdPresim}/example_presim.dta not found — run 01_presim first."
    exit 601
}
qui use "${gdPresim}/example_presim.dta", clear

*# --- parameters: both input forms -------------------------------------------
*# ${p_growth_rate} and ${p_adult_equivalence} come from inputs/parameters.csv;
*# the scenario multiplier comes from the TABLE that inputs/parameters.do put
*# in frame `params'. Both are loaded by 00_init.do. The equivalence scale
*# is the same global 01_presim used, so it cannot drift between stages the way
*# two hard-coded 2s would.
mml_check_global p_growth_rate p_adult_equivalence p_scenario, fail ///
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

*# --- intermediate -> temp ---------------------------------------------------
qui gen double income_sim = income * (1 + ${p_growth_rate} * `mult')
qui save "${gdSimTemp}/example_sim_step1.dta", replace

*# --- product -> sim ---------------------------------------------------------
qui use "${gdSimTemp}/example_sim_step1.dta", clear
qui gen double income_sim_pc = income_sim / ${p_adult_equivalence}
qui save "${gdSim}/example_sim.dta", replace

di as text "  -> ${gdSim}/example_sim.dta"
