# common.ps1 - Shared discovery helpers for the stata-run skill (Windows only).
# Dot-source this file: . "$PSScriptRoot\common.ps1"
#
# Provides:
#   Get-StataMcpSearchRoot     -> the IDE extension directories that are searched, in order
#   Find-StataMcpServerScript  -> path to stata_mcp_server.py inside a given extension folder
#   Find-StataMcpExtension     -> path to the best extension folder that actually ships a server
#   Find-StataInstall          -> path to newest Stata / StataNow install
#   Get-VenvPython             -> path to the extension's venv python.exe (uv-built)
#   Test-StataServer           -> $true if the MCP server answers on the given port

$ErrorActionPreference = 'Stop'

function Get-StataMcpSearchRoot {
    <#
      The IDE extension directories to search, in priority order.
      Nothing here is guaranteed to exist; callers filter for what is present.
      Order matters only as a tie-break — see Find-StataMcpExtension.
    #>
    return @(
        '.vscode\extensions',
        '.vscode-insiders\extensions',
        '.vscode-server\extensions',
        '.cursor\extensions',
        '.windsurf\extensions',
        '.positron\extensions',
        '.positron-server\extensions'
    ) | ForEach-Object { Join-Path $env:USERPROFILE $_ }
}

function Find-StataMcpServerScript {
    <#
      Return the path to stata_mcp_server.py inside an extension folder, or $null.
      Publishers put it in different places: deepecon ships src\, ntluong95 ships python\.
      The subfolder is checked first because it is cheap, then a bounded recursive search
      catches any layout we have not seen.
    #>
    param([Parameter(Mandatory)] [string] $ExtensionPath)

    foreach ($sub in @('src', 'python', '')) {
        $candidate = if ($sub) { Join-Path $ExtensionPath "$sub\stata_mcp_server.py" }
                     else      { Join-Path $ExtensionPath 'stata_mcp_server.py' }
        if (Test-Path $candidate) { return $candidate }
    }
    $found = Get-ChildItem -Path $ExtensionPath -Recurse -Filter 'stata_mcp_server.py' `
        -Depth 3 -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($found) { return $found.FullName }
    return $null
}

function Find-StataMcpExtension {
    <#
      Locate an installed extension that actually ships a Stata MCP server.

      Folder names vary by publisher AND version, so matching on a name is not enough:
        <profile>\.vscode\extensions\deepecon.stata-mcp-0.5.3
        <profile>\.positron\extensions\deepecon.stata-mcp-0.5.3
        <profile>\.positron\extensions\ntluong95.positron-stata-0.1.2-universal
      and plenty of Stata extensions (syntax highlighters) ship no server at all.

      So the test is behavioural: keep only folders that contain stata_mcp_server.py.
      Among those, prefer deepecon.stata-mcp (what this skill is written and tested
      against), then the highest version, then search-root order. Never hardcodes a
      username, a publisher, or a version.

      -Roots overrides the searched directories, which is how you point this at an
      unusual install — or test the Positron path on a VS Code machine.
    #>
    param([string[]] $Roots)

    if (-not $Roots) { $Roots = Get-StataMcpSearchRoot }
    $present = $Roots | Where-Object { Test-Path $_ }
    if (-not $present) {
        throw "No IDE extension directories found. Looked in:`n  " + ($Roots -join "`n  ")
    }

    $candidates = foreach ($root in $present) {
        $rank = [array]::IndexOf($Roots, $root)
        foreach ($dir in (Get-ChildItem -Path $root -Directory -ErrorAction SilentlyContinue)) {
            $server = Find-StataMcpServerScript -ExtensionPath $dir.FullName
            if ($server) {
                [pscustomobject]@{
                    Path         = $dir.FullName
                    Name         = $dir.Name
                    ServerScript = $server
                    RootRank     = $rank
                    IsDeepecon   = $dir.Name -like 'deepecon.stata-mcp*'
                    Version      = if ($dir.Name -match '-(\d+)\.(\d+)\.(\d+)') {
                                       [version]("{0}.{1}.{2}" -f $Matches[1], $Matches[2], $Matches[3])
                                   } else { [version]'0.0.0' }
                }
            }
        }
    }

    if (-not $candidates) {
        throw ("No Stata MCP server found. Searched for stata_mcp_server.py under:`n  " +
               ($present -join "`n  ") +
               "`nInstall a Stata MCP extension (e.g. deepecon.stata-mcp) in VS Code, Cursor, Windsurf or Positron first.")
    }

    $best = $candidates |
        Sort-Object -Property @{Expression = 'IsDeepecon'; Descending = $true},
                              @{Expression = 'Version';    Descending = $true},
                              @{Expression = 'RootRank';   Descending = $false} |
        Select-Object -First 1

    return $best.Path
}

function Find-StataInstall {
    <#
      Locate the newest Stata or StataNow install under Program Files.
      Returns the install directory (contains StataMP-64.exe etc.).
    #>
    $bases = @(${env:ProgramFiles}, ${env:ProgramFiles(x86)}) | Where-Object { $_ -and (Test-Path $_) }
    $candidates = foreach ($base in $bases) {
        Get-ChildItem -Path $base -Directory -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -match '^Stata(Now)?\d*$' }
    }
    if (-not $candidates) {
        throw "No Stata install found under Program Files (looked for Stata* / StataNow*)."
    }
    # Prefer highest trailing version number; StataNow before Stata when equal.
    $newest = $candidates | Sort-Object -Property @{
        Expression = { if ($_.Name -match '(\d+)$') { [int]$Matches[1] } else { 0 } }
    }, @{ Expression = { $_.Name -like 'StataNow*' } } -Descending | Select-Object -First 1
    return $newest.FullName
}

function Get-VenvPython {
    param([Parameter(Mandatory)] [string] $ExtensionPath)
    return (Join-Path $ExtensionPath '.venv\Scripts\python.exe')
}

function Test-StataServer {
    param(
        [string] $StataHost = 'localhost',
        [int]    $Port = 4000,
        [int]    $TimeoutSec = 3
    )
    # The server returns 404 on '/', but /openapi.json answers 200 once ready.
    try {
        $resp = Invoke-WebRequest -Uri "http://${StataHost}:${Port}/openapi.json" `
            -UseBasicParsing -TimeoutSec $TimeoutSec -ErrorAction Stop
        return $resp.StatusCode -eq 200
    } catch {
        return $false
    }
}
