{smcl}
{* *! version 1.0.0  August 2026}{...}
{title:Title}

{phang}
{bf:mml_clean} {hline 2} Erase every file below a folder, keeping the folders


{title:Syntax}

{p 8 17 2}
{cmd:mml_clean} {it:folder} [{cmd:,} {opt root(string)} {opt verb:ose}]

{pstd}
Quote {it:folder} if it contains spaces.


{title:Description}

{pstd}
{cmd:mml_clean} erases every file at and below {it:folder} and LEAVES THE
FOLDERS standing. The skeleton is kept on purpose: pipeline stages write into
subfolders of a cleaned folder, and removing them would make every later
{helpb save} there fail.

{pstd}
A folder that does not exist is not an error — there is nothing to clean.

{pstd}
{bf:This command deletes files without asking.} It is guarded: it refuses any
path that is not at or below {opt root()}, and the guard is re-checked on every
recursive call, not only the outer one. The default root is {cmd:${gdRun}},
the current run folder. With no root and no {cmd:${gdRun}} the command refuses
to do anything, because an unset global expands to nothing and an unguarded
call would walk the working directory instead.

{pstd}
The guard compares whole folder names, so a root of {cmd:.../out} does NOT
authorise the sibling {cmd:.../output}. {cmd:..} is refused outright in both
the path and the root, since {cmd:"${gdRun}/.."} would otherwise pass a prefix
test and climb out of the run folder. Relative and absolute forms are resolved
against the working directory before they are compared, so the same folder
written either way is accepted. On Windows the comparison ignores case.


{title:Options}

{phang}
{opt root(string)} is the folder the path must sit under. Default is
{cmd:${gdRun}}. Set it when cleaning outside a pipeline run.

{phang}
{opt verbose} lists every file as it is erased.


{title:Stored results}

{synoptset 16 tabbed}{...}
{p2col 5 16 20 2: Scalars}{p_end}
{synopt:{cmd:r(erased)}}number of files erased, including subfolders{p_end}
{p2colreset}{...}


{title:Examples}

{pstd}Empty the simulation folder of the current run:{p_end}

{phang2}{cmd:. mml_clean "${gdSim}"}{p_end}

{pstd}Clean a scratch folder outside the run, listing what goes:{p_end}

{phang2}{cmd:. mml_clean "C:/scratch/tmp", root("C:/scratch") verbose}{p_end}
{phang2}{cmd:. display r(erased)}{p_end}

{pstd}Refused, because the path is not under the root:{p_end}

{phang2}{cmd:. mml_clean "C:/Windows", root("C:/scratch")}{p_end}


{title:Also see}

{psee}
Help: {helpb erase}, {help mml_mkdir:mml_mkdir}
{p_end}


{title:Author}

{pstd}
Eduard Bukin, World Bank Group. ebukin@worldbank.org
{p_end}
