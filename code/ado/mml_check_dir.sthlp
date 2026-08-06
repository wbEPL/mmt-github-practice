{smcl}
{* *! version 1.0.0  August 2026}{...}
{title:Title}

{phang}
{bf:mml_check_dir} {hline 2} Check that folders exist, reporting every problem at once


{title:Syntax}

{p 8 17 2}
{cmd:mml_check_dir} {it:item} [{it:item} ...]
[{cmd:,} {opt global:s} {opt fail} {opt msg(string)} {opt verb:ose}]

{pstd}
By default each {it:item} is a folder path. Quote it if it contains spaces.
Forward and back slashes are both accepted; trailing slashes are ignored.
With {opt globals}, each {it:item} is instead the {bf:name} of a global — write
{cmd:gdProject}, not {cmd:${gdProject}}.


{title:Description}

{pstd}
{cmd:mml_check_dir} verifies that folders are there before a pipeline starts
writing into them, so a typo in {cmd:code/00_init.do} fails immediately and by
name instead of surfacing later as a confusing failure to save an output.

{pstd}
It checks {bf:every} item and reports {bf:every} problem, not just the first, so
one run tells the user everything they have to fix.

{pstd}
Two problems are told apart, because they need different fixes:

{p2colset 9 24 26 2}{...}
{p2col:{bf:NOT SET}}the global is empty or was never defined — an edit is
missing from {cmd:00_init.do}{p_end}
{p2col:{bf:MISSING}}the path is set but there is no folder there — a typo, or a
drive that is not mounted{p_end}
{p2colreset}{...}

{pstd}
A path that points at a plain {bf:file} is reported as MISSING: a file where a
folder belongs is not usable either.

{pstd}
Nothing is created. Use {help mml_mkdir:mml_mkdir} for that.


{title:Options}

{phang}
{opt globals} treats each item as the name of a global and looks up its value.
This is what lets the command name the offending global rather than an empty
path.

{phang}
{opt fail} makes a problem an error: the message is printed and the do-file
stops with return code {bf:601}. Without {opt fail} the default is a
{bf:warning} — the same message is printed but the command returns normally
with rc 0, and the caller decides what to do from {cmd:r(n_missing)}.

{phang}
{opt msg(string)} is an extra hint line printed after the problem list, e.g.
{cmd:msg("Configure 'code/00_init.do' before running the code.")}. It is
printed only when there is a problem.

{phang}
{opt verbose} also confirms the folders that are fine, one line each. They are
silent otherwise.


{title:Stored results}

{synoptset 20 tabbed}{...}
{p2col 5 20 24 2: Scalars}{p_end}
{synopt:{cmd:r(k)}}number of items checked{p_end}
{synopt:{cmd:r(n_missing)}}number of items with a problem (0 if all fine){p_end}
{p2col 5 20 24 2: Macros}{p_end}
{synopt:{cmd:r(missing)}}the offending items — global names with {opt globals},
otherwise the normalised paths. Entries containing spaces are quoted. Empty
when there is no problem.{p_end}
{p2colreset}{...}

{pstd}
The results are stored in the warning case {bf:and} in the {opt fail} case, so
they can be read after {cmd:capture mml_check_dir ...}.

{pstd}
Duplicated items are checked, counted and reported once each: {cmd:r(k)} counts
items given, not distinct ones.

{pstd}
An item that is an empty string is counted in {cmd:r(n_missing)} and shown as
{cmd:NOT SET (empty)}, but it contributes nothing to {cmd:r(missing)} — there is
no name to report.


{title:Examples}

{pstd}Guard an init file — both failure modes, one call:{p_end}

{phang2}{cmd:. mml_check_dir gdProject gdArchive, globals fail msg("Configure 'code/00_init.do' before running the code.")}{p_end}

{pstd}Warn only, and act on the result yourself:{p_end}

{phang2}{cmd:. mml_check_dir "${gdRaw}" "${gdInputs}"}{p_end}
{phang2}{cmd:. if (r(n_missing) > 0) di as text "skipping stage: " r(missing)}{p_end}

{pstd}Confirm what was found:{p_end}

{phang2}{cmd:. mml_check_dir "C:/my project/runs" "${gdOut}", verbose}{p_end}


{title:Also see}

{psee}
Help: {help mml_mkdir:mml_mkdir}, {help mml_clean:mml_clean}, {helpb dir}
{p_end}


{title:Author}

{pstd}
Eduard Bukin, World Bank Group. ebukin@worldbank.org
{p_end}
