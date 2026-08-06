*# 01c_presim_consumption.do: PERSON C — household consumption -----------------
*# Turns the long household-by-good consumption file into ONE ROW PER HOUSEHOLD:
*# spending on each of the six goods, the three groups they nest in, and the
*# household total.
*#
*# This file is OWNED BY PERSON C. Nobody else edits it.
*#
*# READS  : ${fRawHH}   exc_hbs2024_household.dta   (10,000 rows — the frame)
*#          ${fRawCons} exc_hbs2024_consumption.dta (60,000 rows = 10,000 x 6)
*# WRITES : ${gdPresimTemp}/ ... .dta               (intermediate, disposable)
*#          ${gdPresim}/hh_consumption.dta          (THE PRODUCT — the contract)
*#
*# THE CONTRACT — 10,000 rows, one per hhid, and these variables:
*#   hhid
*#   c_cereals c_meatfish c_fruitveg c_clothing c_transport c_rentutil
*#   c_food c_nonfood c_housing c_total n_citems
*# All values are ANNUAL EXS.
*#
*# The six goods nest inside the three groups, so both readings of the data work:
*#   food     = 1 Cereals and staples + 2 Meat, fish and dairy + 3 Fruit and vegetables
*#   non-food = 4 Clothing, footwear and personal items + 5 Transport, health and education
*#   housing  = 6 Rent (actual or imputed) and utilities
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

di as text "----- 01c_presim_consumption (Person C) -----"

*# --- read: raw only ---------------------------------------------------------
foreach f in "${fRawHH}" "${fRawCons}" {
    cap confirm file "`f'"
    if _rc {
        di as error "01c_presim_consumption: raw file not found"
        di as error "  `f'"
        di as text  "Check gdArchive in code/00_init.do and that the folder is synced."
        exit 601
    }
}

*# ===========================================================================
*# ***  TODO — PERSON C  ******************************************************
*# Everything between here and the contract check is yours to write.
*#
*# ONE TRAP: 45 rows are a deliberate ZERO. Zero is a real answer — the
*# household spent nothing on that good — and it must be kept and summed. It is
*# NOT a missing value. Dropping those rows silently shrinks 60,000 rows to
*# 59,955 and makes n_citems meaningless.
*#
*# A suggested route.
*#
*#  1. LONG TO WIDE. Open ${fRawCons}. `isid hhid citem' first: it is a
*#     balanced file, one row per household per good, and it is worth proving
*#     that before you rely on it.
*#
*#     One column per good, zero elsewhere — `c_cereals = value * (citem == 1)'
*#     and so on — then `collapse (sum) ..., by(hhid)'. This is `reshape wide'
*#     done with arithmetic; on 60,000 rows it is faster and it cannot rename a
*#     variable behind your back the way reshape can. `reshape' is a perfectly
*#     good answer too if you prefer it.
*#
*#  2. n_citems counts the goods actually bought: `(value > 0) & !missing(value)'
*#     summed within the household. The `!missing()' guard matters because a
*#     missing value would otherwise count as greater than zero.
*#
*#  3. THE PRODUCT. Start from ${fRawHH}, keep hhid, merge 1:1 with your temp
*#     file, `tab _merge' / `assert _merge == 3' / `drop _merge'. Every
*#     household does have consumption, so here the merge is a check rather
*#     than a repair — write it anyway, the same way as the other two files.
*#
*#  4. BUILD THE THREE GROUPS from the six items, then c_total from the groups.
*#     Then assert that c_total also equals the six items added up, so the two
*#     routes to the same number are provably the same number.
*#
*#  5. LABEL your variables. Say EXS and say annual.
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
mml_check_vars hhid c_total c_food c_nonfood c_housing ///
    c_cereals c_meatfish c_fruitveg c_clothing c_transport c_rentutil ///
    n_citems, fail ///
    msg("This is Person C's contract. The full list is in README.md.")

isid hhid
qui compress
qui save "${gdPresim}/hh_consumption.dta", replace

di as text "  -> ${gdPresim}/hh_consumption.dta"
