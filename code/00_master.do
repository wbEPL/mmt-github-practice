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

*# PRE-SIM (fan-out per prep; runs once per distinct $prep) -------------------
*# Clean presim and presim temp folders
foreach dir in "${gdPresim}" "${gdPresimTemp}" {
    mml_clean "`dir'"
}
do "${gdCode}/01_presim.do"        // Example presimulaiton script


*# SIMULATION -----------------------------------------------------------------
*# Clean sim and sim temp folders
foreach dir in "${gdSim}" "${gdSimTemp}" {
    mml_clean "`dir'"
}
do "${gdCode}/02_sim.do"           // Example simulation script



*# POST-SIMULATION + OUTPUT ---------------------------------------------------
*# Clean post-sim and post-sim temp folders
foreach dir in "${gdPostsim}" "${gdPostsimTemp}" "${gdOut}" {
    mml_clean "`dir'"
}
do "${gdCode}/03_postsim.do"       // Example post-simulation and output script
