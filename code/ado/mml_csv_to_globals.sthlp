{smcl}
{* *! version 1.0.0  August 2026}{...}
{title:Title}

{phang}
{bf:mml_csv_to_globals} {hline 2} Turn a name,value csv into Stata globals


{title:Syntax}

{p 8 17 2}
{cmd:mml_csv_to_globals} {cmd:using} {it:filename}
[{cmd:,} {opt pre:fix(string)} {opt num:eric} {opt verb:ose}
{opt nooverwrite} {opt prot:ect(namelist)}]


{title:Description}

{pstd}
{cmd:mml_csv_to_globals} reads a csv file and defines one global macro per row:
the {bf:name} column gives the macro name, the {bf:value} column its contents.
A row named {it:growth_rate} with prefix {cmd:p_} becomes {cmd:${p_growth_rate}}.

{pstd}
The file must have the columns {bf:name} and {bf:value}. A {bf:label} column
(or any other column) is optional and ignored. Rows with an empty name are
skipped; a row with an empty value warns and is skipped. Leading and trailing
spaces are trimmed from both the name and the value.

{pstd}
Values are stored BYTE FOR BYTE. A value of {cmd:${gdRaw}/x.dta} or
{cmd:=1+1} is kept as typed, not expanded or evaluated.

{pstd}
The command is ALL OR NOTHING: every name is checked before any global is
defined, so a bad row at the bottom of the file cannot leave the top half
already applied.

{pstd}
The csv is read into a temporary {help frames:frame}, so whatever is in memory
is left untouched. It is read as UTF-8, and a byte-order mark (what Excel
writes as "CSV UTF-8") is handled.

{pstd}
A duplicated name warns and the last row wins. A file with a header but no
rows is not an error — it defines nothing and says so.


{title:Options}

{phang}
{opt prefix(string)} is put in front of every macro name. Use it to keep
imported parameters in their own namespace: without a prefix, a row named
{it:suser} would overwrite an unrelated global of that name.

{phang}
{opt numeric} converts values that are numbers into their numeric form and
leaves everything else as text. Detection is by trial and error: the value is
passed through {helpb real()}, and a value that comes back missing is text.
Off by default, in which case every value is stored exactly as written in the
file.

{phang}
{opt verbose} lists the globals as they are defined.

{phang}
{opt nooverwrite} keeps any global that is already set and warns that the csv
row was ignored. By default an existing global is overwritten silently: the
parameter file is meant to be the authority on what its globals hold.

{phang}
{opt protect(namelist)} are names the csv is not allowed to define. A row
matching one of them is skipped with a warning telling the user to rename it
in the file. The default is {cmd:suser}, the run identity: a csv row landing
on it would silently redirect every output path. Both the row name and the
prefixed name are checked, so a prefix cannot smuggle one through.


{title:Stored results}

{pstd}
{cmd:mml_csv_to_globals} stores the following in {cmd:r()}:

{synoptset 16 tabbed}{...}
{p2col 5 16 20 2: Scalars}{p_end}
{synopt:{cmd:r(k)}}number of globals defined{p_end}
{p2col 5 16 20 2: Macros}{p_end}
{synopt:{cmd:r(names)}}names of the globals defined{p_end}
{synopt:{cmd:r(using)}}file that was read{p_end}
{p2colreset}{...}


{title:Examples}

{pstd}A parameter file {it:inputs/parameters.csv}:{p_end}

{pmore}
{cmd:name,value,description}{break}
{cmd:growth_rate,0.05,Income growth applied in 02_sim}{break}
{cmd:scenario,high,Active scenario}

{pstd}Load it with the project prefix:{p_end}

{phang2}{cmd:. mml_csv_to_globals using "${gdInputs}/parameters.csv", prefix(p_)}{p_end}
{phang2}{cmd:. display "${p_growth_rate}"}{p_end}

{pstd}Same file, with type detection and a listing:{p_end}

{phang2}{cmd:. mml_csv_to_globals using "${gdInputs}/parameters.csv", prefix(p_) numeric verbose}{p_end}

{pstd}
{cmd:growth_rate} is stored as the number {cmd:.05} and {cmd:scenario} as the
text {cmd:high}.


{title:Author}

{pstd}
Eduard Bukin, World Bank Group. ebukin@worldbank.org
{p_end}
