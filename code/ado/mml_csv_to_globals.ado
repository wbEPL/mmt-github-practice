*! mml_csv_to_globals 1.1.0  Eduard Bukin  ebukin@worldbank.org
*! Read a name,value csv and define one global per row.
*# The csv is read in a temporary FRAME, so the data in memory survives.

cap program drop mml_csv_to_globals
program define mml_csv_to_globals, rclass
    version 16
    syntax using/ [, PREfix(string) NUMeric VERBose ///
                     noOVERWRITE PROTect(string)]

    *# Globals that a csv must never define. ${suser} is the run identity —
    *# a row that lands on it silently redirects every output path.
    if (`"`protect'"' == "") local protect "suser"

    cap confirm file `"`using'"'
    if _rc {
        di as error `"mml_csv_to_globals: file not found: `using'"'
        exit 601
    }

    tempname fr
    frame create `fr'
    frame `fr' {
        *# encoding(utf8): without it accented characters come back
        *# double-encoded (café -> cafÃ©).
        cap qui import delimited using `"`using'"', ///
            varnames(1) stringcols(_all) encoding(utf8) clear
        if _rc {
            di as error `"mml_csv_to_globals: cannot read `using' as a csv"'
            di as text  "Is it a folder, empty, or not a delimited file?"
            exit 610
        }

        *# Excel writes a byte-order mark that lands inside the first variable
        *# name, so `name' arrives as something like `ï»¿name'.
        qui ds
        local first : word 1 of `r(varlist)'
        if ("`first'" != "name" & ustrregexm("`first'", "name$")) {
            qui rename `first' name
        }

        *# name and value are required; every other column is ignored.
        foreach v in name value {
            cap confirm variable `v'
            if _rc local missvars "`missvars' `v'"
        }
        if ("`missvars'" != "") {
            di as error `"mml_csv_to_globals: no column(s):`missvars'"'
            di as text  "Required columns: name, value. Optional: label."
            di as text  "Is the first row a header naming the columns?"
            di as text  `"File: `using'"'
            exit 111
        }
        if (_N == 0) {
            di as text "note: `using' has a header but no rows — no globals defined."
            return local names ""
            return local using `"`using'"'
            return scalar k = 0
            exit
        }

        *# PASS 1 — validate every name before defining anything, so a bad row
        *# at the bottom cannot leave half the file already applied.
        local names ""
        forvalues i = 1/`=_N' {
            local nm = strtrim(name[`i'])
            if ("`nm'" == "") continue
            *# strtoname, not `confirm name': `confirm' takes a NAMELIST, so it
            *# happily accepts "my name" as two valid names and the global then
            *# gets defined under the first word only. strtoname also catches
            *# the >32 character case, which it truncates.
            local full "`prefix'`nm'"
            if (`: word count `full'' != 1 | "`full'" != strtoname("`full'")) {
                di as error `"mml_csv_to_globals: row `i': [`full'] is not a valid global name"'
                if (`"`prefix'"' != "") di as text `"  (prefix is [`prefix'])"'
                di as text  "Names must be one word, <=32 characters, letters/digits/_ only."
                di as text  `"File: `using'"'
                exit 198
            }
            if (`: list posof "`nm'" in protect' > 0 | ///
                `: list posof "`full'" in protect' > 0) {
                di as error `"warning: row `i': [`nm'] is a reserved name and will be skipped."'
                di as text  `"  Rename it in `using' — these names are not allowed: `protect'"'
                continue
            }
            if (`: list posof "`full'" in names' > 0) {
                di as text `"warning: `full' appears more than once — last row wins."'
            }
            else local names "`names' `full'"
        }

        *# PASS 2 — define.
        local defined ""
        forvalues i = 1/`=_N' {
            local nm = strtrim(name[`i'])
            local vl = strtrim(value[`i'])
            if ("`nm'" == "") continue
            if (`: list posof "`nm'" in protect' > 0 | ///
                `: list posof "`prefix'`nm'" in protect' > 0) continue

            *# Overwriting is the default: a parameter file is meant to be the
            *# authority on what its globals hold.
            if ("`overwrite'" == "nooverwrite" & `"${`prefix'`nm'}"' != "") {
                di as text `"warning: `prefix'`nm' already set — kept, csv row ignored."'
                continue
            }

            if ("`vl'" == "") {
                di as text `"warning: row `i' (`prefix'`nm') has an empty value — skipped."'
                continue
            }

            *# Type by trial and error: real() returns missing for anything
            *# that is not a number, so those rows stay text.
            *#   - the round-trip test keeps values whose digits %18.0g
            *#     cannot hold (long ids lose precision otherwise)
            *#   - a leading zero means a CODE (007, 00123), not a number
            *# A SCALAR, not a local: `local x = <expr>' rounds the number to
            *# ~12 digits on its way into the macro, which would make the
            *# round-trip test below pass on values it has already damaged.
            if ("`numeric'" != "") {
                tempname num
                scalar `num' = real(`"`vl'"')
                if (`num' < . & !regexm("`vl'", "^[+-]?0[0-9]")) {
                    local as_num = strofreal(`num', "%18.0g")
                    if (real("`as_num'") == `num') local vl "`as_num'"
                }
            }

            *# `: copy local' assigns the text BYTE FOR BYTE. Plain
            *# `global x `vl'' would let the macro expander eat $foo and
            *# `bar', and `global x =1+1' would evaluate it.
            cap global `prefix'`nm' : copy local vl
            if _rc {
                di as error `"mml_csv_to_globals: row `i': cannot define global [`prefix'`nm']"'
                di as text  `"File: `using'"'
                exit _rc
            }
            local defined "`defined' `prefix'`nm'"
        }
    }
    frame drop `fr'

    local defined : list uniq defined
    if ("`verbose'" != "") {
        if ("`defined'" == "") di as text "  (no globals defined)"
        foreach g of local defined {
            di as text "  `g' = " as result `"${`g'}"'
        }
    }

    return local names   "`defined'"
    return local using   `"`using'"'
    return scalar k = `: word count `defined''
end
