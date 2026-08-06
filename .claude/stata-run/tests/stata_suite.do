* stata_suite.do - Stata-side checks for the stata-run skill.
*
* Self-locating and path-independent: the server runs a .do file with Stata's
* working directory set to the file's own folder, so c(pwd) IS this folder.
* That is itself one of the behaviours documented in SKILL.md, so relying on it
* here doubles as a test of it.
*
* Run it through any rung. Every line that matters is prefixed T-S<n> so the
* PowerShell harness (and a human) can grep the result.

local here = c(pwd)

* T-S0  the working directory is this file's own folder
di "T-S0 PWD_TAIL=" substr("`here'", -12, .)

* T-S6  linesize, which the docs quote as 79
di "T-S6 LINESIZE=" c(linesize)

* T-S1  a cd inside the do-file controls the working directory
capture mkdir "`here'/suite_sub"
cd "`here'/suite_sub"
local moved = c(pwd)
di "T-S1 CD_WORKED=" (substr("`moved'", -9, .) == "suite_sub")
cd "`here'"

* T-S2  a NAMED log opens and closes without blinding the transport
cap log close mylog
log using "`here'/suite_named.log", replace text name(mylog)
di "T-S2 INSIDE_NAMED_LOG"
log close mylog
di "T-S2 AFTER_CLOSE_STILL_VISIBLE"

* T-S3  cap noi keeps the log and lets execution continue past the error
cap noi sysuse nosuchdataset
di "T-S3 RC=" _rc
di "T-S3 CONTINUED_PAST_ERROR"

*# ---------------------------------------------------------------------------
*# T-S8  a real analysis: does substantive console output actually come back?
*#       Estimation tables are the thing you will spend the most time reading,
*#       and they are wide, so this checks the transport survives them.
*# ---------------------------------------------------------------------------
sysuse auto, clear
di "T-S8 ANALYSIS_BEGIN"
summarize price mpg weight
regress price mpg weight
di "T-S8 R2=" string(e(r2), "%9.4f")
di "T-S8 NOBS=" e(N)
di "T-S8 ANALYSIS_END"

*# ---------------------------------------------------------------------------
*# T-S5  a real plot: graphs exist only if the code exports them, and they land
*#       in the working directory. The harness prints the path so an agent can
*#       open the PNG and actually look at it.
*# ---------------------------------------------------------------------------
capture erase "`here'/suite_plot.png"
quietly scatter price mpg, ///
    title("stata-run self-test") ///
    subtitle("1978 automobile data") ///
    ytitle("Price (USD)") xtitle("Mileage (mpg)")
graph export "suite_plot.png", replace width(1200)
capture confirm file "`here'/suite_plot.png"
di "T-S5 PNG_RC=" _rc

* T-S4  the rung-1 in-band reset clears globals ...
* T-S7  ... and locals too, which is why it belongs at the START of a do-file.
*       Both run last here precisely because they destroy the locals above.
global SUITEVAR "should-be-wiped"
clear all
macro drop _all
di "T-S4 SUITEVAR=[$SUITEVAR]"
di "T-S7 LOCAL_AFTER_RESET=[`here']"

di "SUITE_COMPLETE"
