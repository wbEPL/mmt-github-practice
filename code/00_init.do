*# 00_init.do: Initialize project working directories -------------------------
*#
*# Set three user-specific globals below, keyed on c(username); everything
*# else is derived from them:
*#   1. gdProject : this repo, synced through GitHub
*#   2. gdArchive : READ-ONLY raw data archive, synced through OneDrive
*#   3. gdRuns    : OPTIONAL root for run folders, e.g. a shared drive.
*#                  Unset -> runs land in ${gdProject}/runs.
*#
*# Developed by: Eduard Bukin ebukin@worldbank.org
*# Last updated: August, 2026
*# ----------------------------------------------------------------------------

*# The pipeline keeps parameters in a frame, so Stata 16 is the floor. Set here
*# as well as in 00_master.do: a stage run on its own starts from this file.
version 18

*# USER-SPECIFIC CORE PATHS ----------------------------------------------------
*# ADD YOUR OWN BLOCK BELOW. Copy the existing one, put your Windows username in
*# lower case in the `if', and point the two paths at YOUR clone of this repo and
*# YOUR synced copy of the shared data archive. Nothing else in the pipeline is
*# machine-specific, so this is the only edit a new user has to make.
*# This file is shared by everyone, so it is also the first place a merge
*# conflict shows up. Keep one block per person and leave the others alone.

global suser = lower(c(username))

if ("${suser}"=="wb484182") {
    global gdProject = "C:/Users/${suser}/Desktop/MML-Practice"

    
    
    *global gdProject = "C:/Users/${suser}/eb-local/macro-micro/mmt-github-practice"
	*global gdArchive = "C:/Users/${suser}/OneDrive - WBG/MML/MML-sharepoint/_data-repo"
    *global gdRuns    = "C:/Users/${suser}/"  // OPTIONAL: if you want runs outside the repo, uncomment and set this.
}

*# BOOTSTRAP: gdProject is the one path mml_check_dir cannot check — the
*# command lives inside it. An empty global fails this test too.
cap local ls : dir "${gdProject}" dirs "*"
if _rc {
    di as error "gdProject is not set, or does not exist: [${gdProject}]"
    di as text "Configure 'code/00_init.do' before running the code."
    exit 601
}

cd "${gdProject}"

*# CODE (git-versioned) --------------------------------------------------------
global gdCode  = "${gdProject}/code"       // pipeline .do files (flat, stage-prefixed)
global gdAdo   = "${gdCode}/ado"           // ado commands in their own subfolder

*# LOAD .ado lbraries ----------------------------------------------------------
qui do "${gdCode}/00_ado.do", nostop

*# CHECK: the read-only raw archive ---------------------------------------------
*# A warning, not an error: the archive is an external OneDrive folder and a
*# stage that needs it will say so. `globals' reports it by name when unset.
mml_check_dir gdArchive, globals ///
    msg("Set it in 'code/00_init.do' if this run reads raw data.")

*# READ-ONLY raw data archive --------------------------------------------------
*# The practice survey for this exercise: the synthetic Republic of Examplandia
*# Household Budget Survey 2024 (EXC-HBS-2024). Four linked Stata files, keyed
*# on hhid. Read-only — no stage may write here.
global gdSurvey = "EXAMPLE-COUNTRY"
global gdRaw    = "${gdArchive}/${gdSurvey}"

*# The four raw files, named once so no stage has to spell them out.
global fRawHH    = "${gdRaw}/exc_hbs2024_household.dta"
global fRawInd   = "${gdRaw}/exc_hbs2024_individual.dta"
global fRawCons  = "${gdRaw}/exc_hbs2024_consumption.dta"
global fRawInc   = "${gdRaw}/exc_hbs2024_income.dta"

*# INPUTS (parameters and small data files, git-versioned) ---------------------
global gdInputs = "${gdProject}/inputs"

*# PRODUCED DATA by the pipeline -----------------------------------------------
if ("${gdRuns}" == "") global gdRuns = "${gdProject}/runs"
global gdRun = "${gdRuns}/${suser}"

*# No trailing slashes.
global gdPresim = "${gdRun}/01-presim"
global gdPresimTemp = "${gdRun}/01-presim-temp"

global gdSim    = "${gdRun}/02-sim"
global gdSimTemp    = "${gdRun}/02-sim-temp"

global gdPostsim = "${gdRun}/03-postsim"
global gdPostsimTemp = "${gdRun}/03-postsim-temp"

*# Output tables and figures ---------------------------------------------------
global gdOut    = "${gdRun}/outputs"

*# CREATE FOLDER STRUCTURE -----------------------------------------------------
foreach dir in "${gdRuns}" "${gdRun}" "${gdInputs}" ///
               "${gdPresim}" "${gdPresimTemp}" ///
               "${gdSim}" "${gdSimTemp}" ///
               "${gdPostsim}" "${gdPostsimTemp}" ///
               "${gdOut}" {
    mml_mkdir "`dir'"
}

*# ANALYSIS PARAMETERS ---------------------------------------------------------
*# Both files are OPTIONAL. csv: one row -> one global, growth_rate -> ${p_growth_rate}.
*# do: for what a flat table cannot hold — derived values, lists, tables.
cap confirm file "${gdInputs}/parameters.csv"
if (!_rc) mml_csv_to_globals using "${gdInputs}/parameters.csv", prefix(p_)

cap confirm file "${gdInputs}/parameters.do"
if (!_rc) qui do "${gdInputs}/parameters.do"

*# INDICATOR: init is configured -----------------------------------------------
global init_success = 1
