*! mml_check_dir 1.0.0  Eduard Bukin  ebukin@worldbank.org
*! Check that folders exist; report EVERY problem at once, then warn or fail.
*# Init code needs the two failure modes told apart by name: a global that was
*# never set, and a global that is set to a folder that is not there. One is a
*# missing edit in 00_init.do, the other is a typo or an unmounted drive.
*#
*# Not rclass on purpose. An rclass program's pending `return' results are
*# discarded when it exits with an error, so `fail' would leave r() stale. The
*# rclass helper at the bottom posts r() before the error is raised instead.

cap program drop mml_check_dir
program define mml_check_dir
    version 14
    syntax [anything(name=items id="folder")] [, GLOBALs FAIL MSG(string) VERBose]

    if (`"`items'"' == "") {
        di as error "mml_check_dir: nothing to check"
        di as text  "Usage: mml_check_dir folder [folder ...] [, globals fail msg() verbose]"
        error 198
    }

    local q = char(34)
    local k    = 0
    local nbad = 0
    local bads ""

    *# `syntax' hands the argument back with the quotes the user typed still
    *# attached; gettoken is what splits it into items and unwraps them.
    local rest `"`items'"'
    while (`"`rest'"' != "") {
        gettoken item rest : rest
        local k = `k' + 1

        *# In `globals' mode the item is the NAME of a global, not a path.
        if ("`globals'" != "") local path `"${`item'}"'
        else                   local path `"`item'"'

        local path = subinstr(`"`path'"', "\", "/", .)
        while (substr(`"`path'"', -1, 1) == "/") {
            local path = substr(`"`path'"', 1, length(`"`path'"') - 1)
        }

        local why ""
        if (`"`path'"' == "") local why "NOT SET"
        else {
            *# `dir' fails on a missing folder AND on a plain file, which is
            *# what we want: a file where a folder belongs is not usable.
            cap local ls : dir `"`path'"' dirs "*"
            if _rc local why "MISSING"
        }

        if ("`globals'" != "") local shown `"`item' -> `path'"'
        else                   local shown `"`path'"'
        if (`"`why'"' == "NOT SET") {
            if ("`globals'" != "") local shown `"`item'"'
            else                   local shown "(empty)"
        }

        if (`"`why'"' == "") {
            local bad`k' = 0
            local line`k' `"OK       `shown'"'
        }
        else {
            local bad`k' = 1
            local nbad = `nbad' + 1
            local line`k' `"`why'  `shown'"'

            *# Offending ITEM, not the resolved path: that is what the caller
            *# typed and what they have to fix.
            if ("`globals'" != "") local it `"`item'"'
            else                   local it `"`path'"'
            if (strpos(`"`it'"', " ")) local it `"`q'`it'`q'"'
            local bads `"`bads' `it'"'
        }
    }

    if (`nbad' > 0) {
        if ("`fail'" != "") ///
            di as error `"mml_check_dir: `nbad' of `k' folder(s) not usable"'
        else ///
            di as error `"mml_check_dir (warning): `nbad' of `k' folder(s) not usable"'
    }
    forvalues i = 1/`k' {
        if (`bad`i'' == 1)               di as error `"  `line`i''"'
        else if ("`verbose'" != "")      di as text  `"  `line`i''"'
    }
    if (`nbad' > 0 & `"`msg'"' != "") di as text `"`msg'"'

    local bads = trim(`"`bads'"')
    _mml_check_dir_ret, k(`k') n(`nbad') miss(`"`bads'"')

    *# Clear _rc: the internal `cap ... dir' above leaves 601 behind, and in
    *# warning mode a caller quite reasonably reads _rc right after the call.
    cap local _mml_rc_reset = 0

    *# 601 "file not found" is the rc `dir' itself returns for a missing folder,
    *# and it is the only stock code that prints a sensible message here — 170
    *# renders as "internal FV error" from Stata 17 on.
    if (`nbad' > 0 & "`fail'" != "") error 601
end

*# Posts r() from outside the caller's own return stack, so the results are
*# already in place when mml_check_dir raises error 601.
cap program drop _mml_check_dir_ret
program define _mml_check_dir_ret, rclass
    version 14
    syntax , K(integer) N(integer) [MISS(string)]
    return local missing `"`miss'"'
    return scalar n_missing = `n'
    return scalar k = `k'
end
