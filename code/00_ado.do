*# 00_ado.do: Setup relevant ado libraries ------------------------------------
*# Installs external ado from the net/SSC (once), then loads the project's own
*# ado from ${gdAdo} = code/ado/. Called by 00_init.do.
*#
*# Developed by: Eduard Bukin
*# Last updated: July, 2026

*# Every install is capped and only warns: no internet, a proxy, or a dead
*# GitHub URL must not stop a run that does not use the package.
*# 00_init.do runs this file quietly, and a "noisily" prefix does NOT get
*# around that (tested). Warnings are "as error", the one class that quietly
*# never suppresses.

*# External commands installed by name (once) ---------------------------------

qui cap which ineqdeco
if _rc {
    cap ssc install ineqdeco, replace
    if _rc di as error "  could not install ineqdeco (rc=" _rc ") - offline?"
}

*# Installing Stata packages from GitHub --------------------------------------

qui cap which gicurve
if _rc {
    cap net install gicurve, ///
        from("https://raw.githubusercontent.com/vavalomi/stata_tools/refs/heads/master") replace
    if _rc di as error "  could not install gicurve (rc=" _rc ") - offline?"
}

qui cap which un_pop
if _rc {
    cap net install un_pop, ///
        from("https://raw.githubusercontent.com/wbEPL/unPopAdo/main/") replace
    if _rc di as error "  could not install un_pop (rc=" _rc ") - offline?"
}

*# Supplying a project-specific ado (code/ado/) -------------------------------
*# Re-adding the same folder on every init would grow c(adopath) all session.
if ("${gdAdo}" != "" & !strpos(`"`c(adopath)'"', "${gdAdo}")) adopath ++ "${gdAdo}"

* If a library is presen but requires forced-reload ---------------------------
/*
qui cap which mfmodms_reweight
if _rc != 0 {
    local adofiles : dir "${gdAdo}" files "*.ado"
    foreach f of local adofiles {
        run "${gdAdo}/`f'"
    }
}
*/

