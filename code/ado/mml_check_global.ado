*! mml_check_global 1.0.0  Eduard Bukin  ebukin@worldbank.org
*! Check that globals are set; report EVERY missing one at once, then warn or fail.
*# The companion to mml_check_dir. That one asks whether a FOLDER is there; this
*# one asks only whether a global HAS A VALUE, whatever the value means. It is
*# what guards the parameters read out of inputs/parameters.csv, which are
*# numbers, scenario names and switches, not paths.
*#
*# One verdict, NOT SET, not two: Stata cannot tell a global that was never
*# defined from one holding "" — both read back as empty — so there is nothing
*# to tell the user that would distinguish them.
*#
*# Not rclass on purpose. An rclass program's pending `return' results are
*# discarded when it exits with an error, so `fail' would leave r() stale. The
*# rclass helper at the bottom posts r() before the error is raised instead.
*#
*# VALUES NEVER REACH A COMMAND LINE. Stata rescans macro text AFTER it has been
*# substituted, so a value holding $gdRaw or `x' is evaluated on the way into any
*# `display', `if' or `substr()', and one holding a double quote breaks the parse
*# outright. Every read here is therefore an EXTENDED MACRO FUNCTION, which
*# addresses a macro BY NAME and never puts its contents on a line:
*#     `: length global'   how long the value is, without touching it
*#     `: copy global'     a byte-for-byte copy, nothing expanded
*#     `: subinstr local'  strip the blanks out of that copy, still by name
*# and the verbose line is printed by `macro list', which is Stata's own
*# verbatim dump of a macro — it shows $gdRaw, a backtick and even a {smcl}
*# directive as the plain text they are.

cap program drop mml_check_global
program define mml_check_global
    version 14
    syntax [anything(name=names id="global")] [, FAIL MSG(string) VERBose]

    if (`"`names'"' == "") {
        di as error "mml_check_global: nothing to check"
        di as text  "Usage: mml_check_global name [name ...] [, fail msg() verbose]"
        di as text  "Names are bare: write gdProject, not \$gdProject."
        error 198
    }

    *# The blanks that make a value count as empty: space, tab, non-breaking
    *# space. Built with char() and ustrunescape() because a raw tab or a raw
    *# non-breaking space typed into the source of an ado file is invisible to
    *# whoever reads it next — and a stray one here would silently change what
    *# the command calls empty.
    local BLTAB  = char(9)
    local BLNBSP = ustrunescape("\u00a0")

    local k    = 0
    local nbad = 0
    local bads ""

    *# `syntax' hands the argument back with the quotes the user typed still
    *# attached; gettoken is what splits it into names and unwraps them. So
    *# `a b' arrives as two names, but "a b" arrives as one — and is rejected.
    local rest `"`names'"'
    while (`"`rest'"' != "") {
        gettoken nm rest : rest
        local k = `k' + 1

        *# strtoname, not `confirm name': `confirm' takes a NAMELIST, so it
        *# happily accepts "my name" as two valid names. strtoname also catches
        *# the >32 character case, which it truncates, and a leading digit.
        *# Both wrapped in `cap': a token the user typed can itself be something
        *# the parser chokes on, and that is an invalid name, not a crash.
        *# The empty token — what `mml_check_global ""' hands over — is settled
        *# first and on its own, because strtoname() has nothing to say about it.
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
            cap noi di as error `"mml_check_global: [`nm'] is not a valid global name"'
            di as text "Names are bare: write gdProject, not \$gdProject."
            di as text "A name is one word, at most 32 characters, letters, digits"
            di as text "and underscores only, and does not start with a digit."
            exit 198
        }

        *# Length first, because it settles the common case on its own and costs
        *# no copy. Only when there IS something there is a copy made and the
        *# blanks stripped out of it; what is left decides the verdict.
        local vlen : length global `nm'
        if (`vlen' == 0) local blank = 1
        else {
            local v : copy global `nm'
            local v : subinstr local v " "         "", all
            local v : subinstr local v "`BLTAB'"   "", all
            local v : subinstr local v "`BLNBSP'"  "", all
            local vleft : length local v
            local blank = (`vleft' == 0)
            local v ""
        }

        local name`k' "`nm'"
        local len`k'  = `vlen'
        if (`blank') {
            local bad`k' = 1
            local nbad = `nbad' + 1
            local bads "`bads' `nm'"
        }
        else local bad`k' = 0
    }

    if (`nbad' > 0) {
        if ("`fail'" != "") ///
            di as error `"mml_check_global: `nbad' of `k' global(s) not set"'
        else ///
            di as error `"mml_check_global (warning): `nbad' of `k' global(s) not set"'
    }
    forvalues i = 1/`k' {
        if (`bad`i'' == 1) di as error "  NOT SET  `name`i''"
        else if ("`verbose'" != "") {
            *# `macro list' IS the OK line. It prints `name: value' in Stata's
            *# own format, and it prints the value VERBATIM — $gdRaw, a
            *# backtick, an embedded quote and even a {smcl} directive come out
            *# as the plain text they are. It also insists on starting its own
            *# line, so there is no marker in front of it; a global that is
            *# fine is named and shown, a global that is not says NOT SET.
            *# Two cases are shown by LENGTH instead, in the same layout, and
            *# neither loses anything the reader needs: a value too long to
            *# belong on a report line, and a name starting with an underscore,
            *# because `macro list _x' goes looking for the LOCAL x.
            if (`len`i'' > 80 | substr("`name`i''", 1, 1) == "_") ///
                di as text "`name`i'':" _col(17) "(`len`i'' characters)"
            else macro list `name`i''
        }
    }
    *# ERROR class, not text: the hint names the file the user has to edit, and
    *# text-class output does not survive a `quietly' caller. 00_init.do runs
    *# inputs/parameters.do with `qui do', so a text-class hint would be thrown
    *# away and the user would be left with a NOT SET line and nowhere to go.
    if (`nbad' > 0 & `"`msg'"' != "") di as error `"`msg'"'

    local bads = trim("`bads'")
    _mml_check_global_ret, k(`k') n(`nbad') miss("`bads'")

    *# Clear _rc: the `cap' validation above leaves a code behind on an awkward
    *# token, and in warning mode a caller quite reasonably reads _rc right
    *# after the call.
    cap local _mml_rc_reset = 0

    *# 111 "not found" is the stock code for a thing that should be there and is
    *# not. `exit', not `error': `error 111' prints a second, stock line under a
    *# report that has already named every global at fault.
    if (`nbad' > 0 & "`fail'" != "") exit 111
end

*# Posts r() from outside the caller's own return stack, so the results are
*# already in place when mml_check_global exits with 111.
cap program drop _mml_check_global_ret
program define _mml_check_global_ret, rclass
    version 14
    syntax , K(integer) N(integer) [MISS(string)]
    return local missing "`miss'"
    return scalar n_missing = `n'
    return scalar k = `k'
end
