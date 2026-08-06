{smcl}
{* *! version 1.0.0  August 2026}{...}
{title:Title}

{phang}
{bf:mml_check_vars} {hline 2} Check that the data in memory has the variables it should, reporting every missing one at once


{title:Syntax}

{p 8 21 2}
{cmd:mml_check_vars} {it:name} [{it:name} ...]
[{cmd:,} {opt fail} {opt msg(string)} {opt verb:ose}]

{pstd}
Each {it:name} is the {bf:exact} name of a variable. Abbreviations and wildcards
are rejected, not expanded: {cmd:hhi} is not {cmd:hhid} and {cmd:n_*} is not a
name at all.


{title:Description}

{pstd}
{cmd:mml_check_vars} verifies that the dataset currently in memory contains the
variables it is supposed to contain. It is meant to be run immediately before
{helpb save}, so that a stage which failed to build a promised variable is
reported by the file that failed, at the moment it failed.

{pstd}
It checks {bf:every} name and reports {bf:every} missing variable, not just the
first, so one run tells the user everything they have to fix.

{pstd}
This is the check that makes a hand-off between people work. Each pre-simulation
script promises the simulation stage a fixed list of household-level variables;
the simulation and post-simulation code is written against those names and
nothing else. Without the check, a missing {cmd:c_food} surfaces two stages later
inside a graph command, which says nothing about who was supposed to create it.

{pstd}
{bf:Exact names only.} {helpb confirm} on its own accepts {cmd:hhi} for
{cmd:hhid} and expands {cmd:n_*} into whatever happens to be in memory, which is
the opposite of what a contract check is for. Names are validated as names first,
so a wildcard is rejected before {cmd:confirm} ever sees it, and confirmed with
{cmd:exact}.

{pstd}
Only {bf:existence} is checked. The command says nothing about type, about
labels, about whether the variable is entirely missing, or about whether the
numbers in it are right.

{pstd}
Nothing is created. A variable that is missing is still missing after the check.


{title:Options}

{phang}
{opt fail} makes a missing variable an error: the report is printed and the
do-file stops with return code {bf:111} ("not found"). Without {opt fail} the
default is a {bf:warning} — the same report is printed but the command returns
normally with rc 0, and the caller decides what to do from {cmd:r(n_missing)}.

{phang}
{opt msg(string)} is an extra hint line printed after the report, e.g.
{cmd:msg("These are the variables 02_sim.do merges on. See the contract in README.md.")}.
It is printed only when something is missing, and it is printed as an
{bf:error}, so that it still reaches the user when the caller is running the
command under {helpb quietly}.

{phang}
{opt verbose} also confirms the variables that are there, one line each, with
their storage type and variable label. They are silent otherwise, so a passing
check prints nothing at all.


{title:Stored results}

{synoptset 20 tabbed}{...}
{p2col 5 20 24 2: Scalars}{p_end}
{synopt:{cmd:r(k)}}number of names checked{p_end}
{synopt:{cmd:r(n_missing)}}number of variables missing (0 if all fine){p_end}
{p2col 5 20 24 2: Macros}{p_end}
{synopt:{cmd:r(missing)}}the names of the missing variables. Empty when there is
no problem.{p_end}
{p2colreset}{...}

{pstd}
The results are stored in the warning case {bf:and} in the {opt fail} case, so
they can be read after {cmd:capture mml_check_vars ...}.


{title:Errors}

{pstd}
{cmd:mml_check_vars} stops with rc {bf:198} — before checking anything — when no
name is given at all, or when a name is not a legal Stata variable name. A name
is one word of at most 32 characters, made of letters, digits and underscores,
and does not start with a digit.

{pstd}
rc {bf:111} is reserved for the {opt fail} path, so the two cases stay apart:
198 means the {it:call} is wrong, 111 means the {it:data} is.


{title:Examples}

{pstd}Guard the product of a stage just before saving it:{p_end}

{phang2}{cmd:. mml_check_vars hhid n_members n_male n_female dep_ratio, fail ///}{p_end}
{phang2}{cmd:.     msg("See the variable contract in README.md.")}{p_end}
{phang2}{cmd:. save "${gdPresim}/hh_demographics.dta", replace}{p_end}

{pstd}Warn only, and act on the result yourself:{p_end}

{phang2}{cmd:. mml_check_vars inc_job2 inc_informal}{p_end}
{phang2}{cmd:. if (r(n_missing) > 0) di as text "not built yet: " r(missing)}{p_end}

{pstd}Confirm what a file actually delivered, with types and labels:{p_end}

{phang2}{cmd:. use "${gdPresim}/hh_income.dta", clear}{p_end}
{phang2}{cmd:. mml_check_vars hhid inc_total inc_job1 inc_job2, verbose}{p_end}


{title:Also see}

{psee}
Help: {help mml_check_global:mml_check_global}, {help mml_check_dir:mml_check_dir},
{helpb confirm}
{p_end}


{title:Author}

{pstd}
Eduard Bukin, World Bank Group. ebukin@worldbank.org
{p_end}
