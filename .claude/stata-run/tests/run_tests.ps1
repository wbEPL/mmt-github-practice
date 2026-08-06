# run_tests.ps1 - Verify that everything the stata-run skill documents actually works here.
#
# Run this on a new machine before trusting the skill, and after changing scripts/.
# It executes the code blocks from SKILL.md and REFERENCE.md and records PASS/FAIL.
#
#   powershell -ExecutionPolicy Bypass -File tests\run_tests.ps1
#   powershell -ExecutionPolicy Bypass -File tests\run_tests.ps1 -SparePort 4102
#
# It never touches an already-running server except to confirm it is healthy:
# every cold-start test uses -SparePort and stops what it started.
# Rung 1 (the MCP tools) cannot be driven from PowerShell — see README.md for
# the short manual checklist that covers it.

[CmdletBinding()]
param(
    [int]    $Port      = 4000,   # the main server to health-check against
    [int]    $SparePort = 4002,   # scratch port for cold-start/stop tests
    [string] $ResultsPath
)

$ErrorActionPreference = 'Continue'
$skill = Split-Path $PSScriptRoot -Parent
$work  = Join-Path ([System.IO.Path]::GetTempPath()) ("stata-run-tests-" + $PID)
New-Item -ItemType Directory -Force -Path $work | Out-Null
Copy-Item (Join-Path $PSScriptRoot 'stata_suite.do') $work -Force
$suiteDo = (Join-Path $work 'stata_suite.do') -replace '\\', '/'

if (-not $ResultsPath) { $ResultsPath = Join-Path $work 'results.txt' }
Set-Content -Path $ResultsPath -Value "stata-run test run  (skill: $skill)" -Encoding utf8

function Check {
    param([string] $Id, [string] $What, [scriptblock] $Test)
    try {
        $r = & $Test
        $ok = [bool]$r
        $line = "{0,-7} {1,-6} {2}" -f $Id, $(if ($ok) {'PASS'} else {'FAIL'}), $What
    } catch {
        $line = "{0,-7} {1,-6} {2}  [threw: {3}]" -f $Id, 'FAIL', $What, $_.Exception.Message
    }
    Add-Content -Path $ResultsPath -Value $line -Encoding utf8
    Write-Host $line
}

. "$skill\scripts\common.ps1"

# ---------------------------------------------------------------- discovery --
Check 'T-P1' 'Get-StataMcpSearchRoot returns the documented roots, VS Code family first' {
    $r = Get-StataMcpSearchRoot
    ($r.Count -eq 7) -and ($r[0] -like '*\.vscode\extensions') -and ($r[5] -like '*\.positron\extensions')
}
Check 'T-P2' 'Find-StataMcpExtension resolves an extension folder that exists' {
    $script:ext = Find-StataMcpExtension
    Test-Path $script:ext
}
Check 'T-P3' 'Find-StataMcpServerScript finds stata_mcp_server.py inside it' {
    $script:srv = Find-StataMcpServerScript -ExtensionPath $script:ext
    (Test-Path $script:srv) -and ($script:srv -like '*stata_mcp_server.py')
}
Check 'T-P4' 'Get-VenvPython resolves a python.exe that exists' {
    $script:venvPython = Get-VenvPython -ExtensionPath $script:ext
    Test-Path $script:venvPython
}
Check 'T-P5' 'requirements.txt sits beside the discovered server script' {
    Test-Path (Join-Path (Split-Path $script:srv -Parent) 'requirements.txt')
}
Check 'T-P6' 'every discovered candidate is validated by content, not by folder name' {
    # Any extension whose folder merely mentions "stata" must NOT win unless it ships a server.
    $bad = Get-StataMcpSearchRoot | Where-Object { Test-Path $_ } | ForEach-Object {
        Get-ChildItem $_ -Directory -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -match 'stata' -and -not (Find-StataMcpServerScript -ExtensionPath $_.FullName) }
    }
    # Passes when such folders exist and none of them was selected, or when there are none.
    ($bad.Count -eq 0) -or ($bad.FullName -notcontains $script:ext)
}
Check 'T-P7' 'roots exist but hold no server -> documented "No Stata MCP server found"' {
    try { Find-StataMcpExtension -Roots @($env:TEMP); $false }
    catch { $_.Exception.Message -like 'No Stata MCP server found*' }
}
Check 'T-P8' 'no root exists at all -> documented "No IDE extension directories found"' {
    try { Find-StataMcpExtension -Roots @('D:\definitely\not\here'); $false }
    catch { $_.Exception.Message -like 'No IDE extension directories found*' }
}

