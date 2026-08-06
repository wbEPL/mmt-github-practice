*# 01a_presim_demographics.do: PERSON A — household demography ----------------
*# Turns the person-level roster into ONE ROW PER HOUSEHOLD: how many people
*# live there, how many are men and women, how they split across five age bands,
*# and how many dependants each working-age adult supports.
*#
*# This file is OWNED BY PERSON A. Nobody else edits it.
*#
*# READS  : ${fRawHH}  exc_hbs2024_household.dta   (10,000 rows, one per household)
*#          ${fRawInd} exc_hbs2024_individual.dta  (44,950 rows, one per person)
*# WRITES : ${gdPresimTemp}/hh_counts.dta          (intermediate, disposable)
*#          ${gdPresimTemp}/hh_heads.dta           (intermediate, disposable)
*#          ${gdPresim}/hh_demographics.dta        (THE PRODUCT — the contract)
*#
*# THE CONTRACT — 10,000 rows, one per hhid, and these variables:
*#   hhid region urban stratum psu hhweight interview_month hhsize
*#   n_members n_male n_female
*#   n_age_0_14 n_age_15_24 n_age_25_44 n_age_45_64 n_age_65p
*#   n_working_age n_dependents dep_ratio n_head
*#   head_age head_male head_educ
*# 02_sim.do and 03_postsim.do are written against these names and nothing else.
*# The check at the bottom of this file is what enforces it.
*#
*# This file also carries the SURVEY DESIGN variables (region, urban, stratum,
*# psu, hhweight) for the whole pipeline. 02_sim may only read ${gdPresim}, so
*# if they do not come through here they never reach the outputs at all.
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

*# --- intermediate: the head of each household -> temp ------------------------
*# Done separately from the counts because it is a SELECTION (one row per
*# household) and not an aggregation, and mixing the two into one collapse is
*# how head_age silently becomes the household mean age.
qui use "${fRawInd}", clear
qui keep if head == 1
isid hhid                                  // exactly one head per household
qui keep hhid age male educ
qui rename (age male educ) (head_age head_male head_educ)
qui save "${gdPresimTemp}/hh_heads.dta", replace

*# --- intermediate: counts by household -> temp -------------------------------
*# One indicator per person, then sum within the household. The bands are
*# 0-14 / 15-24 / 25-44 / 45-64 / 65+, so every person falls in exactly one and
*# the five counts add back up to n_members. `inrange' is closed on both ends,
*# so 14 is in the first band and 15 opens the second.
qui use "${fRawInd}", clear

qui gen byte n_members   = 1
qui gen byte n_male      = (male == 1)
qui gen byte n_female    = (male == 0)

qui gen byte n_age_0_14  = inrange(age,  0, 14)
qui gen byte n_age_15_24 = inrange(age, 15, 24)
qui gen byte n_age_25_44 = inrange(age, 25, 44)
qui gen byte n_age_45_64 = inrange(age, 45, 64)
*# Not `age >= 65' on its own: a missing age is larger than every number in
*# Stata, so it would land in the top band. Age has no missing values in this
*# survey, but the habit is what keeps that true when the survey changes.
qui gen byte n_age_65p   = (age >= 65) & !missing(age)

qui gen byte n_head      = (head == 1)

qui collapse (sum) n_members n_male n_female ///
                   n_age_0_14 n_age_15_24 n_age_25_44 n_age_45_64 n_age_65p ///
                   n_head, by(hhid)
qui save "${gdPresimTemp}/hh_counts.dta", replace

*# --- product -> presim -------------------------------------------------------
*# The household file is the FRAME: it decides which households exist. Starting
*# from it, rather than from the roster, is what guarantees 10,000 rows.
qui use "${fRawHH}", clear
qui keep hhid region urban stratum psu hhsize hhweight interview_month

qui merge 1:1 hhid using "${gdPresimTemp}/hh_counts.dta"
tab _merge
assert _merge == 3
qui drop _merge

qui merge 1:1 hhid using "${gdPresimTemp}/hh_heads.dta"
tab _merge
assert _merge == 3
qui drop _merge

*# Working age is 15-64: the three middle bands. Dependants are everyone else.
qui gen byte n_working_age = n_age_15_24 + n_age_25_44 + n_age_45_64
qui gen byte n_dependents  = n_age_0_14 + n_age_65p

*# Left MISSING, not zero, when there is no working-age adult: a household of
*# two pensioners supports itself on no earned income at all, and calling that
*# a dependency ratio of zero would say the exact opposite of what is true.
qui gen double dep_ratio = n_dependents / n_working_age if n_working_age > 0

*# --- internal consistency ----------------------------------------------------
*# The sums that must hold whatever the data does. If one of these fails, the
*# counting is wrong, and it is better to hear it here than to see a strange bar
*# in a figure three stages later.
assert n_male + n_female == n_members
assert n_age_0_14 + n_age_15_24 + n_age_25_44 + n_age_45_64 + n_age_65p == n_members
assert n_working_age + n_dependents == n_members
assert n_head == 1

*# n_members is the roster count, hhsize is what the household reported. They
*# agree in this survey; a warning rather than an assert, because in a real one
*# they often do not, and that is a finding, not a bug in this file.
qui count if n_members != hhsize
if (r(N) > 0) di as error "  warning: n_members != hhsize in `r(N)' household(s)"

*# --- labels ------------------------------------------------------------------
label var n_members    "Household members (roster count)"
label var n_male       "Male members"
label var n_female     "Female members"
label var n_age_0_14   "Members aged 0-14"
label var n_age_15_24  "Members aged 15-24"
label var n_age_25_44  "Members aged 25-44"
label var n_age_45_64  "Members aged 45-64"
label var n_age_65p    "Members aged 65 and over"
label var n_working_age "Members of working age (15-64)"
label var n_dependents "Dependants (under 15 or 65 and over)"
label var dep_ratio    "Dependency ratio (dependants per working-age member)"
label var n_head       "Household heads (must be 1)"
label var head_age     "Age of the household head"
label var head_male    "Head is male"
label var head_educ    "Education level of the head"

qui order hhid region urban stratum psu hhweight interview_month hhsize ///
          n_members n_male n_female ///
          n_age_0_14 n_age_15_24 n_age_25_44 n_age_45_64 n_age_65p ///
          n_working_age n_dependents dep_ratio n_head ///
          head_age head_male head_educ

*# --- the contract check ------------------------------------------------------
*# Every name 02_sim.do and 03_postsim.do expect. Run BEFORE the save, so a file
*# that does not honour the contract is never written at all.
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
