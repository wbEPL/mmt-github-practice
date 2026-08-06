{smcl}
{* *! version 1.0.0  August 2026}{...}
{title:Title}

{phang}
{bf:mml_check_global} {hline 2} Check that globals are set, reporting every missing one at once


{title:Syntax}

{p 8 21 2}
{cmd:mml_check_global} {it:name} [{it:name} ...]
[{cmd:,} {opt fail} {opt msg(string)} {opt verb:ose}]

{pstd}
Each {it:name} is the {bf:name} of a global, written bare — {cmd:growth_rate},
not {cmd:${growth_rate}}. Names are separated by spaces; a quoted
{cmd:"two words"} is one illegal name, not two legal ones.


{title:Description}

{pstd}
{cmd:mml_check_global} verifies that the globals a do-file is about to use
actually hold something, so a parameter that never made it out of
{cmd:inputs/parameters.csv} is named immediately instead of surfacing later as
a silently empty {cmd:if} condition or a file saved under the wrong name.

{pstd}
It checks {bf:every} name and reports {bf:every} missing global, not just the
first, so one run tells the user everything they have to fix.

{pstd}
A global counts as {bf:NOT SET} when it was never defined, or holds nothing but
spaces, tabs and non-breaking spaces. Those are not told apart: Stata reads an
undefined global and an empty one back the same way, so there is no second
verdict to give. A value of {cmd:0} is a value and is fine.

{pstd}
The command asks only whether there {it:is} a value. It does not care what the
value means. Use {help mml_check_dir:mml_check_dir} when the value is supposed
to be a folder that has to exist.

{pstd}
{bf:Values are never evaluated.} A global holding {cmd:$gdRaw/x.dta}, a
backtick, an apostrophe, a double quote, a leading {cmd:=}, a percent sign or
twenty thousand characters is read as raw text and printed as raw text. Nothing
is expanded, executed or changed — the globals come out exactly as they went in.

{pstd}
That guarantee is not incidental. Stata rescans macro text after it has been
substituted, so putting a value on a command line is what evaluates it. Every
read here is instead an {help macro:extended macro function} —
{cmd:: length global}, {cmd:: copy global}, {cmd:: subinstr local} — which
addresses a macro by {bf:name} and never puts its contents on a line, and the
value is displayed by {helpb macro:macro list}, Stata's own verbatim dump. The
command is plain Stata throughout: no Mata, no frames.

{pstd}
Nothing is defined. A global that is missing is still missing after the check.


{title:Options}

{phang}
{opt fail} makes a missing global an error: the report is printed and the
do-file stops with return code {bf:111} ("not found"). Without {opt fail} the
default is a {bf:warning} — the same report is printed but the command returns
normally with rc 0, and the caller decides what to do from {cmd:r(n_missing)}.

{phang}
{opt msg(string)} is an extra hint line printed after the report, e.g.
{cmd:msg("Set it in inputs/parameters.csv.")}. It is printed only when
something is missing. Like the report itself it is printed as an {bf:error}, so
that it still reaches the user when the caller is running the command under
{helpb quietly} — which is exactly the case that needs it, since
{cmd:code/00_init.do} runs {cmd:inputs/parameters.do} with {cmd:qui do}.

{phang}
{opt verbose} also confirms the globals that are set, one line each, showing
the value. They are silent otherwise. The line is written by
{helpb macro:macro list}, so it reads {cmd:name: value} in Stata's own format
and the value is shown verbatim. Two are shown as {cmd:(n characters)} instead:
a value longer than 80 characters, which does not belong on a report line, and
a global whose name starts with an underscore, because {cmd:macro list _x}
would go looking for the local {cmd:x}.


{title:Stored results}

{synoptset 20 tabbed}{...}
{p2col 5 20 24 2: Scalars}{p_end}
{synopt:{cmd:r(k)}}number of names checked{p_end}
{synopt:{cmd:r(n_missing)}}number of globals not set (0 if all fine){p_end}
{p2col 5 20 24 2: Macros}{p_end}
{synopt:{cmd:r(missing)}}the names of the globals that are not set. Empty when
there is no problem.{p_end}
{p2colreset}{...}

{pstd}
The results are stored in the warning case {bf:and} in the {opt fail} case, so
they can be read after {cmd:capture mml_check_global ...}.

{pstd}
Duplicated names are checked, counted and reported once each: {cmd:r(k)} counts
names given, not distinct ones.


{title:Errors}

{pstd}
{cmd:mml_check_global} stops with rc {bf:198} — before checking anything — when
no name is given at all, or when a name is not a legal Stata macro name. A name
is one word of at most 32 characters, made of letters, digits and underscores,
and does not start with a digit. This is what catches {cmd:$growth_rate} typed
by mistake: the dollar-brace form is expanded by Stata before the command ever
sees it, and what arrives is the value, not the name.

{pstd}
rc {bf:111} is reserved for the {opt fail} path, so the two cases stay apart:
198 means the {it:call} is wrong, 111 means the {it:globals} are.


{title:Examples}

{pstd}Guard the parameters after loading them, and stop if any is missing:{p_end}

{phang2}{cmd:. mml_csv_to_globals using "${gdInputs}/parameters.csv", prefix(p_)}{p_end}
{phang2}{cmd:. mml_check_global p_growth_rate p_scenario, fail msg("Set them in inputs/parameters.csv.")}{p_end}

{pstd}Warn only, and act on the result yourself:{p_end}

{phang2}{cmd:. mml_check_global p_seed p_reps}{p_end}
{phang2}{cmd:. if (r(n_missing) > 0) di as text "using defaults for: " r(missing)}{p_end}

{pstd}Confirm what was loaded:{p_end}

{phang2}{cmd:. mml_check_global p_growth_rate p_scenario, verbose}{p_end}


{title:Also see}

{psee}
Help: {help mml_check_dir:mml_check_dir}, {help mml_csv_to_globals:mml_csv_to_globals},
{helpb macro}
{p_end}


{title:Author}

{pstd}
Eduard Bukin, World Bank Group. ebukin@worldbank.org
{p_end}
