*# 01c_presim_consumption.do: PERSON C — household consumption -----------------
*# Turns the long household-by-good consumption file into ONE ROW PER HOUSEHOLD:
*# spending on each of the six goods, the three groups they nest in, and the
*# household total.
*#
*# This file is OWNED BY PERSON C. Nobody else edits it.
*#
*# READS  : ${fRawHH}   exc_hbs2024_household.dta   (10,000 rows — the frame)
*#          ${fRawCons} exc_hbs2024_consumption.dta (60,000 rows = 10,000 x 6)
*# WRITES : ${gdPresimTemp}/hh_cons_wide.dta        (intermediate, disposable)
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
*# The file already carries cgroup, so the grouping can be read off the data
*# rather than typed out — but it is typed out here, once, so that the three
*# group totals are provably the six item totals and not a second, parallel sum.
*#
*# ONE TRAP: 45 rows are a deliberate ZERO. Zero is a real answer — the household
*# spent nothing on that good — and must be kept and summed. It is NOT missing,
*# and dropping those rows would silently shrink 60,000 rows to 59,955 and make
*# n_citems meaningless.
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

*# --- intermediate: long -> wide by household -> temp -------------------------
qui use "${fRawCons}", clear
isid hhid citem                            // one row per household per good

*# One column per good, zero elsewhere, then sum within the household. This is
*# `reshape wide' done with arithmetic: on 60,000 rows it is faster, and it
*# cannot rename a variable behind your back the way reshape can.
qui gen double c_cereals   = value * (citem == 1)
qui gen double c_meatfish  = value * (citem == 2)
qui gen double c_fruitveg  = value * (citem == 3)
qui gen double c_clothing  = value * (citem == 4)
qui gen double c_transport = value * (citem == 5)
qui gen double c_rentutil  = value * (citem == 6)

*# THE TRAP. `value > 0' counts the goods actually bought; the 45 deliberate
*# zeros are kept in the sums above and counted out here, which is what makes
*# n_citems worth having. `!missing()' guards the comparison, because a missing
*# value would otherwise count as greater than zero.
qui gen byte n_citems = (value > 0) & !missing(value)

qui collapse (sum) c_cereals c_meatfish c_fruitveg ///
                   c_clothing c_transport c_rentutil n_citems, by(hhid)
qui save "${gdPresimTemp}/hh_cons_wide.dta", replace

*# --- product -> presim -------------------------------------------------------
*# The household file is the frame, as in the other two pre-simulation files.
*# Here every household does have consumption, so the merge is a check rather
*# than a repair — but it is the same check, written the same way, on purpose.
qui use "${fRawHH}", clear
qui keep hhid

qui merge 1:1 hhid using "${gdPresimTemp}/hh_cons_wide.dta"
tab _merge
assert _merge == 3
qui drop _merge

qui gen double c_food    = c_cereals + c_meatfish + c_fruitveg
qui gen double c_nonfood = c_clothing + c_transport
qui gen double c_housing = c_rentutil
qui gen double c_total   = c_food + c_nonfood + c_housing

*# --- internal consistency ----------------------------------------------------
assert reldif(c_total, c_cereals + c_meatfish + c_fruitveg + ///
                       c_clothing + c_transport + c_rentutil) < 1e-9
assert c_total > 0 & !missing(c_total)
assert inrange(n_citems, 0, 6)

qui count if n_citems < 6
di as text "  households with at least one zero item: `r(N)'"

*# --- labels ------------------------------------------------------------------
label var c_cereals   "Annual consumption, cereals and staples (EXS)"
label var c_meatfish  "Annual consumption, meat, fish and dairy (EXS)"
label var c_fruitveg  "Annual consumption, fruit and vegetables (EXS)"
label var c_clothing  "Annual consumption, clothing, footwear and personal items (EXS)"
label var c_transport "Annual consumption, transport, health and education (EXS)"
label var c_rentutil  "Annual consumption, rent and utilities (EXS)"
label var c_food      "Annual consumption, food (EXS)"
label var c_nonfood   "Annual consumption, non-food (EXS)"
label var c_housing   "Annual consumption, housing (EXS)"
label var c_total     "Annual household consumption, total (EXS)"
label var n_citems    "Goods with non-zero spending (out of 6)"

qui order hhid c_total c_food c_nonfood c_housing ///
          c_cereals c_meatfish c_fruitveg c_clothing c_transport c_rentutil ///
          n_citems

*# --- the contract check ------------------------------------------------------
mml_check_vars hhid c_total c_food c_nonfood c_housing ///
    c_cereals c_meatfish c_fruitveg c_clothing c_transport c_rentutil ///
    n_citems, fail ///
    msg("This is Person C's contract. The full list is in README.md.")

isid hhid
qui compress
qui save "${gdPresim}/hh_consumption.dta", replace

di as text "  -> ${gdPresim}/hh_consumption.dta"
