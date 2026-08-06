*! mml_mkdir 1.1.0  Eduard Bukin  ebukin@worldbank.org
*! Create a folder and every missing parent above it (mkdir -p).
*# Stata's `mkdir` makes ONE level and errors if the parent is missing, so
*# walk the path from the top and create what is not there yet.

cap program drop mml_mkdir
program define mml_mkdir, rclass
    version 14
    syntax anything(name=path id="folder") [, VERBose]

    *# `mml_mkdir "a" "b"' is two folders and cannot be honoured. An UNQUOTED
    *# path with spaces is one folder — and is what `mml_mkdir ${gdArchive}'
    *# expands to on a OneDrive path — so only quoted multiples are rejected.
    *# Counted with length(), not `: word count': a folder called "it's here"
    *# is an unbalanced quote to the macro parser.
    local nq = length(`"`path'"') - length(subinstr(`"`path'"', char(34), "", .))
    if (`nq' > 2) {
        di as error "mml_mkdir: takes exactly one folder."
        exit 198
    }

    *# `syntax' hands the argument back with the quotes the user typed still
    *# attached; re-assigning it unquoted is what unwraps "a folder/with spaces".
    local path `path'
    local path = strtrim(`"`path'"')
    local path = subinstr(`"`path'"', "\", "/", .)
    while (substr(`"`path'"', -1, 1) == "/") {
        local path = substr(`"`path'"', 1, length(`"`path'"') - 1)
    }
    if (`"`path'"' == "") {
        di as error "mml_mkdir: empty folder name"
        exit 198
    }
    if (substr(`"`path'"', 1, 2) == "//") {
        di as error "mml_mkdir: UNC paths (//server/share) are not supported."
        di as text  "Map the share to a drive letter first."
        exit 198
    }

    local want `"`path'"'
    cap local ls : dir `"`path'"' dirs "*"
    if (_rc == 0) {
        if ("`verbose'" != "") di as text `"  exists : `path'"'
        return scalar new = 0
        exit
    }

    *# Iteratively, not recursively: one program call per level would hit
    *# Stata's 64-deep nesting limit on a long path.
    *# Hold the root — a drive letter or a leading "/" — aside. It always
    *# exists and must never be handed to mkdir.
    local pre ""
    local rest = `"`path'"'
    if (regexm(`"`path'"', "^[A-Za-z]:")) {
        local pre = substr(`"`path'"', 1, 2) + "/"
        local rest = substr(`"`path'"', 3, .)
    }
    else if (substr(`"`path'"', 1, 1) == "/") {
        local pre "/"
        local rest = substr(`"`path'"', 2, .)
    }

    *# Split with strpos/substr, not gettoken: a folder called "it's here"
    *# is an unbalanced quote to the macro parser.
    local n = 0
    local sofar ""
    local lastok ""
    while (`"`rest'"' != "") {
        local pos = strpos(`"`rest'"', "/")
        if (`pos' == 0) {
            local piece = `"`rest'"'
            local rest ""
        }
        else {
            local piece = substr(`"`rest'"', 1, `pos' - 1)
            local rest  = substr(`"`rest'"', `pos' + 1, .)
        }
        if (`"`piece'"' == "") continue
        if (`"`sofar'"' == "") local sofar = `"`pre'`piece'"'
        else                   local sofar = `"`sofar'/`piece'"'

        cap local ls : dir `"`sofar'"' dirs "*"
        if (_rc == 0) {
            local lastok `"`sofar'"'
            continue
        }
        *# Report only the deepest ancestor that was already there, not every
        *# level of C:/Users/... above it.
        if ("`verbose'" != "" & `n' == 0 & `"`lastok'"' != "") {
            di as text `"  exists : `lastok'"'
        }
        cap confirm file `"`sofar'"'
        if (_rc == 0) {
            di as error `"mml_mkdir: cannot create"'
            di as error `"  `want'"'
            di as error `"  [`sofar'] exists but is a file, not a folder."'
            exit 693
        }
        cap mkdir `"`sofar'"'
        cap local ls : dir `"`sofar'"' dirs "*"
        if _rc {
            di as error `"mml_mkdir: could not create"'
            di as error `"  `want'"'
            di as error `"  failed at [`sofar']"'
            di as text  "Check the drive exists, is writable, and the name is legal."
            exit 693
        }
        local n = `n' + 1
        if ("`verbose'" != "") di as text `"  created: `sofar'"'
    }

    return scalar new = `n'
end
