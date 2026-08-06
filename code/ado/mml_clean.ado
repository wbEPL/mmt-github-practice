*! mml_clean 1.1.0  Eduard Bukin  ebukin@worldbank.org
*! Erase every file at and below a folder, keeping the folder skeleton.
*# The skeleton stays because stages write into subfolders (${gdExcel} sits
*# inside ${gdOut}) and removing them would break every later save.
*#
*# GUARD: refuses any path outside root() — ${gdRun} by default. Deletion is
*# recursive and silent, and an unset global expands to nothing, so an
*# unguarded `mml_clean "${gdSim}"' after a failed init would walk the working
*# directory. The guard is re-checked on every recursive call.

cap program drop mml_clean
program define mml_clean, rclass
    version 14
    syntax anything(name=path id="folder") [, ROOT(string) VERBose]

    *# `syntax' keeps the quotes the user typed; re-assign to unwrap them.
    local path `path'
    if (`"`root'"' == "") local root "${gdRun}"
    local root `root'

    if (`"`path'"' == "") {
        di as error "mml_clean: empty folder argument — refusing."
        exit 198
    }
    if (`"`root'"' == "") {
        di as error "mml_clean: no root() and \$gdRun is not set — refusing to delete anything."
        exit 198
    }

    local path = subinstr(`"`path'"', "\", "/", .)
    local root = subinstr(`"`root'"', "\", "/", .)

    *# `..' would let a path that starts with the root climb back out of it:
    *# "${gdRun}/.." passes a prefix test but `dir' resolves it to the parent.
    if (regexm(`"`path'"', "(^|/)\.\.(/|$)") | regexm(`"`root'"', "(^|/)\.\.(/|$)")) {
        di as error `"mml_clean: [..] is not allowed in a path or root — refusing."'
        exit 198
    }

    *# Compare like with like: a relative path against an absolute root is the
    *# same folder under a different name, and the guard must not be fooled
    *# either way.
    local cwd = subinstr(`"`c(pwd)'"', "\", "/", .)
    if (!regexm(`"`path'"', "^([A-Za-z]:|/)")) local path `"`cwd'/`path'"'
    if (!regexm(`"`root'"', "^([A-Za-z]:|/)")) local root `"`cwd'/`root'"'

    while (substr(`"`path'"', -1, 1) == "/") {
        local path = substr(`"`path'"', 1, length(`"`path'"') - 1)
    }
    while (substr(`"`root'"', -1, 1) == "/") {
        local root = substr(`"`root'"', 1, length(`"`root'"') - 1)
    }

    *# Windows paths are case-insensitive, so C:/Runs and c:/runs are one
    *# folder and refusing the second would be wrong.
    if (`"`c(os)'"' == "Windows") {
        local cpath = lower(`"`path'"')
        local croot = lower(`"`root'"')
    }
    else {
        local cpath `"`path'"'
        local croot `"`root'"'
    }

    *# The trailing "/" matters: without it root "…/out" would also authorise
    *# the unrelated sibling "…/output".
    if (`"`cpath'"' != `"`croot'"' & strpos(`"`cpath'"', `"`croot'/"') != 1) {
        di as error `"mml_clean: [`path'] is outside [`root'] — refusing."'
        exit 198
    }

    cap local ls : dir `"`path'"' dirs "*"
    if _rc {
        cap confirm file `"`path'"'
        if (_rc == 0) {
            di as error `"mml_clean: [`path'] is a file, not a folder — refusing."'
            exit 198
        }
        if ("`verbose'" != "") di as text `"  absent : `path'"'
        return scalar erased = 0
        exit
    }

    local n = 0
    local files : dir `"`path'"' files "*"
    foreach f of local files {
        cap erase `"`path'/`f'"'
        if _rc {
            di as error `"  could not erase `path'/`f' (open elsewhere?)"'
        }
        else {
            local n = `n' + 1
            if ("`verbose'" != "") di as text `"  erased : `path'/`f'"'
        }
    }
    local dirs : dir `"`path'"' dirs "*"
    foreach d of local dirs {
        mml_clean `"`path'/`d'"', root(`"`root'"') `verbose'
        local n = `n' + r(erased)
    }

    return scalar erased = `n'
end
