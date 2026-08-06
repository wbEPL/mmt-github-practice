*# 01_presim.do: EXAMPLE pre-simulation stage --------------------------------
*# Template placeholder: replace the body with the real pre-simulation work
*# (raw microdata -> harmonised inputs for the simulation).
*#
*# READS  : ${gdRaw} - raw archive.

*# WRITES : ${gdPresimTemp}/example_presim_step1.dta   (intermediate, disposable)
*#          ${gdPresim}/example_presim.dta             (the stage's product)
*# ---------------------------------------------------------------------------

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

di as text "----- 01_presim -----"


*# --- read: raw only ---------------------------------------------------------
di as text "  synthetic example data (no raw archive is read)"

clear
qui set obs 100
qui gen long   hhid   = _n
qui gen double weight = 10
qui gen double income = 100 + mod(_n, 25) * 7

*# --- intermediate -> temp ---------------------------------------------------
qui save "${gdPresimTemp}/example_presim_step1.dta", replace

*# --- product -> presim ------------------------------------------------------
mml_check_global p_adult_equivalence, fail msg("Set it in inputs/parameters.csv.")

qui use "${gdPresimTemp}/example_presim_step1.dta", clear
qui gen double income_pc = income / ${p_adult_equivalence}
qui save "${gdPresim}/example_presim.dta", replace

di as text "  -> ${gdPresim}/example_presim.dta"