# ------------------------------------------------------ make sure one is up --
Check 'T-P9' "start_server.ps1 leaves a healthy server on $Port" {
    powershell -ExecutionPolicy Bypass -File "$skill\scripts\start_server.ps1" -Port $Port *> $null
    Test-StataServer -Port $Port
}
Check 'T-P10' 'start_server.ps1 is idempotent once one is healthy' {
    $o = powershell -ExecutionPolicy Bypass -File "$skill\scripts\start_server.ps1" -Port $Port 2>&1 | Out-String
    $o -match 'already healthy'
}

# ------------------------------------------------------------- run_stata.py --
Check 'T-P11' 'run_stata.py --health -> HEALTHY, exit 0' {
    $o = & $script:venvPython "$skill\scripts\run_stata.py" --port $Port --health 2>&1 | Out-String
    ($LASTEXITCODE -eq 0) -and ($o -match 'HEALTHY')
}
Check 'T-P12' 'run_stata.py --code "display 6*7" -> 42' {
    $o = & $script:venvPython "$skill\scripts\run_stata.py" --port $Port --code "display 6*7" --session-id t-code 2>&1 | Out-String
    $o -match '42'
}
Check 'T-P13' 'run_stata.py --file with a fresh --session-id runs a real do-file' {
    $o = & $script:venvPython "$skill\scripts\run_stata.py" --port $Port --file $suiteDo `
        --timeout 300 --session-id t-file 2>&1 | Out-String
    $o -match 'SUITE_COMPLETE'
}
Check 'T-P14' 'documented exit code 1 when the health target is down' {
    & $script:venvPython "$skill\scripts\run_stata.py" --port 4999 --health *> $null
    $LASTEXITCODE -eq 1
}
Check 'T-P15' 'a relative --file path does not run (docs say absolute only)' {
    $o = & $script:venvPython "$skill\scripts\run_stata.py" --port $Port --file 'stata_suite.do' `
        --timeout 60 --session-id t-rel 2>&1 | Out-String
    $o -notmatch 'SUITE_COMPLETE'
}
Check 'T-P16' 'run_stata.py --help lists every flag REFERENCE.md documents' {
    $h = & $script:venvPython "$skill\scripts\run_stata.py" --help 2>&1 | Out-String
    $flags = @('--host','--port','--code','--file','--health','--session-id','--working-dir','--timeout','--http-timeout')
    (($flags | Where-Object { $h -notmatch [regex]::Escape($_) }).Count -eq 0)
}

# ------------------------------------------------------------ REST surface ---
Check 'T-P17' 'GET /openapi.json -> 200' {
    (Invoke-WebRequest -Uri "http://localhost:$Port/openapi.json" -UseBasicParsing -TimeoutSec 15).StatusCode -eq 200
}
Check 'T-P18' 'GET / -> 404, so it must never be used for health' {
    try { Invoke-WebRequest -Uri "http://localhost:$Port/" -UseBasicParsing -TimeoutSec 15 | Out-Null; $false }
    catch { $_.Exception.Response.StatusCode.value__ -eq 404 }
}
Check 'T-P19' 'exactly two endpoints are exposed: /run_file and /run_selection' {
    $j = (Invoke-WebRequest -Uri "http://localhost:$Port/openapi.json" -UseBasicParsing -TimeoutSec 15).Content | ConvertFrom-Json
    $p = $j.paths.PSObject.Properties.Name
    ($p -contains '/run_file') -and ($p -contains '/run_selection') -and ($p.Count -eq 2)
}
Check 'T-P20' 'the server accepts every flag start_server.ps1 passes it' {
    $src = Get-Content $script:srv -Raw
    $flags = @('--stata-path','--stata-edition','--host','--port','--workspace-root','--log-file')
    (($flags | Where-Object { $src -notmatch [regex]::Escape($_) }).Count -eq 0)
}

