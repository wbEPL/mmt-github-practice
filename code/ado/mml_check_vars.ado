*! mml_check_vars 1.0.0  Eduard Bukin  ebukin@worldbank.org
*! Check that the data in memory has the variables it is supposed to have;
*! report EVERY missing one at once, then warn or fail.
*# The third member of the family. mml_check_dir asks whether a FOLDER is there,
*# mml_check_global whether a GLOBAL has a value, this one whether a VARIABLE is
*# in the dataset currently in memory.
*#
*# What it is for: a pipeline stage promises the next stage a fixed list of
*# variable names. Checked at the point of `save', a broken promise is reported
*# by the file that broke it, naming every variable at fault. Left unchecked, it
*# surfaces two stages later as "variable c_food not found" inside a graph
*# command, which says nothing about who was supposed to create it.
*#
*# EXACT names, no abbreviation and no wildcards. `confirm variable' on its own
*# accepts `hhi' for `hhid' and expands `n_*' to whatever happens to be there,
*# which is the opposite of what a contract check is for. Names are validated as
*# names first (so `n_*' is rejected outright) and confirmed with `exact'.
*#
*# Not rclass on purpose, for the same reason as mml_check_global: an rclass
*# program's pending return results are discarded when it exits with an error,
*# so `fail' would leave r() stale. The rclass helper at the bottom posts r()
*# before the error is raised instead.

cap program drop mml_check_vars
program define mml_check_vars
    version 14
    syntax [anything(name=names id="variable")] [, FAIL MSG(string) VERBose]

    if (`"`names'"' == "") {
        di as error "mml_check_vars: nothing to check"
        di as text  "Usage: mml_check_vars name [name ...] [, fail msg() verbose]"
        di as text  "Names are exact: no abbreviations, no wildcards."
        error 198
    }

    local k    = 0
    local nbad = 0
    local bads ""

    *# `syntax' hands the argument back with whatever quotes the user typed still
    *# attached; gettoken splits it into names and unwraps them. So `a b' arrives
    *# as two names and "a b" arrives as one — and is rejected below.
    local rest `"`names'"'
    while (`"`rest'"' != "") {
        gettoken nm rest : rest
        local k = `k' + 1

        *# strtoname first, exactly as in mml_check_global: it settles the empty
        *# token, the >32 character name, the leading digit, and — the reason it
        *# matters here — anything holding a wildcard, so `n_*' never reaches
        *# `confirm' to be expanded into a list of whatever is in memory.
        local ok = 1
        if (`"`nm'"' == "") local ok = 0
        else {
            cap local wc : word count `"`nm'"'
            if _rc local wc = -1
            cap local sn = strtoname(`"`nm'"')
            if _rc local sn ""
            if (`wc' != 1 | `"`nm'"' != `"`sn'"') local ok = 0
        }
        if (!`ok') {
            cap noi di as error `"mml_check_vars: [`nm'] is not a valid variable name"'
            di as text "A name is one word, at most 32 characters, letters, digits"
            di as text "and underscores only, and does not start with a digit."
            di as text "Wildcards and abbreviations are not accepted."
            exit 198
        }

        cap confirm variable `nm', exact
        local missing`k' = (_rc != 0)

        local name`k' "`nm'"
        if (`missing`k'') {
            local nbad = `nbad' + 1
            local bads "`bads' `nm'"
        }
    }

    if (`nbad' > 0) {
        if ("`fail'" != "") ///
            di as error `"mml_check_vars: `nbad' of `k' variable(s) missing from the data in memory"'
        else ///
            di as error `"mml_check_vars (warning): `nbad' of `k' variable(s) missing from the data in memory"'
    }
    forvalues i = 1/`k' {
        if (`missing`i'' == 1) di as error "  MISSING  `name`i''"
        else if ("`verbose'" != "") {
            *# Type and variable label, so a verbose run doubles as the codebook
            *# of what the contract actually delivered.
            local ty : type `name`i''
            local vl : variable label `name`i''
            di as text "  ok       `name`i''" _col(38) "`ty'" _col(48) `"`vl'"'
        }
    }

    *# ERROR class, not text: the hint names the file the user has to edit, and
    *# text-class output does not survive a `quietly' caller.
    if (`nbad' > 0 & `"`msg'"' != "") di as error `"`msg'"'

    local bads = trim("`bads'")
    _mml_check_vars_ret, k(`k') n(`nbad') miss("`bads'")

    *# Clear _rc: the `cap' calls above leave a code behind, and in warning mode
    *# a caller quite reasonably reads _rc right after the call.
    cap local _mml_rc_reset = 0

    *# 111 "not found" is the stock code for a thing that should be there and is
    *# not — the same code mml_check_global uses. `exit', not `error': `error 111'
    *# prints a second, stock line under a report that has already named every
    *# variable at fault.
    if (`nbad' > 0 & "`fail'" != "") exit 111
end

*# Posts r() from outside the caller's own return stack, so the results are
*# already in place when mml_check_vars exits with 111.
cap program drop _mml_check_vars_ret
program define _mml_check_vars_ret, rclass
    version 14
    syntax , K(integer) N(integer) [MISS(string)]
    return local missing "`miss'"
    return scalar n_missing = `n'
    return scalar k = `k'
end
