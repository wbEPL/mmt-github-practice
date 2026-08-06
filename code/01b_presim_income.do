*# 01b_presim_income.do: PERSON B — household labour income --------------------
*# Turns the person-level earnings file into ONE ROW PER HOUSEHOLD: total labour
*# income, split three ways by industry, split again by main and second job, and
*# split again by formal and informal work.
*#
*# This file is OWNED BY PERSON B. Nobody else edits it.
*#
*# READS  : ${fRawHH}  exc_hbs2024_household.dta  (10,000 rows — the frame)
*#          ${fRawInc} exc_hbs2024_income.dta     (19,685 rows, one per earner)
*# WRITES : ${gdPresimTemp}/hh_income_sums.dta    (intermediate, disposable)
*#          ${gdPresim}/hh_income.dta             (THE PRODUCT — the contract)
*#
*# THE CONTRACT — 10,000 rows, one per hhid, and these variables:
*#   hhid n_earners
*#   inc_job1 inc_job2 inc_agri inc_manu inc_serv inc_formal inc_informal
*#   inc_total
*# All values are MONTHLY EXS, summed over every earner in the household.
*# 02_sim.do turns them into annual figures; do not do it here, or the total is
*# multiplied by twelve twice.
*#
*# TWO TRAPS IN THIS FILE, both of which give a wrong answer silently:
*#   1. income_job2 is MISSING for the 82% of earners with only one job. Summing
*#      it as-is drops those people's main job too, because Stata's `collapse
*#      (sum)' is fine but `gen total = a + b' with a missing b gives missing.
*#   2. The income file only holds households where SOMEBODY WORKS — 9,690 of
*#      the 10,000. The other 310 have no earner and no row. They must come out
*#      of this file with zero income, not with no row and not with missing.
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

di as text "----- 01b_presim_income (Person B) -----"

*# --- read: raw only ---------------------------------------------------------
foreach f in "${fRawHH}" "${fRawInc}" {
    cap confirm file "`f'"
    if _rc {
        di as error "01b_presim_income: raw file not found"
        di as error "  `f'"
        di as text  "Check gdArchive in code/00_init.do and that the folder is synced."
        exit 601
    }
}

*# --- intermediate: sums by household -> temp ---------------------------------
qui use "${fRawInc}", clear
isid hhid pid

*# TRAP 1. "No second job" is recorded as missing, and the honest reading of
*# that missing is zero earnings from a second job. Made explicit here, once,
*# rather than left to whatever each later command happens to do with a missing.
qui replace income_job2 = 0 if missing(income_job2)

qui gen double inc_job1   = income_job1
qui gen double inc_job2   = income_job2
qui gen double inc_person = inc_job1 + inc_job2

*# Industry and formality describe the MAIN job, so the whole person's earnings
*# are attributed to it. That is a decision, not a fact — it is written down
*# here so the reader of the outputs can see what was assumed.
qui gen double inc_agri     = inc_person * (industry == 1)
qui gen double inc_manu     = inc_person * (industry == 2)
qui gen double inc_serv     = inc_person * (industry == 3)
qui gen double inc_formal   = inc_person * (formal   == 1)
qui gen double inc_informal = inc_person * (formal   == 0)

qui gen byte   n_earners    = 1

qui collapse (sum) n_earners inc_job1 inc_job2 ///
                   inc_agri inc_manu inc_serv inc_formal inc_informal, by(hhid)
qui save "${gdPresimTemp}/hh_income_sums.dta", replace

*# --- product -> presim -------------------------------------------------------
*# TRAP 2. Start from the household file, not from the earnings file: the
*# household file is the FRAME and decides which households exist. The 310
*# households with nobody in work are real households with zero labour income,
*# and dropping them would quietly delete the poorest tail of the distribution.
qui use "${fRawHH}", clear
qui keep hhid

qui merge 1:1 hhid using "${gdPresimTemp}/hh_income_sums.dta"
tab _merge
assert _merge != 2                         // an earner with no household would be a broken key
qui count if _merge == 1
di as text "  households with no earner: `r(N)' (income set to zero)"

foreach v in n_earners inc_job1 inc_job2 ///
             inc_agri inc_manu inc_serv inc_formal inc_informal {
    qui replace `v' = 0 if _merge == 1
}
qui drop _merge

qui gen double inc_total = inc_job1 + inc_job2

*# --- internal consistency ----------------------------------------------------
*# The two splits are of the SAME total, so both must add back up to it.
*# `reldif' rather than `==': these are doubles built by summation, and exact
*# equality on floating point is a test that fails for no reason.
assert reldif(inc_total, inc_agri + inc_manu + inc_serv)   < 1e-9
assert reldif(inc_total, inc_formal + inc_informal)        < 1e-9
assert inc_total >= 0 & !missing(inc_total)
assert (inc_total == 0) == (n_earners == 0)

*# --- labels ------------------------------------------------------------------
label var n_earners    "Earners in the household"
label var inc_job1     "Monthly household income, main jobs (EXS)"
label var inc_job2     "Monthly household income, second jobs (EXS)"
label var inc_agri     "Monthly household income, agriculture (EXS)"
label var inc_manu     "Monthly household income, manufacturing (EXS)"
label var inc_serv     "Monthly household income, services (EXS)"
label var inc_formal   "Monthly household income, formal jobs (EXS)"
label var inc_informal "Monthly household income, informal jobs (EXS)"
label var inc_total    "Monthly household labour income, total (EXS)"

qui order hhid n_earners inc_total inc_job1 inc_job2 ///
          inc_agri inc_manu inc_serv inc_formal inc_informal

*# --- the contract check ------------------------------------------------------
mml_check_vars hhid n_earners inc_total inc_job1 inc_job2 ///
    inc_agri inc_manu inc_serv inc_formal inc_informal, fail ///
    msg("This is Person B's contract. The full list is in README.md.")

isid hhid
qui compress
qui save "${gdPresim}/hh_income.dta", replace

di as text "  -> ${gdPresim}/hh_income.dta"
