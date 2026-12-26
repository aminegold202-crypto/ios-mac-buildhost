$ErrorActionPreference = "Continue"
$ProgressPreference = "SilentlyContinue"
function Say { param([string]$m) Write-Host "MATRIX $m" }
$exe = "C:\npm\prefix\node_modules\@opencode\cli\bin\opencode.exe"
if (-not (Test-Path -LiteralPath $exe)) { $exe = (Get-ChildItem "C:\npm\prefix" -Recurse -Filter "opencode.exe" -ErrorAction SilentlyContinue | Select-Object -First 1).FullName }
Say "whoami=$env:USERNAME exe=$exe"
try { Say ("ip=" + (Invoke-RestMethod -Uri 'https://api.ipify.org?format=json' -TimeoutSec 20).ip) } catch {}
Say ("version=" + (& $exe --version 2>&1 | Select-Object -First 1))

$profileCfg = Join-Path $env:USERPROFILE ".config\opencode"
$profileAgents = Join-Path $profileCfg "AGENTS.md"
$profileSkills = Join-Path $profileCfg "skills"
$cfgPath = Join-Path $profileCfg "opencode.json"
$work = "C:\agent-kit"
$empty = "C:\ProgramData\opencode\canary"
New-Item -ItemType Directory -Force -Path $empty | Out-Null

# Save original states
$origAgents = Join-Path $env:TEMP "matrix-orig-AGENTS.md"
$origCfg = Join-Path $env:TEMP "matrix-orig-opencode.json"
$origSkills = Join-Path $env:TEMP "matrix-orig-skills"
if (Test-Path -LiteralPath $profileAgents) { Copy-Item -LiteralPath $profileAgents -Destination $origAgents -Force }
if (Test-Path -LiteralPath $cfgPath) { Copy-Item -LiteralPath $cfgPath -Destination $origCfg -Force }
if (Test-Path -LiteralPath $origSkills) { Remove-Item -Recurse -Force -LiteralPath $origSkills -ErrorAction SilentlyContinue }
if (Test-Path -LiteralPath $profileSkills) { Copy-Item -Recurse -LiteralPath $profileSkills -Destination $origSkills -Force }

function Set-FullProfile {
  if (Test-Path -LiteralPath $origAgents) { Copy-Item -LiteralPath $origAgents -Destination $profileAgents -Force }
  if (Test-Path -LiteralPath $origCfg) { Copy-Item -LiteralPath $origCfg -Destination $cfgPath -Force }
  if (Test-Path -LiteralPath $origSkills) {
    if (Test-Path -LiteralPath $profileSkills) { Remove-Item -Recurse -Force -LiteralPath $profileSkills -ErrorAction SilentlyContinue }
    Copy-Item -Recurse -LiteralPath $origSkills -Destination $profileSkills -Force
  }
}
function Remove-ProfileAgents { if (Test-Path -LiteralPath $profileAgents) { Remove-Item -Force -LiteralPath $profileAgents } }
function Remove-ProfileSkills { if (Test-Path -LiteralPath $profileSkills) { Remove-Item -Recurse -Force -LiteralPath $profileSkills -ErrorAction SilentlyContinue } }
function Remove-InstrEntry {
  $doc = Get-Content -Raw -LiteralPath $cfgPath | ConvertFrom-Json -AsHashtable
  $doc.Remove("instructions")
  [IO.File]::WriteAllText($cfgPath, ($doc | ConvertTo-Json -Depth 100), (New-Object System.Text.UTF8Encoding($false)))
}

