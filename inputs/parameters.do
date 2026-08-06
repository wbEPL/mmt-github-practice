*# parameters.do: EXAMPLE analysis input — the CODE form ----------------------
*#
*# The SECOND of the two shapes an analysis input can take. Both live in
*# inputs/, both are committed to git, and both are loaded by 00_init.do:
*#
*#   inputs/parameters.csv   flat name,value,description -> globals ${p_<name>}
*#                           Use it for plain scalars. Editable by anyone,
*#                           diffs in git read as one line per assumption.
*#
*#   inputs/parameters.do    THIS file. Use it when a parameter needs CODE:
*#                             - it is DERIVED from another parameter
*#                             - it is a LIST rather than a scalar
*#                             - it is a TABLE (scenario x value), which a flat
*#                               name,value file cannot express at all
*#
*# Rule of thumb: if you would have to write the same number twice, or compute
*# it in a stage, it belongs here. What must NOT live here is DATA — that is
*# ${gdRaw}, read-only and outside git.
*#
*# Executed by 00_init.do right after parameters.csv, so ${p_growth_rate} is
*# already set and can be built on.
*# ----------------------------------------------------------------------------

*# 1. STRUCTURED AND DERIVED GLOBALS -------------------------------------------
global p_base_year = 2024
global p_scenarios = "low base high"   // the menu of scenarios in the table
global p_scenario  = "high"            // the ACTIVE scenario for this run

*# Derived from the CSV value. Computed once, here, rather than in a stage:
*# 03_postsim prints it in the figure subtitle, and a second copy of "100 *"
*# somewhere else is how a plot and its table start disagreeing.
*# The csv is optional, so say what is missing: "100 * ${p_growth_rate}" with an
*# empty macro is "invalid syntax" and names nothing.
mml_check_global p_growth_rate, fail ///
    msg("It is a row of inputs/parameters.csv. Restore the row, or set it here.")
global p_growth_pct = 100 * ${p_growth_rate}

*# 2. A PARAMETER TABLE --------------------------------------------------------
*# scenario x multiplier is the shape a name,value file cannot hold. Kept in a
*# FRAME rather than a .dta so that no generated binary lands in git and no
*# stage has to reload it from disk. Frames survive the `use`/`clear` that
*# stages run, but not `clear all` — which is exactly when init re-runs anyway.
clear
input str8 scenario double multiplier str24 label
"low"  0.5 "Low growth"
"base" 1.0 "Baseline growth"
"high" 2.0 "High growth"
end

cap frame drop params
frame put scenario multiplier label, into(params)
clear

*# The active scenario must exist in the table: a typo in ${p_scenario} would
*# otherwise reach 02_sim as an empty multiplier and silently simulate nothing.
frame params {
    qui count if scenario == "${p_scenario}"
    if (r(N) != 1) {
        di as error "p_scenario = [${p_scenario}] is not a row of the parameter table."
        di as text  "Known scenarios: ${p_scenarios}. See inputs/parameters.do."
        error 459
    }
}
