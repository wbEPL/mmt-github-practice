*# 01a_presim_demographics.do: PERSON A — household demography ----------------
*# Turns the person-level roster into ONE ROW PER HOUSEHOLD: how many people
*# live there, how many are men and women, how they split across five age bands,
*# and how many dependants each working-age adult supports.
*#
*# This file is OWNED BY PERSON A. Nobody else edits it.
*#
*# READS  : ${fRawHH}  exc_hbs2024_household.dta   (10,000 rows, one per household)
*#          ${fRawInd} exc_hbs2024_individual.dta  (44,950 rows, one per person)
*# WRITES : ${gdPresimTemp}/ ... .dta              (intermediates, disposable)
*#          ${gdPresim}/hh_demographics.dta        (THE PRODUCT — the contract)
*#
*# THE CONTRACT — 10,000 rows, one per hhid, and these variables:
*#   hhid region urban stratum psu hhweight interview_month hhsize
*#   n_members n_male n_female
*#   n_age_0_14 n_age_15_24 n_age_25_44 n_age_45_64 n_age_65p
*#   n_working_age n_dependents dep_ratio n_head
*#   head_age head_male head_educ
*# 02_sim.do and 03_postsim.do are written against these names and nothing else.
*# The check at the bottom of this file is what enforces it. README.md explains
*# what each one means.
*#
*# This file also carries the SURVEY DESIGN variables (region, urban, stratum,
*# psu, hhweight) for the whole pipeline. 02_sim may only read ${gdPresim}, so
*# if they do not come through here they never reach the outputs at all.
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

di as text "----- 01a_presim_demographics (Person A) -----"

*# --- read: raw only ---------------------------------------------------------
*# Fail loud and name the file: an unsynced OneDrive folder is the usual cause,
*# and "file not found" on its own does not say which file or why.
foreach f in "${fRawHH}" "${fRawInd}" {
    cap confirm file "`f'"
    if _rc {
        di as error "01a_presim_demographics: raw file not found"
        di as error "  `f'"
        di as text  "Check gdArchive in code/00_init.do and that the folder is synced."
        exit 601
    }
}

*# ===========================================================================
*# ***  TODO — PERSON A  ******************************************************
*# Everything between here and the contract check is yours to write.
*#
*# A suggested route. You do not have to follow it, but the product has to
*# match the contract above whichever route you take.
*#
*#  1. HEAD CHARACTERISTICS. Open ${fRawInd}, keep the rows where head == 1,
*#     keep hhid age male educ, rename them head_age head_male head_educ, and
*#     park the result in ${gdPresimTemp}. Do this SEPARATELY from step 2:
*#     picking one row per household is a selection, not an aggregation, and
*#     folding it into a collapse turns head_age into the household mean age.
*#
*#  2. COUNTS. Open ${fRawInd} again. Make one 0/1 indicator per person for
*#     each thing you want counted — a member, a man, a woman, and one per age
*#     band — then `collapse (sum) ..., by(hhid)'. The bands are
*#     0-14 / 15-24 / 25-44 / 45-64 / 65+, closed on both ends, so every person
*#     falls in exactly one and the five counts add back up to n_members.
*#     `inrange(age, 15, 24)' is the readable way to write a band.
*#
*#     THE TRAP: in Stata a MISSING VALUE IS LARGER THAN EVERY NUMBER, so
*#     `age >= 65' puts every missing age in the top band. Write
*#     `(age >= 65) & !missing(age)'. Age is complete in this survey, which is
*#     exactly why the habit is worth having before it is not.
*#
*#  3. THE PRODUCT. Start from ${fRawHH} — it is the FRAME and decides which
*#     households exist, which is what guarantees 10,000 rows. Keep the design
*#     variables, merge 1:1 on hhid with each of your two temp files, and
*#     `tab _merge' / `assert _merge == 3' / `drop _merge' each time.
*#
*#  4. DERIVE n_working_age (the three middle bands), n_dependents (the other
*#     two) and dep_ratio. Leave dep_ratio MISSING, not zero, when there is no
*#     working-age member: a household of two pensioners supports itself on no
*#     earned income at all, and a ratio of zero says the opposite of that.
*#
*#  5. ASSERT what must be true — n_male + n_female == n_members, the five
*#     bands summing to n_members, n_head == 1 — and LABEL your variables.
*#
*# The line below opens the frame so this file runs from the first day. Replace
*# it with your own work.
*# ===========================================================================

qui use "${fRawHH}", clear
qui keep hhid

*# ***  END OF TODO  *********************************************************

*# --- the contract check ------------------------------------------------------
*# Every name 02_sim.do and 03_postsim.do expect. Run BEFORE the save, so a file
*# that does not honour the contract is never written at all. Until you have
*# written the body above, this is where the run stops — and the list it prints
*# is your to-do list.
mml_check_vars hhid region urban stratum psu hhweight interview_month hhsize ///
    n_members n_male n_female ///
    n_age_0_14 n_age_15_24 n_age_25_44 n_age_45_64 n_age_65p ///
    n_working_age n_dependents dep_ratio n_head ///
    head_age head_male head_educ, fail ///
    msg("This is Person A's contract. The full list is in README.md.")

isid hhid
qui compress
qui save "${gdPresim}/hh_demographics.dta", replace

di as text "  -> ${gdPresim}/hh_demographics.dta"