function Run-Test {
  param([string]$Tag, [string]$Dir, [string]$Model = "opencode/deepseek-v4.1-flash-free#high", [int]$TimeoutSec = 45)
  $out = Join-Path $env:TEMP "matrix-$Tag.out"
  $err = Join-Path $env:TEMP "matrix-$Tag.err"
  Remove-Item $out, $err -Force -ErrorAction SilentlyContinue
  $sw = [Diagnostics.Stopwatch]::StartNew()
  $p = Start-Process -FilePath $exe -ArgumentList @("run","--standalone","--model",$Model,"Reply with exactly: MATRIX_OK") -WorkingDirectory $Dir -NoNewWindow -PassThru -RedirectStandardOutput $out -RedirectStandardError $err
  $done = $p.WaitForExit($TimeoutSec * 1000)
  if (-not $done) { try { $p.Kill($true) } catch {} }
  $sec = [math]::Round($sw.Elapsed.TotalSeconds,1)
  $ot = "";
  if (Test-Path -LiteralPath $out) { $ot = (((Get-Content -Raw -LiteralPath $out -ErrorAction SilentlyContinue) -replace '\x1b\[[0-9;]*[A-Za-z]','') -replace '\s+',' ').Trim() }
  $et = "";
  if (Test-Path -LiteralPath $err) { $et = (((Get-Content -Raw -LiteralPath $err -ErrorAction SilentlyContinue) -replace '\x1b\[[0-9;]*[A-Za-z]','') -replace '\s+',' ').Trim() }
  $ok = ($ot -match 'MATRIX_OK') -and ($et -notmatch 'Free usage limit|free-limit|429')
  if ($ot.Length -gt 180) { $ot = $ot.Substring(0,180) }
  if ($et.Length -gt 260) { $et = $et.Substring(0,260) }
  Say "$Tag dir=$Dir model=$Model done=$done sec=$sec PASS=$ok OUT=[$ot] ERR=[$et]"
}

$emptyOnly = "C:\diag-empty-only"
New-Item -ItemType Directory -Force -Path $emptyOnly | Out-Null
$agentsOnly = "C:\diag-agents-only"
New-Item -ItemType Directory -Force -Path $agentsOnly | Out-Null
Copy-Item -LiteralPath (Join-Path $work "AGENTS.md") -Destination (Join-Path $agentsOnly "AGENTS.md") -Force

Set-FullProfile
Run-Test -Tag "T0_full_empty" -Dir $empty
Run-Test -Tag "T1_full_work" -Dir $work
Remove-ProfileAgents
Run-Test -Tag "T2_noProfileAgents_work" -Dir $work
Set-FullProfile
Remove-ProfileSkills
Run-Test -Tag "T3_noSkills_work" -Dir $work
Remove-ProfileAgents
Run-Test -Tag "T4_noProfileAgents_noSkills_work" -Dir $work
Set-FullProfile
Remove-InstrEntry
Run-Test -Tag "T5_noInstrEntry_work" -Dir $work
Set-FullProfile
$bakAgents = Join-Path $work "AGENTS.md.matrixbak"
if (Test-Path -LiteralPath $bakAgents) { Remove-Item -Force -LiteralPath $bakAgents }
Move-Item -LiteralPath (Join-Path $work "AGENTS.md") -Destination $bakAgents -Force
Run-Test -Tag "T6_full_noWorkspaceAgents_work" -Dir $work
Move-Item -LiteralPath $bakAgents -Destination (Join-Path $work "AGENTS.md") -Force
Set-FullProfile
Run-Test -Tag "T7_full_agentsOnly" -Dir $agentsOnly
Set-FullProfile
Remove-ProfileAgents; Remove-ProfileSkills
Run-Test -Tag "T8_workspaceAgentsOnly_work" -Dir $work
Set-FullProfile
Run-Test -Tag "T9_full_work_flint" -Dir $work -Model "opencode/flint-v1.1-free"
Set-FullProfile
Run-Test -Tag "T10_full_empty_again" -Dir $empty
# T11: remove MCP server from config (fleet candidate: no REA MCP for UE)
Set-FullProfile
$doc = Get-Content -Raw -LiteralPath $cfgPath | ConvertFrom-Json -AsHashtable
$doc.Remove("mcp")
[IO.File]::WriteAllText($cfgPath, ($doc | ConvertTo-Json -Depth 100), (New-Object System.Text.UTF8Encoding($false)))
Run-Test -Tag "T11_full_noMcp_work" -Dir $work
# T12: remove cli.json while keeping full config
Set-FullProfile
$cliPath = Join-Path $profileCfg "cli.json"
if (Test-Path -LiteralPath $cliPath) { Rename-Item -LiteralPath $cliPath -NewName "cli.json.matrixbak" -Force }
Run-Test -Tag "T12_full_noCliJson_work" -Dir $work
if (Test-Path -LiteralPath ($cliPath + ".matrixbak")) { Rename-Item -LiteralPath ($cliPath + ".matrixbak") -NewName "cli.json" -Force }
Set-FullProfile
Say "MATRIX_DONE"
