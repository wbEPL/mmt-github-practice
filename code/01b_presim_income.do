*# 01b_presim_income.do: PERSON B — household labour income --------------------
*# Turns the person-level earnings file into ONE ROW PER HOUSEHOLD: total labour
*# income, split three ways by industry, split again by main and second job, and
*# split again by formal and informal work.
*#
*# This file is OWNED BY PERSON B. Nobody else edits it.
*#
*# READS  : ${fRawHH}  exc_hbs2024_household.dta  (10,000 rows — the frame)
*#          ${fRawInc} exc_hbs2024_income.dta     (19,685 rows, one per earner)
*# WRITES : ${gdPresimTemp}/ ... .dta             (intermediate, disposable)
*#          ${gdPresim}/hh_income.dta             (THE PRODUCT — the contract)
*#
*# THE CONTRACT — 10,000 rows, one per hhid, and these variables:
*#   hhid n_earners
*#   inc_job1 inc_job2 inc_agri inc_manu inc_serv inc_formal inc_informal
*#   inc_total
*# All values are MONTHLY EXS, summed over every earner in the household.
*# 02_sim.do turns them into annual figures; do not do it here, or the total is
*# multiplied by twelve twice.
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

*# ===========================================================================
*# ***  TODO — PERSON B  ******************************************************
*# Everything between here and the contract check is yours to write.
*#
*# TWO TRAPS IN THIS FILE, both of which give a wrong answer silently. Deal with
*# them first, before you write anything else.
*#
*#   TRAP 1. income_job2 is MISSING, not zero, for the 82% of earners who have
*#   only one job. The honest reading of that missing is "earned nothing from a
*#   second job". Make that explicit ONCE, at the top — `replace income_job2 = 0
*#   if missing(income_job2)' — rather than leaving each later command to do
*#   whatever it happens to do. `collapse (sum)' would treat it as zero and give
*#   the right answer by luck; `gen total = a + b' gives MISSING for four
*#   earners in five and no warning at all.
*#
*#   TRAP 2. The earnings file only holds households where SOMEBODY WORKS —
*#   9,690 of the 10,000. The other 310 have no earner and no row. They are real
*#   households with zero labour income, and they are not a random 310: they are
*#   disproportionately the poorest. They must come out of this file with a row
*#   and a zero, not with no row and not with a missing.
*#
*# A suggested route.
*#
*#  1. SUMS BY HOUSEHOLD. Open ${fRawInc}, deal with trap 1, then build one
*#     column per split. Industry and formality describe the MAIN job, so the
*#     whole person's earnings are attributed to it — that is a decision, so
*#     write it down in a comment. `inc_agri = inc_person * (industry == 1)'
*#     and the same shape for the others. Then `collapse (sum) ..., by(hhid)'
*#     into ${gdPresimTemp}.
*#
*#  2. THE PRODUCT. Start from ${fRawHH}, keep hhid, and merge 1:1 with your
*#     temp file. That is trap 2 solved: the household file is the frame, so
*#     the 310 arrive as `_merge == 1' and you replace their income with zero.
*#     `assert _merge != 2' as well — an earner with no household would mean
*#     the key is broken.
*#
*#  3. ASSERT the two splits against the total. Use `reldif(a, b) < 1e-9' and
*#     not `==': these are doubles built by summation, and exact equality on
*#     floating point is a test that fails for no reason.
*#
*#  4. LABEL your variables. Say EXS and say monthly.
*#
*# The line below opens the frame so this file runs from the first day. Replace
*# it with your own work.
*# ===========================================================================

qui use "${fRawHH}", clear
qui keep hhid

*# ***  END OF TODO  *********************************************************

*# --- the contract check ------------------------------------------------------
*# Until you have written the body above, this is where the run stops — and the
*# list it prints is your to-do list.
mml_check_vars hhid n_earners inc_total inc_job1 inc_job2 ///
    inc_agri inc_manu inc_serv inc_formal inc_informal, fail ///
    msg("This is Person B's contract. The full list is in README.md.")

isid hhid
qui compress
qui save "${gdPresim}/hh_income.dta", replace

di as text "  -> ${gdPresim}/hh_income.dta"