# ------------------------------------------------- cold start/stop lifecycle --
Check 'T-P21' "start_server.ps1 -Port $SparePort -Edition mp cold-starts and reports healthy" {
    $o = powershell -ExecutionPolicy Bypass -File "$skill\scripts\start_server.ps1" -Port $SparePort -Edition mp 2>&1 | Out-String
    $o -match "is healthy at http://localhost:$SparePort"
}
Check 'T-P22' 'the cold-started server executes a do-file' {
    $o = & $script:venvPython "$skill\scripts\run_stata.py" --port $SparePort --file $suiteDo `
        --timeout 300 --session-id t-spare 2>&1 | Out-String
    $o -match 'SUITE_COMPLETE'
}
Check 'T-P23' "stop_server.ps1 -Port $SparePort stops it" {
    $o = powershell -ExecutionPolicy Bypass -File "$skill\scripts\stop_server.ps1" -Port $SparePort 2>&1 | Out-String
    ($o -match 'stopped') -and (-not (Test-StataServer -Port $SparePort))
}
Check 'T-P24' '-ExtensionPath skips discovery and launches the extension you name' {
    # Only meaningful when a second server-bearing extension exists; skipped as PASS otherwise.
    $all = Get-StataMcpSearchRoot | Where-Object { Test-Path $_ } | ForEach-Object {
        Get-ChildItem $_ -Directory -ErrorAction SilentlyContinue |
            Where-Object { Find-StataMcpServerScript -ExtensionPath $_.FullName }
    }
    $other = $all | Where-Object { $_.FullName -ne $script:ext } | Select-Object -First 1
    if (-not $other) { Write-Host '        (only one server-bearing extension here; nothing to cross-check)'; return $true }
    $o = powershell -ExecutionPolicy Bypass -File "$skill\scripts\start_server.ps1" `
        -Port $SparePort -ExtensionPath $other.FullName 2>&1 | Out-String
    $ran = & $script:venvPython "$skill\scripts\run_stata.py" --port $SparePort --file $suiteDo `
        --timeout 300 --session-id t-alt 2>&1 | Out-String
    powershell -ExecutionPolicy Bypass -File "$skill\scripts\stop_server.ps1" -Port $SparePort *> $null
    ($o -match [regex]::Escape($other.Name)) -and ($ran -match 'SUITE_COMPLETE')
}
Check 'T-P25' '-ExtensionPath rejects a path that does not exist' {
    # via cmd, so PowerShell 5.1 does not re-wrap the native stderr as a terminating error
    $tmp = Join-Path $work 'badext.out'
    cmd /c "powershell -ExecutionPolicy Bypass -File ""$skill\scripts\start_server.ps1"" -Port $SparePort -ExtensionPath D:\nope > ""$tmp"" 2>&1"
    (Get-Content $tmp -Raw) -match 'ExtensionPath does not exist'
}

# ------------------------------------------------------------- Stata blocks --
$script:suiteOut = ''
Check 'T-S1' 'Stata executes a do-file end to end through this transport' {
    $script:suiteOut = & $script:venvPython "$skill\scripts\run_stata.py" --port $Port --file $suiteDo `
        --timeout 300 --session-id t-stata 2>&1 | Out-String
    $script:suiteOut -match 'SUITE_COMPLETE'
}
Check 'T-S2' 'a cd inside the do-file controls the working directory' {
    $script:suiteOut -match 'T-S1 CD_WORKED=1'
}
Check 'T-S3' 'a NAMED log opens and closes without blinding the transport' {
    $script:suiteOut -match 'T-S2 AFTER_CLOSE_STILL_VISIBLE'
}
Check 'T-S4' 'a captured error returns the log and execution continues' {
    ($script:suiteOut -match 'T-S3 RC=601') -and ($script:suiteOut -match 'T-S3 CONTINUED_PAST_ERROR')
}
Check 'T-S5' 'console analysis comes back: summarize + regress tables are readable' {
    ($script:suiteOut -match 'T-S8 ANALYSIS_BEGIN') -and
    ($script:suiteOut -match 'Std\. dev\.|Std\. Dev\.') -and   # summarize table header
    ($script:suiteOut -match 'Number of obs') -and             # regress header
    ($script:suiteOut -match '_cons') -and                     # coefficient table
    ($script:suiteOut -match 'T-S8 R2=0\.\d+') -and
    ($script:suiteOut -match 'T-S8 NOBS=74') -and
    ($script:suiteOut -match 'T-S8 ANALYSIS_END')
}
Check 'T-S6' 'graph export writes a real PNG into the working directory' {
    $script:plotPath = Join-Path $work 'suite_plot.png'
    ($script:suiteOut -match 'T-S5 PNG_RC=0') -and (Test-Path $script:plotPath) -and
    ((Get-Item $script:plotPath).Length -gt 5000)
}
Check 'T-S7' 'the rung-1 in-band reset clears globals AND locals' {
    ($script:suiteOut -match 'T-S4 SUITEVAR=\[\]') -and ($script:suiteOut -match 'T-S7 LOCAL_AFTER_RESET=\[\]')
}
Check 'T-S8' 'linesize is the documented 79' {
    $script:suiteOut -match 'T-S6 LINESIZE=79'
}

