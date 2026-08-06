{smcl}
{* *! version 1.0.0  August 2026}{...}
{title:Title}

{phang}
{bf:mml_mkdir} {hline 2} Create a folder and every missing parent above it


{title:Syntax}

{p 8 17 2}
{cmd:mml_mkdir} {it:folder} [{cmd:,} {opt verb:ose}]

{pstd}
Quote {it:folder} if it contains spaces. Forward and back slashes are both
accepted; trailing slashes are ignored.


{title:Description}

{pstd}
{cmd:mml_mkdir} is {cmd:mkdir -p} for Stata. Stata's own {helpb mkdir} creates
ONE level and fails when the parent is missing, so
{cmd:mml_mkdir "runs/jsmith/01-presim"} fails outright if {cmd:runs/jsmith}
does not exist yet. {cmd:mml_mkdir} recurses down to the nearest existing
ancestor and builds the chain back up.

{pstd}
A folder that already exists is left alone and is not an error.

{pstd}
One folder per call. An unquoted path with spaces is still one folder, so
{cmd:mml_mkdir ${gdArchive}} works on a path like {it:OneDrive - WBG}; two
quoted folders in one call are refused.

{pstd}
UNC paths ({cmd://server/share}) are not supported — map the share to a drive
letter. If creation fails partway down a long chain, the levels already made
are left in place, as {cmd:mkdir -p} does.


{title:Options}

{phang}
{opt verbose} reports every folder as it is created or found.


{title:Stored results}

{synoptset 16 tabbed}{...}
{p2col 5 16 20 2: Scalars}{p_end}
{synopt:{cmd:r(new)}}number of folders actually created (0 if it existed){p_end}
{p2colreset}{...}


{title:Examples}

{phang2}{cmd:. mml_mkdir "${gdRun}/01-presim"}{p_end}
{phang2}{cmd:. mml_mkdir "C:/my project/runs/a/b/c", verbose}{p_end}
{phang2}{cmd:. display r(new)}{p_end}


{title:Also see}

{psee}
Help: {helpb mkdir}, {help mml_clean:mml_clean}
{p_end}


{title:Author}

{pstd}
Eduard Bukin, World Bank Group. ebukin@worldbank.org
{p_end}
