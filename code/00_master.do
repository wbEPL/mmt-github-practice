*# 00_master.do: TODO: PROJECT NAME ---------
*# TODO: PROJECT DESCRIPTION
*#
*#
*# TODO: Authors maintainers Emails
*# TODO: Last updated
*# SETUP ----------------------------------------------------------------------
clear all
macro drop _all
version 19

if ("${init_success}" != "1") {
    foreach f in "code/00_init.do" "00_init.do" "../code/00_init.do" {
        cap confirm file "`f'"
        if (!_rc & "${init_success}" != "1") do "`f'"
    }
}

if ("${init_success}" != "1") {
    di as error "00_init.do did not run or did not complete."
    di as text  "Run this from the project root or from code/, not by full path"
    di as text  "from an unrelated folder."
    exit 601
}

*# PRE-SIM --------------------------------------------------------------------
*# Clean presim and presim temp folders
foreach dir in "${gdPresim}" "${gdPresimTemp}" {
    mml_clean "`dir'"
}

*# ===========================================================================
*# ***  THE PRE-SIM BLOCK — SHARED. ALL THREE OF YOU EDIT THIS.  ************
*#
*# Add ONE line for your own file, in file-name order:
*#
*#     do "${gdCode}/01a_presim_demographics.do"   // Person A
*#     do "${gdCode}/01b_presim_income.do"         // Person B
*#     do "${gdCode}/01c_presim_consumption.do"    // Person C
*#
*# The three files are independent — each reads the raw archive and writes its
*# own product — so the order does not matter to the code. Keep it alphabetical
*# anyway, so everyone's diff lands in a predictable place and the conflict is
*# easy to read.
*#
*# When this block conflicts, KEEP ALL THREE LINES.
*#
*# ***  TODO — add your line below  *****************************************
*# ===========================================================================

*# ===========================================================================
*# ***  END OF THE PRE-SIM BLOCK  *******************************************
*# ===========================================================================


*# SIMULATION -----------------------------------------------------------------
*# Clean sim and sim temp folders
foreach dir in "${gdSim}" "${gdSimTemp}" {
    mml_clean "`dir'"
}
do "${gdCode}/02_sim.do"           // Merge the three pre-sim tables



*# POST-SIMULATION + OUTPUT ---------------------------------------------------
*# Clean post-sim and post-sim temp folders
foreach dir in "${gdPostsim}" "${gdPostsimTemp}" "${gdOut}" {
    mml_clean "`dir'"
}
do "${gdCode}/03_postsim.do"       // Indicators, two tables and seven figures

di as text _n "===== run complete: outputs in ${gdOut} ====="