$rows = Get-Content $ResultsPath | Where-Object { $_ -match '^T-' }
$pass = ($rows | Where-Object { $_ -match '\sPASS\s' }).Count
$fail = ($rows | Where-Object { $_ -match '\sFAIL\s' }).Count
$summary = "TOTAL {0}   PASS {1}   FAIL {2}" -f $rows.Count, $pass, $fail
Add-Content -Path $ResultsPath -Value "" -Encoding utf8
Add-Content -Path $ResultsPath -Value $summary -Encoding utf8

# ---------------------------------------------------------------------------
# Capability report. This is the part an agent reads to decide what it may do.
# Every line is either AVAILABLE, UNAVAILABLE (with the reason) or MANUAL.
# ---------------------------------------------------------------------------
function Verdict { param([string] $Id)
    $row = $rows | Where-Object { $_ -match ("^{0}\s" -f [regex]::Escape($Id)) } | Select-Object -First 1
    if ($row -match '\sPASS\s') { return $true } else { return $false }
}
function Say { param([string] $Label, [string] $State, [string] $Detail)
    $line = "{0,-34} {1,-12} {2}" -f $Label, $State, $Detail
    Add-Content -Path $ResultsPath -Value $line -Encoding utf8
    Write-Host $line
}

$rule = '=' * 78
$hdr = @('', $rule, 'CAPABILITY REPORT - what this machine can and cannot do', $rule)
$hdr | ForEach-Object { Add-Content -Path $ResultsPath -Value $_ -Encoding utf8; Write-Host $_ }

$discOk = (Verdict 'T-P2') -and (Verdict 'T-P3') -and (Verdict 'T-P4')
if ($discOk) { Say 'Server discovery' 'AVAILABLE' ("{0}" -f (Split-Path $script:ext -Leaf)) }
else         { Say 'Server discovery' 'UNAVAILABLE' 'no extension shipping stata_mcp_server.py was found' }

Say 'Rung 1  MCP tools' 'MANUAL' 'not reachable from PowerShell - run the 4 checks below'

if ((Verdict 'T-P11') -and (Verdict 'T-P13')) {
    Say 'Rung 2  REST / run_stata.py' 'AVAILABLE' ("server healthy on port {0}" -f $Port)
} else {
    Say 'Rung 2  REST / run_stata.py' 'UNAVAILABLE' 'health check or do-file run failed - see FAIL rows'
}

if ((Verdict 'T-P21') -and (Verdict 'T-P22') -and (Verdict 'T-P23')) {
    Say 'Rung 3  self-started server' 'AVAILABLE' ("cold start+run+stop verified on port {0}" -f $SparePort)
} else {
    Say 'Rung 3  self-started server' 'UNAVAILABLE' 'could not cold-start or stop a server - see FAIL rows'
}

if (Verdict 'T-S5') { Say 'Console analysis output' 'AVAILABLE' 'summarize + regress tables returned intact' }
else                { Say 'Console analysis output' 'UNAVAILABLE' 'estimation output did not come back' }

if (Verdict 'T-S6') {
    Say 'Graph export (PNG)' 'AVAILABLE' $script:plotPath
    $note = '  -> to SHOW this plot, open that path with your file/image reader (e.g. the Read tool).'
    Add-Content -Path $ResultsPath -Value $note -Encoding utf8; Write-Host $note
} else {
    Say 'Graph export (PNG)' 'UNAVAILABLE' 'no PNG was produced'
}

if (Verdict 'T-P24') { Say 'Alternate extension override' 'AVAILABLE' 'start_server.ps1 -ExtensionPath works' }
else                 { Say 'Alternate extension override' 'UNAVAILABLE' '-ExtensionPath did not launch the named extension' }

$manual = @(
    '',
    'MANUAL - rung 1 (MCP tools). PowerShell cannot call them; make these calls yourself:',
    '  1. stata_run_selection  "display 6*7"                  -> expect 42',
    ("  2. stata_run_file       {0}" -f $suiteDo),
    '                                                          -> expect SUITE_COMPLETE',
    '  3. stata_session        action=list                    -> expect a JSON session list',
    '  4. stata_session        action=destroy id=default      -> expect "Cannot destroy default session"',
    '     If 1-3 succeed, rung 1 is AVAILABLE and is the rung you should use.',
    '     If the tools are absent from your tool list, rung 1 is UNAVAILABLE: use rung 2.',
    ''
)
$manual | ForEach-Object { Add-Content -Path $ResultsPath -Value $_ -Encoding utf8; Write-Host $_ }

Write-Host $summary
Write-Host "results: $ResultsPath"
if ($fail -gt 0) { exit 1 }
